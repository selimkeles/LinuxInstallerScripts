# Linux Installer Script for Fedora and Tumbleweed

Repo contains installer scripts for common packages I use and repository directory for my projects and favorite 3rd party

Also for zephyrus g14 2020 (4900hs rtx2060 variant) fan curve controller service and nvidia dgpu tamer for power saving purposes exist

> **Note:** Nvidia Tamer is kde and plasma based. Login parts changes in gnome or xorg stuff

> **For VSCode:** To prevent dgpu usage add this environment variable for launch options at kde menu or desktop config ***__EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json 'VK_LOADER_DRIVERS_SELECT=*radeon*'***

> **For KiCad:** KiCad (In version 10) messes up in wayland. Add environment variable to force it run on xorg session ***GDK_BACKEND=x11***

## For G14 Fan Curves

Zephyrus G14 2020 version with 

It needs 7> Kernel versions for asus pwm control
You can change curve percentages in g14-fan.sh script itself.

How to run:
```bash
chmod +x g14ctl.sh
./g14ctl.sh install
./g14ctl.sh remove
./g14ctl.sh status
./g14ctl.sh test
```

### Is it working?
Test if its working with command (Swap power modes during command works and see):

```bash
journalctl -fu g14-fan.service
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