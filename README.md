# Linux Installer Script for Fedora and Tumbleweed

Repo contains installer scripts for common packages I use and repository directory for my projects and favorite 3rd party

Also for zephyrus g14 2020 (4900hs rtx2060 variant) a power helper service (fan curves, boost, panel refresh rate, nvidia device nodes) and nvidia dgpu tamer for power saving purposes exist

> **Note:** Nvidia Tamer is kde and plasma based. Login parts changes in gnome or xorg stuff

> **For VSCode:** To prevent dgpu usage add this environment variable for launch options at kde menu or desktop config ***__EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json 'VK_LOADER_DRIVERS_SELECT=*radeon*'***

> **For KiCad:** KiCad (In version 10) messes up in wayland. Add environment variable to force it run on xorg session ***GDK_BACKEND=x11***

## G14 Power Helper

Zephyrus G14 2020 version. One systemd service (`g14powerhelper.service`) runs at boot, after resume and on every platform profile change and does:

- `nvidia-modprobe -c 0 -u` (load NVIDIA + UVM modules, create `/dev/nvidia*` nodes)
- CPU boost off + custom fan curve for the current profile (needs kernel 7+ for asus pwm control)
- Built-in panel refresh rate via `kscreen-doctor`: `eDP-1` 1920x1080@60 in quiet (power saver), @120 in balanced/performance. Only when a Plasma Wayland session is running.
- WiFi power save via `iw` on every wireless interface: on in quiet (power saver), off in balanced/performance (driver default is always on, which hurts latency and throughput).

You can change curve percentages, panel output and refresh rates at the top of `g14powerhelper.sh`.

How to run:
```bash
chmod +x installer.sh
./installer.sh install
./installer.sh remove
./installer.sh status
./installer.sh test
```

### Is it working?
Test if its working with command (Swap power modes during command works and see):

```bash
journalctl -fu g14powerhelper.service
```

or pwm custom modes should be enabled via flags `1`

```bash
HW=$(dirname "$(grep -l asus_custom_fan_curve /sys/class/hwmon/hwmon*/name)")
cat $HW/pwm1_enable $HW/pwm2_enable /sys/devices/system/cpu/cpufreq/boost
# expected: 1 1 0
```

### Power Status Check

Current drawed from battery in microwatts:
```bash
cat /sys/class/power_supply/BAT0/status
awk '{printf "%.1f W\n", $1/1e6}' /sys/class/power_supply/BAT0/power_now
```

Temp and FAN RPM:
```bash
watch -n1 "sensors asus-isa-000a k10temp-pci-00c3"
```

Also you can perform stress test in other terminal:
```bash
stress-ng --cpu 0 --timeout 120s     # in another terminal
```

## For GPU powersave

> Do not run it with sudo priviliges

```bash
chmod +x gpu-powersave.sh
./gpu-powersave.sh apply     # then reboot
./gpu-powersave.sh check     # after reboot
./gpu-powersave.sh revert    # undo everything it installed
```

### dGPU Status Check

These are the manual versions of `./gpu-powersave.sh check`. `0000:01:00.0` is the RTX 2060 (find yours with `lspci -D | grep -i nvidia`).

> **Note:** Do not use `nvidia-smi` to check if the dGPU sleeps, it wakes the dGPU up.

Is it sleeping? (close Steam etc. and wait ~15 s first):
```bash
cat /sys/bus/pci/devices/0000:01:00.0/power/runtime_status   # want: suspended
cat /sys/bus/pci/devices/0000:01:00.0/power_state            # want: D3cold
```

Watch it live while opening and closing programs:
```bash
watch -n1 cat /sys/bus/pci/devices/0000:01:00.0/power/runtime_status
```

Which programs keep it awake? (want: no output):
```bash
sudo lsof /dev/nvidia* 2>/dev/null | awk 'NR>1{print $1" (pid "$2")"}' | sort -u
```

Driver settings:
```bash
grep DynamicPowerManagement: /proc/driver/nvidia/params                     # want: 1 (coarse)
sudo cat /sys/module/nvidia_drm/parameters/modeset                          # want: N
grep -hE "Runtime D3|Video Memory:" /proc/driver/nvidia/gpus/*/power        # '?' = dGPU is asleep
```

Is KWin only on the iGPU?
```bash
ls -l /dev/dri/igpu /dev/dri/dgpu
sudo cat /proc/$(pgrep -u $USER -x kwin_wayland)/environ | tr '\0' '\n' | grep -E 'KWIN_DRM|EGL_VENDOR'
sudo lsof -p $(pgrep -u $USER -x kwin_wayland) 2>/dev/null | grep /dev/nvidia    # want: no output
```

### KDE Built-In Screen refresh rate change

Handled by `g14powerhelper.service` (see G14 Power Helper above), no KDE Power Management commands needed.
If you added `kscreen-doctor` commands under Settings->Power Management->"When entering XXX state" before, remove them so they don't fight with the service.