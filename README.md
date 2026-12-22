# oray-pgy（蒲公英 SD-WAN 嵌入式客户端 OpenWrt/iStoreOS 安装包）

将蒲公英（Oray / 贝锐）**嵌入式版 SD-WAN 客户端**打包为 OpenWrt 25.12 / iStoreOS 的 `apk` 安装包（apk-tools v3 ADB 格式），并附带 LuCI 管理界面与 LAN→隧道防火墙放行规则。适用于 `aarch64_generic`（musl）平台，例如 NanoPi R3S 等 armv8 网关设备。

> 该包从一台 LEDE 17.01 路由器（H3C）固件中提取的蒲公英嵌入式客户端 `pgyvpn_svr` 1.7.1.77200 移植而来，配合自行编写的 OpenWrt init 脚本与 LuCI 应用，使其可在 iStoreOS/OpenWrt 25.12 上以原生 `apk` 方式安装、开机自启并在网页中配置。

## 特性

- **原生 apk 包**：标准 `apk-tools v3` ADB 格式（`ADBd` 魔数），可用 `apk add` 安装，非手工拼包的伪 ipk。
- **零 OpenSSL 版本冲突**：自带从源设备提取的 OpenSSL 1.0.0 动态库（`libssl.so.1.0.0` / `libcrypto.so.1.0.0`），绕开官方 OpenWrt 插件「仅支持 libopenssl 1.1.1x、不支持 3.x」的限制。
- **开机自启**：`/etc/init.d/orayvpn_s` 守护脚本，SN 登录后自动建立隧道。
- **LuCI 网页管理**：服务菜单下「蒲公英异地组网」，含状态页、配置表单、日志页，可直接在网页填写 SN/密码并重启服务。
- **装完即用（r2 新增）**：内置 nftables 放行规则，安装时自动注册 firewall include 并重载，允许 LAN（`br-lan`）设备访问蒲公英隧道（`oray_vnc`）对端网段，无需手动配置防火墙。

## 版本说明

| 版本 | 文件 | 说明 |
|---|---|---|
| **r8（推荐）** | `oray-pkg-1.7.1.77200-r8.apk` | **修复重启后未自动登录**：init 脚本原在 START=62 就拉起客户端，此时 PPPPoE WAN 尚未拨通（无默认路由），登录 API 的 DNS 解析阻塞、状态停在 LOG OUT，能否自愈取决于客户端自身重试节奏，PPPoE 拨号慢时延迟可达 1~2 分钟。r8 改为**等默认路由出现再启动客户端**（最长 120s，子 shell 后台执行不阻塞启动序列），并新增登录守护：进程消失自动拉起、持续 LOG OUT 超 300s 自动重启服务。**已实测**：重启后 31 秒客户端按预期等待路由未启动，1 分钟后 LOG ON，隧道恢复，无重启循环。 |
| **r7** | `oray-pkg-1.7.1.77200-r7.apk` | **修复 r6 的持久化缺陷**：实测 r6 设备重启后 `oray-tunnel-input` 规则会丢——fw4 在 init 序列后期会再 reload 一次，把启动时手工 insert 的规则清掉。r7 内置 `/usr/share/oray/oray-input-watchdog.sh` 守护（10 秒轮询），规则被 fw4 重建时自动补回；`nft delete rule` 改按 handle 删除并去重；脚本权限位修正为 755。**已实测**：重启后规则存在、watchdog 存活、firewall restart 后 10 秒内恢复。 |
| **r6** | `oray-pkg-1.7.1.77200-r6.apk` | **新增隧道入站放行**：内置 `/etc/init.d/oray-input`（START=70），安装时自动 enable+start，把 `iifname "oray_vnc" counter accept` 插入 fw4 input 链顶部——解决**隧道对端设备访问本机服务被 fw4 input 默认 drop 拒绝**的问题（NEO4 等设备 ping/HTTP/SSH 到网关 100% 丢包的根因）。⚠️ 重启后规则会丢，请用 r7。 |
| **r5** | `oray-pkg-1.7.1.77200-r5.apk` | 修复 r4 的 `pgy-lan.nft` 链名冲突——r4 及以前版本的片段声明 `chain forward {}` 与 fw4 基链同名，**设备重启后 fw4 加载失败、LAN 断网**；r5 改为独立 priority -10 基链，重启安全。 |
| **r4** | `oray-pgy-1.7.1.77200-r4.apk` | 中文界面全面改版（仿 iStoreEnhance 标准 LuCI 布局）+ 组网完成自动隐藏配置区 + init start/stop 修复 + 日志页返回改 GET（不再触发"重新提交表单"）。⚠️ pgy-lan.nft 有链名冲突 bug，重启断网，建议用 r5。 |
| **r3** | `oray-pgy-1.7.1.77200-r3.apk` | 在 r2 基础上**修复 init 脚本 procd 死锁**——r2 的"保存并应用"会卡死、刷新网页重新提交表单，r3 彻底修复。 |
| r2 | `oray-pgy-1.7.1.77200-r2.apk` | 新增 LAN→隧道防火墙放行：`pgy-lan.nft` + 安装时自动注册 UCI include；卸载时对称清理。 |
| r1 | `oray-pgy-1.7.1.77200.apk` | 初版，仅含客户端 + LuCI，需手动放行 LAN→隧道转发。 |

**r4 相比 r3 的改进内容：**

- **中文界面改版**：状态区（legend）+ 配置区（h3，标准 LuCI cbi-value 表单行），全中文；"启用"改为 iOS 风格开关；底部"注册体验组网服务"指南卡（四步注册指引 + 注册/帮助超链接，未登录时显示、组网完成后隐藏）
- **配置区显隐逻辑**：组网完成（P2P connected）→ 自动隐藏配置区与指南卡；未登录/退出登录后 → 显示，方便填写 SN
- **init 脚本 start/stop 修复**：iStoreOS 的 `/etc/rc.common` 里 `start()`/`stop()` 是空实现（`return 0`），init 脚本必须自己覆盖——r4 在脚本体内定义 `start() { start_service; }` + `stop() { stop_service; }`，"退出登录"按钮实测生效
- **日志页返回按钮改 GET**：r3 及以前日志页的"返回状态页"是 POST 表单，POST 到页面 URL 会触发 LuCI 的"请重新提交表单"提示页；r4 改为 GET 链接，往返无提示

**r3 相比 r2 的修复内容：**

init 脚本 r1/r2 声明了 `USE_PROCD=1`（procd 跟踪模式）但 `start_service` 未调用 `service_started`——rc.common 的 procd 胶水层通过 ubus 等 procd 应答、无限等待，进程持 `/tmp/lock/procd_orayvpn_s.lock` 卡死，后续所有 init 命令排队死锁。表现为 save 动作（restart）卡死、302 重定向不发、**浏览器刷新重新提交表单**。修复：去掉 `USE_PROCD=1`——普通守护进程不需要 procd 跟踪，回归纯 shell 模式。

**r2 相比 r1 的新增内容（r3 在 r2 之上再修 init 死锁）：**

- 新增 `/etc/nftables.d/pgy-lan.nft`：

  ```nft
  chain forward {
      iifname "br-lan" oifname "oray_vnc" counter accept comment "lan to pgy tunnel direct"
  }
  ```

- `post-install` 脚本自动写入 firewall include（`path=/etc/nftables.d/pgy-lan.nft`、`reload=1`）并重载防火墙——装完即生效。
- `pre-deinstall` 脚本在卸载时删除规则注册，避免残留。

## 包内容清单

| 组件 | 路径 | 说明 |
|---|---|---|
| 客户端二进制 | `/usr/sbin/pgyvpn_svr` | 蒲公英嵌入式客户端 1.7.1.77200（musl 动态链接） |
| OpenSSL 运行库 | `/usr/lib/libssl.so.1.0.0`、`/usr/lib/libcrypto.so.1.0.0` | 客户端依赖的 1.0.0 版库 |
| init 脚本 | `/etc/init.d/orayvpn_s` | 启停/自启（enable/start/stop/reload） |
| init 脚本（r6 新增） | `/etc/init.d/oray-input` | START=70，fw4 input 链顶部插入 `iifname "oray_vnc" counter accept`，解决隧道对端访问本机服务被拒问题 |
| 守护脚本（r7 新增） | `/usr/share/oray/oray-input-watchdog.sh` | 10 秒轮询，fw4 重建 ruleset 导致 input 规则丢失时自动补回（pidfile `/var/run/oray-input-watchdog.pid`） |
| 登录守护（r8 新增） | `/usr/share/oray/oray-login-watchdog.sh` | 30 秒轮询：客户端进程消失自动拉起；存活但持续 LOG OUT 超 300s 自动重启服务（pidfile `/var/run/oray-login-watchdog.pid`） |
| UCI 配置 | `/etc/config/oray_pgy` | `enable=1`，**SN/密码留空**（需用户自行填写） |
| 防火墙规则 | `/etc/nftables.d/pgy-lan.nft` | r2 新增：LAN→隧道转发放行 |
| LuCI 应用 | `/usr/lib/lua/luci/controller/oray_pgy.lua`、`model/cbi/oray_pgy/overview.lua`、`view/oray_pgy/*.htm` | 状态页 / 配置表单 / 日志页 |
| 安装脚本 | `/lib/apk/scripts/post-install`、`pre-deinstall` | 装完启用+启动+防火墙注册；卸载清理 |

**包元数据：** `name=oray-pgy`、`version=1.7.1.77200-r6`、`arch=aarch64_generic`、`depends=luci-base`、**未签名**。

## 前置条件

- 平台：`aarch64_generic`（armv8 / musl），如 NanoPi R3S、iStoreOS 25.12 x86 不适用（架构不符）。
- 系统：OpenWrt 25.12 / iStoreOS 25.12（使用 apk-tools v3）。
- **需要一个蒲公英 SN + 密码**：在 [蒲公英管理平台](https://p.oray.com) → 硬件成员 → 添加硬件（第三方硬件 SN）获取；或使用贝锐账号。
- 网络：WAN 即使是 CGNAT（无公网 IP）也不影响——蒲公英走自建隧道穿透。

## 安装

将 apk 上传到设备 `/tmp`，然后安装：

```sh
# 上传到设备（本地执行）
scp oray-pkg-1.7.1.77200-r8.apk root@<设备IP>:/tmp/

# 设备上安装（本机 apk 的依赖解析会因联网挂起，需加这两个参数）
apk add --force-non-repository --allow-untrusted /tmp/oray-pkg-1.7.1.77200-r8.apk
```

> 说明：本机 `apk add` 在解析仓库依赖时会联网挂起；`--force-non-repository` 强制按本地包安装，`--allow-untrusted` 允许未签名包。两者都不影响包内文件的落盘与安装脚本执行。

安装后服务会自动启动，防火墙规则自动生效。

## 配置（网页）

1. 浏览器打开 LuCI → 左侧菜单「**服务**」→「**蒲公英异地组网**」。
2. 在配置页填写：
   - **SN**：蒲公英硬件成员 SN（格式如 `P1xxxxxxxxx`，在 p.oray.com 硬件成员中添加第三方硬件获取）
   - **密码**：对应 SN 的密码（自设）
   - **启用**：勾选
3. 保存后服务自动重启并登录。

也可命令行配置：

```sh
uci set oray_pgy.global.sn='你的SN'
uci set oray_pgy.global.pwd='你的密码'
uci set oray_pgy.global.enable='true'
uci commit oray_pgy
/etc/init.d/orayvpn_s restart
```

## 验证

```sh
# 服务进程
ps w | grep -i pgyvpn

# 登录状态（日志出现 P2P ... connected / on_client_login_res done 即成功）
logread | grep -iE 'P2P.*connected|on_client_login_res'

# 隧道接口
ip link show oray_vnc

# 防火墙放行规则已生成
nft list chain inet fw4 forward | grep -i oray_vnc
```

LuCI 状态页显示「已登录」+ 虚拟 IP，且能从 LAN 设备 ping 通组网内其他成员 = 成功。

## 卸载

```sh
apk del oray-pgy
```

`pre-deinstall` 会自动停止服务并移除 firewall include 注册。若需彻底清理，手动删除残留配置文件（`/etc/config/oray_pgy`、LuCI 文件等）。

## 风险与注意事项

- **SN 身份占用**：蒲公英硬件 SN 在同一时刻只能在一个地方在线。若用此包接管了某台已在用的路由器身份，原设备会被挤下线。
- **未签名包**：安装需 `--allow-untrusted`，请自行校验文件哈希后使用。
- **架构限定**：仅 `aarch64_generic`（musl）；其他架构无法安装。
- **组件来源**：客户端二进制提取自第三方路由器固件，仅供个人在自有设备上研究/使用，商用授权请遵守贝锐官方条款。

## 文件校验

| 文件 | 大小 | SHA-256 |
|---|---|---|
| `oray-pkg-1.7.1.77200-r8.apk` | 2,638,335 bytes | `2a3b8b304516e16a8bbe03e1d6b00baba0deef3d97a30b606f6b1bd82b4297e7` |
| `oray-pkg-1.7.1.77200-r7.apk` | 2,636,538 bytes | `2724e1b279669ab58985674eafbba9ecb0e6ddd461b35471bd5e5f58e42eecd6` |
| `oray-pkg-1.7.1.77200-r6.apk` | 2,635,249 bytes | `e6af70d7120f0f77e214e9b529d2f6c34deb3ee0486e28861153ff601cd4a045` |
| `oray-pkg-1.7.1.77200-r5.apk` | 2,635,064 bytes | `458a54c7c9171e4f0f79b6677a097a92fa5b060d6d856f84eb56c779a471b205` |
| `oray-pkg-1.7.1.77200-r4.apk` | 2,635,390 bytes | `b7e67d0a1d69fe828b66abd1aca4f68c38eea851864cb9541460208617f83300` |
| `oray-pgy-1.7.1.77200-r3.apk` | 2,634,200 bytes | `7fda32869798af95c0f877ac59427e521fa445ca2e45522f5fefe17a76d72750` |
| `oray-pgy-1.7.1.77200-r2.apk` | 2,634,211 bytes | `440348efb135d50c12ef4deac534e8bce33a39b0804a3eed87933cab701f88e9` |
| `oray-pgy-1.7.1.77200.apk`（r1） | 2,634,098 bytes | `f56ab62ff46f532b82e3a41c9f29477717be6330633d9bfb32a9ffc0de9d6b48` |

---

# 附录：从零生成 apk 的完整过程（使用文件与命令实录）

本附录记录 r1 / r2 两个包**实际制作时用到的每一个文件和每一条关键命令**，便于复现、审计或在其他设备上重新打包。所有密码、SN 均以 `<...>` 占位，请勿将真实凭据提交到公开仓库。

## A. 涉及的设备与连接通道

| 角色 | 设备 | 地址 | 用途 |
|---|---|---|---|
| 源设备 | H3C 路由器（LEDE 17.01） | `192.168.0.1` | 提取蒲公英嵌入式客户端二进制、OpenSSL 库、原厂 init/脚本作参考 |
| 构建/运行设备 | iStoreOS 网关（aarch64_generic / musl / apk-tools v3） | `10.10.10.1` | 客户端移植调试、搭建 staging、执行 `apk mkpkg` 打包 |
| 本地工作站 | Windows 工作区 | `C:\Users\rugayen\WorkBuddy\2026-11-08-13-08-48` | 编写 LuCI / init 源文件、中转上传、发布到 GitHub |

因为两台设备都只能用密码登录，制作时用 `SSH_ASKPASS` 封装了免交互的 rsh/rcp 脚本（密码写在单独的 `ap.sh`，不进命令行历史）：

```sh
# /tmp/gw2/ap.sh —— 源设备密码
#!/bin/sh
echo '<源设备密码>'

# /tmp/gw2/rsh —— 连源设备 H3C（admin 用户）
#!/bin/sh
exec env SSH_ASKPASS=/tmp/gw2/ap.sh SSH_ASKPASS_REQUIRE=force \
  ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
      -o PreferredAuthentications=password -o PubkeyAuthentication=no \
      -o NumberOfPasswordPrompts=1 -o ConnectTimeout=10 \
      admin@192.168.0.1 "$@" < /dev/null

# /tmp/gw/rsh —— 连构建设备 iStoreOS（root 用户，另一套 ap.sh）
exec env SSH_ASKPASS=/tmp/gw/ap.sh SSH_ASKPASS_REQUIRE=force \
  ssh ... root@10.10.10.1 "$@" < /dev/null
```

对应的 `/tmp/gw2/rcp`、`/tmp/gw/rcp` 是同样封装的 scp，用于把本地文件上传到设备。

## B. 从源设备（H3C）提取的文件

先用 `strings` / `od` / `grep -aoE` 侦察二进制的 ELF 解释器、动态库依赖和版本号，确认它是 **musl 动态链接**、版本 `1.7.1.77200`。然后用 `cat` 经 rsh 重定向落地到本地，再 scp 传到构建设备：

```sh
mkdir -p /tmp/gw/extract
/tmp/gw2/rsh "cat /usr/sbin/pgyvpn_svr"    > /tmp/gw/extract/pgyvpn_svr
/tmp/gw2/rsh "cat /usr/lib/libssl.so.1.0.0"   > /tmp/gw/extract/libssl.so.1.0.0
/tmp/gw2/rsh "cat /usr/lib/libcrypto.so.1.0.0" > /tmp/gw/extract/libcrypto.so.1.0.0
/tmp/gw/rcp /tmp/gw/extract/pgyvpn_svr \
            /tmp/gw/extract/libssl.so.1.0.0 \
            /tmp/gw/extract/libcrypto.so.1.0.0 \
            root@10.10.10.1:/tmp/
```

| 提取文件 | 源路径 | 作用 |
|---|---|---|
| 客户端主程序 | `/usr/sbin/pgyvpn_svr` | 蒲公英嵌入式 SD-WAN 客户端本体（musl） |
| OpenSSL 库 | `/usr/lib/libssl.so.1.0.0` | 客户端依赖，绕开官方插件只支持 1.1.1/3.x 的限制 |
| OpenSSL 库 | `/usr/lib/libcrypto.so.1.0.0` | 同上 |
| 原厂 init 脚本 | `/etc/init.d/orayvpn_s` | 参考其启动参数（`-R -A -I -M --mlink -i ... -s SN --pwd ...`） |
| 原厂辅助脚本 | `/etc/oray/script/vncinit.sh`、`/etc/oray/reload_pgy.sh` | 参考隧道接口 `oray_vnc` 的初始化方式 |
| 原厂配置 | `/etc/oray/pgyvpn/config.ini` | 参考配置结构（打包时留空） |

在构建设备上安装并验证可运行：

```sh
install -m 755 /tmp/pgyvpn_svr /usr/sbin/pgyvpn_svr
install -m 644 /tmp/libssl.so.1.0.0 /usr/lib/libssl.so.1.0.0
install -m 644 /tmp/libcrypto.so.1.0.0 /usr/lib/libcrypto.so.1.0.0
mkdir -p /etc/oray/pgyvpn /var/log/oray && : > /etc/oray/pgyvpn/config.ini
ldd /usr/sbin/pgyvpn_svr        # 确认 musl 下依赖齐全
/usr/sbin/pgyvpn_svr --help     # 确认可启动
```

## C. 新写 / 改造的文件

### 1. init 脚本 `/etc/init.d/orayvpn_s`（r3 最终版）

关键点：从 UCI 读 SN/密码；把 LAN 的 CIDR 转成点分 netmask；`enable` 兼容 `true/1/on/yes`。

> **r3 修复**：r1/r2 声明 `USE_PROCD=1` 但 `start_service` 未调用 `service_started` → rc.common 的 procd 胶水层无限等待 procd 应答、进程持锁卡死、后续 init 命令排队死锁（表现为 save 卡死、刷新网页重新提交表单）。r3 **去掉 `USE_PROCD=1`**，回归纯 shell 模式（普通守护进程不需要 procd 跟踪）。

```sh
#!/bin/sh /etc/rc.common
# Pgy embedded client v1.7.1.77200 (extracted from H3C 192.168.0.1, musl)
START=62
STOP=62
# r3: USE_PROCD removed (procd tracking deadlocked the init script)

start_service()
{
    enable=$(uci -q get oray_pgy.global.enable)
    [ -z "$enable" ] && enable=1
    case "$enable" in
        true|1|on|yes) ;;
        *) logger -t pgyvpn "enable=[$enable] not starting"; return 0 ;;
    esac
    [ -n "$(pgrep pgyvpn_svr)" ] && return 0
    local_ip=$(uci -q get network.lan.ipaddr | cut -d/ -f1)
    local_cidr=$(uci -q get network.lan.ipaddr | cut -d/ -f2)
    [ -z "$local_cidr" ] && local_cidr=24
    case $local_cidr in
        8)  local_mask=255.0.0.0;; 16) local_mask=255.255.0.0;;
        24) local_mask=255.255.255.0;; *) local_mask=255.255.255.0;;
    esac
    mkdir -p /etc/oray/pgyvpn /var/log/oray
    cmd_arg="-R -A -I $local_ip -M $local_mask --mlink -t \
-i 242494.open.pgyapi.com -p /var/log/oray -f /etc/oray/pgyvpn/config.ini \
--logmask 0xFFFFF7 --certverify false -z 4194304 -S /tmp/pgy_status.txt"
    sn=$(uci -q get oray_pgy.global.sn)
    pwd=$(uci -q get oray_pgy.global.pwd)
    [ -n "$sn" ]  && cmd_arg="$cmd_arg -s $sn"
    [ -n "$pwd" ] && cmd_arg="$cmd_arg --pwd $pwd"
    logger -t pgyvpn "start: ip=$local_ip sn=[$sn]"
    /usr/sbin/pgyvpn_svr $cmd_arg >/dev/null 2>&1 &
    echo $! > /var/run/pgyvpn_svr.pid
}

stop_service()
{
    for pid in $(pgrep pgyvpn_svr); do kill $pid 2>/dev/null; done
    sleep 1
    for pid in $(pgrep pgyvpn_svr); do kill -9 $pid 2>/dev/null; done
    rm -f /tmp/pgyvpnsvr_mutex /tmp/pgy_status.txt 2>/dev/null
    logger -t pgyvpn "stop"
}

reload_service() { stop_service; start_service; }
```

### 2. LuCI 应用（controller + view）

最初尝试过 CBI 表单（`model/cbi/oray_pgy/overview.lua`），因保存时同步重启服务导致 POST 卡死，最终改为**纯模板页面**（controller 里用 call 处理 save/restart）。

`/usr/lib/lua/luci/controller/oray_pgy.lua`：

```lua
module("luci.controller.oray_pgy", package.seeall)
function index()
    entry({"admin","services","oray_pgy"}, template("oray_pgy/overview"), _("蒲公英异地组网"), 70)
    entry({"admin","services","oray_pgy","save"},   call("save_config"))
    entry({"admin","services","oray_pgy","logs"},   template("oray_pgy/logs"))  -- 路由保留，菜单项不显示（由页面按钮进入）
    entry({"admin","services","oray_pgy","restart"}, call("restart_service"))
end
function save_config()
    local enable = luci.http.formvalue("enable") or ""
    local sn = luci.http.formvalue("sn") or ""
    local pwd = luci.http.formvalue("pwd") or ""
    local f = io.open("/etc/config/oray_pgy", "w")
    if f then
        f:write("config global 'global'\n")
        f:write("\toption enable '" .. (enable ~= "" and "1" or "0") .. "'\n")
        f:write("\toption sn '" .. sn:gsub("'","") .. "'\n")
        f:write("\toption pwd '" .. pwd:gsub("'","") .. "'\n")
        f:close()
    end
    luci.sys.call("/etc/init.d/orayvpn_s restart >/dev/null 2>&1")
    luci.http.redirect(luci.dispatcher.build_url("admin","services","oray_pgy"))
end
function restart_service()
    luci.sys.call("/etc/init.d/orayvpn_s restart >/dev/null 2>&1")
    luci.http.redirect(luci.dispatcher.build_url("admin","services","oray_pgy","logs"))
end
```

- `view/oray_pgy/overview.htm`：状态页 + 配置表单。用 `pgrep pgyvpn_svr` 判运行、`grep 'P2P.*connected'` 判登录、读 `/tmp/pgy_status.txt` 与日志尾部，表单 POST 到 `.../save`。
- `view/oray_pgy/logs.htm`：深色日志页，显示 `/var/log/oray/pgyvpnsvr.log` 最后 300 行。

这两个模板先在本地工作区 `.workbuddy/tmp-luci/view/oray_pgy/` 编写，再用 `/tmp/gw/rcp` 逐文件上传到构建设备对应目录。

### 3. UCI 配置与 conffiles

```sh
config global 'global'
    option enable '1'
    option sn ''
    option pwd ''
```

`/tmp/pgy.conffiles`（声明为配置文件，升级时保留）：`/etc/config/oray_pgy`

### 4. 防火墙放行规则 `pgy-lan.nft`（r2 核心新增）

这是 r2 相对 r1 的唯一功能增量。排错发现：蒲公英隧道接口 `oray_vnc` 不属于任何 fw4 区域，默认转发策略 REJECT 会把 LAN 设备经隧道的转发流量丢掉；fw4 的区域机制又没能为它生成规则。最终改用 **nftables include 片段直接注入**：

```nft
chain forward {
    iifname "br-lan" oifname "oray_vnc" counter accept comment "lan to pgy tunnel direct"
}
```

> 注意：这是表内片段，不重新声明 `table inet fw4`，否则 fw4 解析报错。

## D. 构建工具（apk mkpkg 的来源）

构建设备自带的 apk 只有安装功能、没有 `mkpkg`。做法是从清华镜像下载 Alpine minirootfs，取出 apk 与库：

```sh
wget -q -O /tmp/alpine.tar.gz \
  'https://mirrors.tuna.tsinghua.edu.cn/alpine/v3.23/releases/aarch64/alpine-minirootfs-3.23.8-aarch64.tar.gz'
mkdir -p /tmp/alpinex && tar xzf /tmp/alpine.tar.gz -C /tmp/alpinex
cp /tmp/alpinex/usr/lib/libapk.so.3.0.0 /tmp/
LD_LIBRARY_PATH=/tmp /tmp/alpinex/sbin/apk --version
```

## E. 打包流程（9 个阶段）

1. **侦察源设备**：确认 `pgyvpn_svr` 的 ELF 解释器、musl 链接、依赖库（`.so.1.0.0`）、版本号与启动参数。
2. **提取文件**：`cat` 经 rsh 落地本地 → scp 到构建设备（见 B）。
3. **安装验证**：在构建设备安装二进制与库，`ldd` / `--help` 确认可在 musl 下运行。
4. **编写并调试 init 脚本**：先后踩过 CIDR→netmask、procd 实例跟踪冲突、`enable` 值兼容等坑，迭代到最终版（见 C-1）。
5. **编写 LuCI 应用**：CBI 方案 → 纯模板方案，上传 controller/overview/logs（见 C-2）。
6. **调试 SN 登录**：手动带 SN/密码启动，确认日志出现 `P2P ... connected` 即登录成功；网页表单能重启服务生效。
7. **修复 LAN→隧道转发（r2 的关键）**：tcpdump 证实包没出 `oray_vnc`；尝试 fw4 区域不成功，改用 nftables include 注入放行规则，用户侧实测 HTTP 200 打通。
8. **搭 staging 打 r1**：把规则文件与注册逻辑之外的文件收集进 `/tmp/pgy-staging`，`mkpkg` 生成 `1.7.1.77200`。
9. **集成防火墙规则打 r2**：staging 增加 `etc/nftables.d/pgy-lan.nft` 与更新后的安装/卸载脚本，版本升 `-r2`，打包、验证、拉回本地交付。
10. **修 init 死锁打 r3**：用户报"刷新网页重新提交表单"→ 排查发现 save 卡死（restart 挂起、302 不发）→ 根因 `USE_PROCD=1` 缺 `service_started` 的 procd 胶水死锁 → 去掉 USE_PROCD 纯 shell 化，restart/POST 302 验证通过，版本升 `-r3` 打包交付。

## F. staging 目录结构与打包命令

r2 的 staging 目录（`/tmp/pgy-staging`，在构建设备上临时建立，验证后清理）：

```
/tmp/pgy-staging/
├── usr/sbin/pgyvpn_svr
├── usr/lib/libssl.so.1.0.0
├── usr/lib/libcrypto.so.1.0.0
├── etc/init.d/orayvpn_s
├── etc/config/oray_pgy
├── etc/oray/pgyvpn/config.ini          # 空文件
├── etc/nftables.d/pgy-lan.nft           # r2 新增
├── usr/lib/lua/luci/controller/oray_pgy.lua
├── usr/lib/lua/luci/view/oray_pgy/overview.htm
├── usr/lib/lua/luci/view/oray_pgy/logs.htm
└── scripts/
    ├── post-install
    └── pre-deinstall
```

r2 安装/卸载脚本（自动注册/清理防火墙 include，实现"装完即用"）：

```sh
# scripts/post-install
#!/bin/sh
mkdir -p /etc/oray/pgyvpn /var/log/oray
uci -q del firewall.pgy_lan_include 2>/dev/null
uci -q batch << 'UCIEOF'
firewall.pgy_lan_include=include
firewall.pgy_lan_include.path='/etc/nftables.d/pgy-lan.nft'
firewall.pgy_lan_include.reload='1'
UCIEOF
uci commit firewall
/etc/init.d/orayvpn_s enable
/etc/init.d/orayvpn_s start

# scripts/pre-deinstall
#!/bin/sh
/etc/init.d/orayvpn_s stop
/etc/init.d/orayvpn_s disable
uci -q del firewall.pgy_lan_include 2>/dev/null
uci -q del firewall.pgy 2>/dev/null
uci -q del_list firewall.@forwarding[-1].dest 2>/dev/null
rm -f /etc/nftables.d/pgy-lan.nft
rm -rf /etc/oray
```

打包命令（r1 → r6 仅版本号、描述与 staging 内容不同）：

```sh
# 由 GitHub Actions 自动执行（.github/workflows/build.yml）
APK=$(find /tmp/apk-tools/build -maxdepth 3 -name apk -type f -perm -u+x | head -1)
$APK mkpkg \
  --info 'name:oray-pgy' \
  --info 'version:1.7.1.77200-r6' \
  --info 'arch:aarch64_generic' \
  --info 'description:Pgy embedded SD-WAN client v1.7.1.77200, with LuCI UI, LAN-to-tunnel forwarding and tunnel-input firewall accept' \
  --info 'license:Proprietary' \
  --info 'origin:oray-pgy' \
  --info 'url:https://pgy.oray.com/' \
  --info 'maintainer:WorkBuddy' \
  --info 'depends:luci-base' \
  --script 'post-install:staging/scripts/post-install' \
  --script 'pre-deinstall:staging/scripts/pre-deinstall' \
  --files staging \
  --output oray-pkg-1.7.1.77200-r8.apk
```

> 注：mkpkg 来自 apk-tools master 源码编译（`src/app_mkpkg.c`），GitHub Actions 里用 `apt install meson ninja-build` + `meson setup` + `ninja -C build` 构建。编译产物可执行文件在 `build/src/apk`（meson 输出路径，不是 `build/apk`）。
>
> 仓库结构：`staging/` 目录是打包用的完整文件树（`etc/`、`usr/`、`scripts/`），Actions 直接以 `--files staging` 打包；`staging/scripts/post-install` 与 `pre-deinstall` 是 apk 的安装/卸载脚本。

验证与交付：

```sh
apk adbdump oray-pkg-1.7.1.77200-r8.apk | grep -E 'name:|version:|arch:'
mkdir -p /tmp/extest && cd /tmp/extest
apk extract --allow-untrusted oray-pkg-1.7.1.77200-r6.apk
ls /tmp/extest/etc/nftables.d/ /tmp/extest/scripts/
# 用 rcp 拉回本地工作区，然后清理设备上所有临时文件
```

## G. 排错记录（关键坑）

| 现象 | 原因 | 解决 |
|---|---|---|
| 官方 OpenWrt 蒲公英插件装不上 | 它只支持 libopenssl 1.1.1x，不支持 3.x；本固件是 OpenSSL 3 | 自带从源设备提取的 1.0.0 动态库 |
| 客户端起不来 / 参数报错 | LAN 配置是 CIDR（`10.10.10.1/24`），源脚本要点分 netmask | init 脚本里做 CIDR→netmask 转换 |
| 用 procd 实例启动后 restart 卡死 | 该二进制与 procd 实例跟踪冲突，出现大量 `{orayvpn_s}` 僵进程 | 改为直接后台启动 + 写 pid + `service_started` |
| `enable=true` 时脚本判断失效 | UCI 值可能是 `1`/`on`/`yes` | case 兼容多种真值 |
| LuCI 保存后页面卡死、刷新重新提交表单 | init 脚本 `USE_PROCD=1` 但缺 `service_started` → procd 胶水层无限等待、进程持锁卡死、save 的 restart 永不返回 302（r3 修复：去掉 USE_PROCD） | 纯 shell 模式 init 脚本 |
| LAN 设备经隧道访问对端被拒（TCP RST） | `oray_vnc` 不属任何 fw4 区域，默认 REJECT；fw4 未生成区域规则 | nftables include 注入 `br-lan → oray_vnc accept`（r2） |
| nft include 写 `table inet fw4 {...}` 报错 | include 是表内片段，不能重复声明表 | 只写 `chain forward {...}` |
| `apk add` 本机依赖解析挂起 | 声明了 `depends:luci-base`，联网查索引卡住 | 安装加 `--force-non-repository --allow-untrusted` |

## H. 本次制作实际用到的文件总表

| 类别 | 文件 | 来源 / 去向 |
|---|---|---|
| 提取 | `pgyvpn_svr`、`libssl.so.1.0.0`、`libcrypto.so.1.0.0` | H3C `192.168.0.1` → iStoreOS `10.10.10.1` → 包内 |
| 参考 | 原厂 `orayvpn_s`、`vncinit.sh`、`reload_pgy.sh`、`config.ini` | H3C，仅用于分析启动参数 |
| 新写 | `init.d/orayvpn_s` | 本地 → 包内 |
| 新写 | `controller/oray_pgy.lua`、`view/oray_pgy/{overview,logs}.htm` | 本地 `.workbuddy/tmp-luci/` → 包内 |
| 新写 | `etc/config/oray_pgy`、`oray_pgy.conffiles` | 构建设备 → 包内 |
| 新写（r2） | `etc/nftables.d/pgy-lan.nft` | 构建设备 → 包内 |
| 新写 | `scripts/post-install`、`scripts/pre-deinstall` | 构建设备 → 包元数据脚本 |
| 工具 | `alpine-minirootfs-3.23.8-aarch64.tar.gz` → `apk` + `libapk.so.3.0.0` | 清华镜像，仅构建期使用，不进包 |
| 连接 | `/tmp/gw{,2}/{rsh,rcp,ap.sh}` | 本地临时，免交互 SSH/SCP 封装 |
| 产物 | `oray-pgy-1.7.1.77200.apk`（r1）、`oray-pgy-1.7.1.77200-r2.apk`（r2）、`oray-pgy-1.7.1.77200-r3.apk`（r3，init 死锁修复版） | 构建设备 → 本地 → GitHub Release |
