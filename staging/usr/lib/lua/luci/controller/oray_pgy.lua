-- LuCI controller for Pgy (蒲公英) embedded client
-- Page 1: status + config form | Page 2: detailed logs
module("luci.controller.oray_pgy", package.seeall)

function index()
    entry({"admin", "services", "oray_pgy"},
        template("oray_pgy/overview"),
        _("蒲公英异地组网"), 70)
    entry({"admin", "services", "oray_pgy", "save"},
        call("save_config"))
    entry({"admin", "services", "oray_pgy", "logs"},
        template("oray_pgy/logs"))
    entry({"admin", "services", "oray_pgy", "restart"},
        call("restart_service"))
    entry({"admin", "services", "oray_pgy", "stop"},
        call("stop_service"))
end

function save_config()
    local enable = luci.http.formvalue("enable") or ""
    local sn = luci.http.formvalue("sn") or ""
    local pwd = luci.http.formvalue("pwd") or ""
    local f = io.open("/etc/config/oray_pgy", "w")
    if f then
        f:write("config global 'global'\n")
        f:write("\toption enable '" .. (enable ~= "" and "1" or "0") .. "'\n")
        f:write("\toption sn '" .. sn:gsub("'", "") .. "'\n")
        f:write("\toption pwd '" .. pwd:gsub("'", "") .. "'\n")
        f:close()
    end
    luci.sys.call("/etc/init.d/orayvpn_s restart >/dev/null 2>&1")
    luci.http.redirect(luci.dispatcher.build_url("admin", "services", "oray_pgy"))
end

function stop_service()
    luci.sys.call("kill $(pgrep pgyvpn_svr) 2>/dev/null; sleep 1; kill -9 $(pgrep pgyvpn_svr) 2>/dev/null")
    luci.http.redirect(luci.dispatcher.build_url("admin", "services", "oray_pgy"))
end

function restart_service()
    luci.sys.call("/etc/init.d/orayvpn_s restart >/dev/null 2>&1")
    luci.http.redirect(luci.dispatcher.build_url("admin", "services", "oray_pgy", "logs"))
end
