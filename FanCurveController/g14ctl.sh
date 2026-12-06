#!/bin/bash
# g14ctl.sh: install / remove / status / test for the g14-fan setup
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

BIN=/usr/local/bin/g14-fan.sh
UNITS=(g14-fan.service g14-fan.path)
PROFILE=/sys/firmware/acpi/platform_profile

find_hw() {
    local f
    f=$(grep -l asus_custom_fan_curve /sys/class/hwmon/hwmon*/name 2>/dev/null || true)
    [ -n "$f" ] && dirname "$f"
}

do_install() {
    sudo install -m 755 g14-fan.sh "$BIN"
    sudo install -m 644 "${UNITS[@]}" /etc/systemd/system/
    sudo systemctl daemon-reload
    sudo systemctl enable --now "${UNITS[@]}"
    echo "Installed. Run: $0 status"
}

do_remove() {
    sudo systemctl disable --now g14-fan.path g14-fan.service 2>/dev/null || true
    sudo rm -f /etc/systemd/system/g14-fan.path /etc/systemd/system/g14-fan.service "$BIN"
    sudo systemctl daemon-reload
    sudo systemctl reset-failed 2>/dev/null || true

    # Restore hardware state: boost on, factory fan curves
    echo 1 | sudo tee /sys/devices/system/cpu/cpufreq/boost >/dev/null
    if HW=$(find_hw); then
        echo 3 | sudo tee "$HW/pwm1_enable" "$HW/pwm2_enable" >/dev/null
    fi
    echo "Removed, hardware state restored."
}

do_status() {
    local ok=0 HW
    echo "== units =="
    printf "path:    enabled=%s active=%s\n" \
        "$(systemctl is-enabled g14-fan.path 2>/dev/null || true)" \
        "$(systemctl is-active g14-fan.path 2>/dev/null || true)"
    printf "service: enabled=%s last-result=%s\n" \
        "$(systemctl is-enabled g14-fan.service 2>/dev/null || true)" \
        "$(systemctl show -p Result --value g14-fan.service 2>/dev/null || true)"

    echo "== last runs =="
    journalctl -u g14-fan.service -b --no-pager -o short-iso 2>/dev/null \
        | grep -E "applied|unknown profile|not found" | tail -n 5 || echo "(no runs this boot)"

    echo "== hardware =="
    if HW=$(find_hw); then
        e1=$(cat "$HW/pwm1_enable"); e2=$(cat "$HW/pwm2_enable")
        boost=$(cat /sys/devices/system/cpu/cpufreq/boost)
        echo "profile=$(cat $PROFILE) pwm1_enable=$e1 pwm2_enable=$e2 boost=$boost (expected: 1 1 0)"
        [ "$e1" = 1 ] && [ "$e2" = 1 ] && [ "$boost" = 0 ] && ok=1
    else
        echo "asus_custom_fan_curve device not found"
    fi
    [ "$ok" = 1 ] && echo "RESULT: OK" || { echo "RESULT: NOT APPLIED"; return 1; }
}

# Switch profile, check that the service logged a run for it, then switch back
do_test() {
    local orig new since
    orig=$(cat $PROFILE)
    new=""
    for p in quiet balanced performance; do
        grep -qw "$p" /sys/firmware/acpi/platform_profile_choices && [ "$p" != "$orig" ] && { new=$p; break; }
    done
    [ -n "$new" ] || { echo "No other profile to test with"; return 1; }

    check() {  # $1 = profile expected in the log
        sleep 4
        if journalctl -u g14-fan.service --since "$since" --no-pager -o cat | grep -q "applied '$1' curve"; then
            echo "PASS: service ran for '$1'"
        else
            echo "FAIL: no run logged for '$1' (is g14-fan.path active? try: sudo inotifywait -m -e modify $PROFILE)"
            return 1
        fi
    }

    since=$(date '+%Y-%m-%d %H:%M:%S')
    echo "$new" | sudo tee $PROFILE >/dev/null
    check "$new" || { echo "$orig" | sudo tee $PROFILE >/dev/null; return 1; }

    since=$(date '+%Y-%m-%d %H:%M:%S')
    echo "$orig" | sudo tee $PROFILE >/dev/null
    check "$orig"
    do_status
}

case "${1:-}" in
    install) do_install ;;
    remove)  do_remove ;;
    status)  do_status ;;
    test)    do_test ;;
    *) echo "Usage: $0 {install|remove|status|test}"; exit 1 ;;
esac