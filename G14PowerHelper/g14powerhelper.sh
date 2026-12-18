#!/bin/bash
# g14powerhelper: runs at boot, after resume and on every platform profile change.
#   1. nvidia-modprobe -c 0 -u   (load NVIDIA + UVM modules, create device nodes)
#   2. CPU boost off + custom fan curve for the current profile
#   3. built-in panel refresh rate: 60 Hz in quiet (power saver), 120 Hz otherwise
#   4. WiFi power save: on in quiet (power saver), off otherwise (driver default is on)
# Each step is independent: one failing does not skip the others.
set -uo pipefail

PANEL_OUTPUT=eDP-1
PANEL_RES=1920x1080
HZ_POWERSAVE=60
HZ_DEFAULT=120

log() { echo "g14powerhelper: $*"; }
err() { echo "g14powerhelper: $*" >&2; }

sleep 1   # let the EC settle after a profile switch

MODE=$(cat /sys/firmware/acpi/platform_profile)
rc=0

# ---- 1. NVIDIA device nodes ----
do_nvidia() {
    command -v nvidia-modprobe >/dev/null || { err "nvidia-modprobe not installed, skipping"; return 0; }
    nvidia-modprobe -c 0 -u && log "nvidia-modprobe done" || { err "nvidia-modprobe failed"; return 1; }
}

# ---- 2. Boost + fan curve ----
TEMPS=(30 40 50 60 70 75 80 90)
# Fan duty in percent
QUIET=(0 0 0 10 15 25 30 60)
BALANCED=(0 0 10 15 25 40 50 65)
PERFORMANCE=(0 15 20 25 30 50 60 70)

do_fan() {
    local f="" HW i t pwm fan
    # Disable boost in every mode
    echo 0 > /sys/devices/system/cpu/cpufreq/boost

    # Wait up to 10 s for the asus hwmon device (boot race)
    for _ in {1..20}; do
        f=$(grep -l asus_custom_fan_curve /sys/class/hwmon/hwmon*/name 2>/dev/null || true)
        [ -n "$f" ] && break
        sleep 0.5
    done
    [ -n "$f" ] || { err "hwmon device not found"; return 1; }
    HW=$(dirname "$f")

    case "$MODE" in
        quiet)       local -n CURVE=QUIET ;;
        balanced)    local -n CURVE=BALANCED ;;
        performance) local -n CURVE=PERFORMANCE ;;
        *) err "unknown profile '$MODE', fan curve skipped"; return 0 ;;
    esac

    for i in {1..8}; do
        t=${TEMPS[$i-1]}
        pwm=$(( CURVE[$i-1] * 255 / 100 ))
        for fan in 1 2; do            # 1 = CPU, 2 = GPU
            echo "$t"   > "$HW/pwm${fan}_auto_point${i}_temp"
            echo "$pwm" > "$HW/pwm${fan}_auto_point${i}_pwm"
        done
    done

    echo 1 > "$HW/pwm1_enable"
    echo 1 > "$HW/pwm2_enable"
    log "applied '$MODE' curve"
}

# ---- 3. Panel refresh rate (needs a running Plasma Wayland session) ----
do_refresh() {
    local hz pid uid user rundir sock
    case "$MODE" in
        quiet|low-power) hz=$HZ_POWERSAVE ;;
        *)               hz=$HZ_DEFAULT ;;
    esac

    command -v kscreen-doctor >/dev/null || { err "kscreen-doctor not installed, skipping"; return 0; }
    pid=$(pgrep -o -x kwin_wayland || true)
    [ -n "$pid" ] || { log "no Plasma Wayland session, refresh rate skipped"; return 0; }

    uid=$(stat -c %u "/proc/$pid")
    user=$(id -nu "$uid")
    rundir=/run/user/$uid
    sock=$(find "$rundir" -maxdepth 1 -type s -name 'wayland-[0-9]*' -printf '%f\n' 2>/dev/null | sort | head -1)
    [ -n "$sock" ] || { err "no wayland socket in $rundir"; return 1; }

    if timeout 15 runuser -u "$user" -- env \
            XDG_RUNTIME_DIR="$rundir" \
            DBUS_SESSION_BUS_ADDRESS="unix:path=$rundir/bus" \
            WAYLAND_DISPLAY="$sock" \
            QT_QPA_PLATFORM=wayland \
            kscreen-doctor "output.$PANEL_OUTPUT.mode.${PANEL_RES}@${hz}" >/dev/null; then
        log "set $PANEL_OUTPUT to ${PANEL_RES}@${hz} for user $user"
    else
        err "kscreen-doctor failed (${PANEL_RES}@${hz} on $PANEL_OUTPUT)"; return 1
    fi
}

# ---- 4. WiFi power save (iw setting persists across reconnects, reapplied after resume) ----
do_wifi() {
    local ps w dev ret=0 found=0
    case "$MODE" in
        quiet|low-power) ps=on ;;
        *)               ps=off ;;
    esac

    command -v iw >/dev/null || { err "iw not installed, wifi power save skipped"; return 0; }
    for w in /sys/class/net/*/wireless; do
        [ -e "$w" ] || continue
        found=1
        dev=$(basename "$(dirname "$w")")
        if iw dev "$dev" set power_save "$ps"; then
            log "set $dev power_save $ps"
        else
            err "iw failed to set $dev power_save $ps"; ret=1
        fi
    done
    [ "$found" = 1 ] || log "no wifi interface, power save skipped"
    return $ret
}

do_nvidia  || rc=1
do_fan     || rc=1
do_refresh || rc=1
do_wifi    || rc=1
exit $rc
