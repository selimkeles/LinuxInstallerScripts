#!/usr/bin/env bash
# gpu-powersave.sh - let the RTX 2060 power off when idle (G14 2020, openSUSE Tumbleweed, KDE Wayland)
#
# Usage (run as your normal user, NOT with sudo; the script calls sudo where needed):
#   ./gpu-powersave.sh apply     install all settings, rebuild initrd (reboot afterwards)
#   ./gpu-powersave.sh revert    remove everything this script installed, rebuild initrd
#   ./gpu-powersave.sh check     verify the result after reboot (never calls nvidia-smi)
#
# TRADE-OFF of "apply": nvidia_drm modeset=0
#   Why:  with modeset=1 the RTX never slept on this laptop, even with nothing plugged in.
#         Likely cause: the driver keeps watching the USB-C DisplayPort for a monitor.
#         Coarse runtime D3 (0x01) only powers the card off when nothing at all uses it.
#   Gain: the RTX powers off (D3cold) when idle.
#   Lose: the USB-C DisplayPort is DISABLED (it is wired to the RTX). Sacrificed on purpose:
#         external monitors go through HDMI, which is on the Vega iGPU like the laptop panel.

set -euo pipefail

# ---- hardware addresses (from lspci / /dev/dri/by-path) ----
IGPU_BUS_ID="PCI:4:0:0"        # Xorg notation, = 0000:04:00.0 (Vega)
IGPU_PCI="0000:04:00.0"
DGPU_PCI="0000:01:00.0"        # RTX 2060

# ---- files managed by this script ----
XORG_CONF="/etc/X11/xorg.conf.d/10-igpu-only.conf"
UDEV_NAMES="/etc/udev/rules.d/61-gpu-names.rules"
UDEV_PM="/etc/udev/rules.d/80-nvidia-pm.rules"
MODPROBE_CONF="/etc/modprobe.d/80-nvidia-pm.conf"
KWIN_DROPIN_DIR="$HOME/.config/systemd/user/plasma-kwin_wayland.service.d"
KWIN_DROPIN="$KWIN_DROPIN_DIR/override.conf"
MESA_EGL="/usr/share/glvnd/egl_vendor.d/50_mesa.json"

die()  { echo "ERROR: $*" >&2; exit 1; }
info() { echo "==> $*"; }

[[ $EUID -ne 0 ]] || die "run as your normal user (the KWin override is per-user); the script uses sudo itself"

# write a root-owned file from stdin
write_root() { sudo install -D -m 644 /dev/stdin "$1"; }

kwin_pid() { pgrep -u "$USER" -x kwin_wayland | head -1 || true; }

# Abort if the session is not KDE Plasma on Wayland (set FORCE=1 to skip).
preflight_session() {
    [[ "${FORCE:-0}" == "1" ]] && { echo "    FORCE=1: skipping session checks"; return 0; }
    local problems=()
    local st="${XDG_SESSION_TYPE:-}" de="${XDG_CURRENT_DESKTOP:-}"

    [[ -z "$st" || "$st" == "wayland" ]] || problems+=("session type is '$st', expected 'wayland'")
    [[ -z "$de" || "$de" == *KDE* ]]     || problems+=("desktop is '$de', expected KDE")
    [[ -n "$(kwin_pid)" ]]               || problems+=("kwin_wayland is not running for user $USER (run this from inside your Plasma Wayland session, not a TTY, X11 session or another desktop)")
    if pgrep -u "$USER" -x kwin_x11 >/dev/null 2>&1; then
        problems+=("kwin_x11 is running: this is an X11 Plasma session, the KWin Wayland override would have no effect")
    fi
    systemctl --user cat plasma-kwin_wayland.service >/dev/null 2>&1 \
        || problems+=("user unit plasma-kwin_wayland.service does not exist on this system")

    if (( ${#problems[@]} )); then
        echo "ABORTING: this setup only fits KDE Plasma on Wayland. Conflicts found:" >&2
        printf '  - %s\n' "${problems[@]}" >&2
        echo "Nothing was changed. Override with FORCE=1 if you know what you are doing." >&2
        exit 1
    fi
}

do_apply() {
    preflight_session
    [[ -e "$MESA_EGL" ]] || die "$MESA_EGL not found; check: ls /usr/share/glvnd/egl_vendor.d/"
    [[ -d /sys/bus/pci/devices/$DGPU_PCI ]] || die "dGPU $DGPU_PCI not found; check lspci"

    info "1/6 Login screen Xorg -> iGPU only"
    write_root "$XORG_CONF" <<EOF
Section "ServerFlags"
    Option "AutoAddGPU" "false"
EndSection

Section "Device"
    Identifier "iGPU"
    Driver     "modesetting"
    BusID      "$IGPU_BUS_ID"
EndSection
EOF

    info "2/6 Stable GPU names (/dev/dri/igpu, /dev/dri/dgpu)"
    write_root "$UDEV_NAMES" <<EOF
SUBSYSTEM=="drm", KERNEL=="card*", KERNELS=="$IGPU_PCI", SYMLINK+="dri/igpu"
SUBSYSTEM=="drm", KERNEL=="card*", KERNELS=="$DGPU_PCI", SYMLINK+="dri/dgpu"
EOF

    info "3/6 KWin: iGPU outputs only + Mesa EGL only (user level)"
    mkdir -p "$KWIN_DROPIN_DIR"
    cat > "$KWIN_DROPIN" <<EOF
[Service]
Environment=__EGL_VENDOR_LIBRARY_FILENAMES=$MESA_EGL
Environment=KWIN_DRM_DEVICES=/dev/dri/igpu
EOF
    systemctl --user daemon-reload
    # a leftover duplicate from earlier experiments would be redundant (and may be root-owned)
    if [[ -e "$HOME/.config/environment.d/kwin.conf" ]]; then
        echo "    note: ~/.config/environment.d/kwin.conf exists; it is redundant, remove it with: sudo rm ~/.config/environment.d/kwin.conf"
    fi

    info "4/6 Disable nvidia-persistenced"
    sudo systemctl disable --now nvidia-persistenced 2>/dev/null || echo "    (service not present, skipping)"

    info "5/6 Runtime PM: keep PCI power/control=auto for all NVIDIA functions"
    write_root "$UDEV_PM" <<'EOF'
ACTION=="add|bind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", TEST=="power/control", ATTR{power/control}="auto"
EOF

    info "6/6 Driver: coarse runtime D3, no nvidia-drm modesetting"
    # modeset=0 lets the RTX sleep but disables the USB-C DisplayPort (see TRADE-OFF at the top)
    write_root "$MODPROBE_CONF" <<'EOF'
options nvidia "NVreg_DynamicPowerManagement=0x01"
options nvidia_drm modeset=0
EOF
    if grep -rqs "NVreg_DynamicPowerManagement\|nvidia_drm.*\(modeset\|fbdev\)" /usr/lib/modprobe.d /etc/modprobe.d --exclude="$(basename "$MODPROBE_CONF")"; then
        echo "    note: other modprobe files also set these options (files read later win; ours is 80-*):"
        grep -rs "NVreg_DynamicPowerManagement\|nvidia_drm.*\(modeset\|fbdev\)" /usr/lib/modprobe.d /etc/modprobe.d --exclude="$(basename "$MODPROBE_CONF")" | sed 's/^/      /'
    fi
    if grep -qE 'nvidia[-_]drm\.(modeset|fbdev)' /proc/cmdline; then
        echo "    WARNING: nvidia-drm options on the kernel command line override modprobe files."
    fi

    sudo udevadm control --reload
    info "Rebuilding initrd"
    sudo dracut -f

    echo
    echo "Done. Reboot, then run: $0 check"
}

do_revert() {
    info "Removing files installed by this script"
    sudo rm -f "$XORG_CONF" "$UDEV_NAMES" "$UDEV_PM" "$MODPROBE_CONF"
    systemctl --user revert plasma-kwin_wayland.service 2>/dev/null || rm -f "$KWIN_DROPIN"
    systemctl --user daemon-reload
    sudo udevadm control --reload
    info "Rebuilding initrd"
    sudo dracut -f
    echo
    echo "Done. nvidia-persistenced stays disabled (re-enable: sudo systemctl enable --now nvidia-persistenced)."
    echo "Reboot to go back to the stock driver behaviour."
}

do_check() {
    local ok=1 v
    echo "--- driver ---"
    v=$(grep -E '^DynamicPowerManagement:' /proc/driver/nvidia/params 2>/dev/null || true)
    echo "${v:-DynamicPowerManagement: (nvidia module not loaded)}   [want: 1]"
    echo -n "nvidia_drm modeset: "; sudo cat /sys/module/nvidia_drm/parameters/modeset 2>/dev/null || echo "module not loaded (fine)"
    echo "--- runtime D3 (a '?' here means the GPU is asleep) ---"
    grep -hE "Runtime D3|Video Memory:" /proc/driver/nvidia/gpus/*/power 2>/dev/null || echo "(no /proc entry)"
    echo "--- processes holding the NVIDIA GPU (want: none) ---"
    local holders
    holders=$(sudo lsof /dev/nvidia* 2>/dev/null | awk 'NR>1{print $1" (pid "$2")"}' | sort -u || true)
    if [[ -n "$holders" ]]; then echo "$holders"; ok=0; else echo "none"; fi
    echo "--- GPU state (waiting 15 s) ---"
    sleep 15
    local rs ps
    rs=$(cat /sys/bus/pci/devices/$DGPU_PCI/power/runtime_status)
    ps=$(cat /sys/bus/pci/devices/$DGPU_PCI/power_state 2>/dev/null || echo "?")
    echo "runtime_status: $rs   [want: suspended]"
    echo "power_state:    $ps   [want: D3cold]"
    [[ "$rs" == "suspended" ]] || ok=0
    echo "--- KWin ---"
    ls -l /dev/dri/igpu /dev/dri/dgpu 2>&1 | sed 's/^/  /'
    [[ -f "$KWIN_DROPIN" ]] && echo "  override present: $KWIN_DROPIN" || { echo "  override MISSING"; ok=0; }

    echo "--- running KWin (proves the override really took effect) ---"
    echo "  session: type=${XDG_SESSION_TYPE:-?} desktop=${XDG_CURRENT_DESKTOP:-?}"
    local kp kenv
    kp=$(kwin_pid)
    if [[ -z "$kp" ]]; then
        echo "  kwin_wayland is not running: run 'check' from inside your Plasma Wayland session"
        ok=0
    else
        # kwin_wayland carries file capabilities, so its environ is not readable even by its owner
        kenv=$(sudo cat "/proc/$kp/environ" 2>/dev/null | tr '\0' '\n' || true)
        if [[ -z "$kenv" ]]; then
            echo "  could not read /proc/$kp/environ even with sudo; skipping the variable check"
            ok=0
        fi
        if grep -qx "KWIN_DRM_DEVICES=/dev/dri/igpu" <<<"$kenv"; then
            echo "  KWIN_DRM_DEVICES=/dev/dri/igpu: set"
        else
            echo "  KWIN_DRM_DEVICES: NOT set in the running KWin (log out and back in after 'apply')"; ok=0
        fi
        if grep -qx "__EGL_VENDOR_LIBRARY_FILENAMES=$MESA_EGL" <<<"$kenv"; then
            echo "  __EGL_VENDOR_LIBRARY_FILENAMES (Mesa only): set"
        else
            echo "  __EGL_VENDOR_LIBRARY_FILENAMES: NOT set in the running KWin (log out and back in after 'apply')"; ok=0
        fi
        if sudo lsof -p "$kp" 2>/dev/null | grep -q /dev/nvidia; then
            echo "  kwin_wayland still has /dev/nvidia* open: the GPU cannot sleep"; ok=0
        else
            echo "  kwin_wayland holds no NVIDIA device: good"
        fi
    fi
    echo
    if [[ $ok -eq 1 ]]; then echo "OK: dGPU is sleeping."; else echo "NOT OK: see the lines above."; return 1; fi
}

case "${1:-}" in
    apply)  do_apply ;;
    revert) do_revert ;;
    check)  do_check ;;
    *) sed -n '2,15p' "$0"; exit 1 ;;
esac