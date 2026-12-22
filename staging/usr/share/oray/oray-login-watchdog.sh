#!/bin/sh
# Login watchdog for the pgy (oray) embedded client.
#
# The client retries its login on its own, but there are cases where it
# gives up and stays in "LOG OUT" (expired token, account kicked, DNS not
# reachable at the moment it tried). This daemon:
#   1. restarts the service if the client process is gone;
#   2. restarts it if the client is alive but has been in "LOG OUT" for
#      more than LOGOUT_GRACE seconds while a default route exists.
#
# The grace period avoids restart loops while the WAN is still down.

STATUS_FILE=/etc/oray/pgyvpn/orayboxvpn_status.dat
CHECK_INTERVAL="${ORAY_CHECK_INTERVAL:-30}"
LOGOUT_GRACE="${ORAY_LOGOUT_GRACE:-300}"
# Present while init is still waiting for the WAN to come up.
STARTING_MARKER=/var/run/pgyvpn_starting

logged_out_since=""

while true; do
    # NOTE: busybox pgrep matches the whole command line, so "-x" would
    # never match "/usr/sbin/pgyvpn_svr -R -A ...". Use a plain regex match.
    if ! pgrep pgyvpn_svr >/dev/null 2>&1; then
        pid=$(cat /var/run/pgyvpn_svr.pid 2>/dev/null)
        if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null 2>&1; then
            # the client was just forked and is not in the process table yet
            logged_out_since=""
        elif [ -f "$STARTING_MARKER" ]; then
            # a start is still pending (waiting for the WAN) - not an error
            logged_out_since=""
        else
            logger -t pgyvpn "watchdog: client process not running, restarting"
            /etc/init.d/orayvpn_s stop >/dev/null 2>&1
            /etc/init.d/orayvpn_s start >/dev/null 2>&1
            logged_out_since=""
        fi
    else
        # keep spaces: the status file contains "STATUS:LOG ON", stripping
        # them would turn it into "LOGON" and break the match below
        state=$(tr -d '\r\n' < "$STATUS_FILE" 2>/dev/null)
        case "$state" in
            *LOG\ ON*|*LOGON*|*ONLINE*) logged_out_since="" ;;
            *)
                if ip route 2>/dev/null | grep -q '^default'; then
                    [ -z "$logged_out_since" ] && logged_out_since=$(date +%s)
                    elapsed=$(( $(date +%s) - logged_out_since ))
                    if [ "$elapsed" -ge "$LOGOUT_GRACE" ]; then
                        logger -t pgyvpn "watchdog: stuck in '$state' for ${elapsed}s, restarting"
                        /etc/init.d/orayvpn_s stop >/dev/null 2>&1
                        /etc/init.d/orayvpn_s start >/dev/null 2>&1
                        logged_out_since=""
                    fi
                else
                    logged_out_since=""
                fi
                ;;
        esac
    fi
    sleep "$CHECK_INTERVAL"
done
