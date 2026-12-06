#!/bin/bash
set -euo pipefail

sleep 1   # let the EC settle after a profile switch

# Wait up to 10 s for the asus hwmon device (boot race)
for _ in {1..20}; do
    f=$(grep -l asus_custom_fan_curve /sys/class/hwmon/hwmon*/name 2>/dev/null || true)
    [ -n "$f" ] && break
    sleep 0.5
done    
[ -n "$f" ] || { echo "g14-fan: hwmon device not found" >&2; exit 1; }
HW=$(dirname "$f")

# Disable boost in every mode
echo 0 > /sys/devices/system/cpu/cpufreq/boost
MODE=$(cat /sys/firmware/acpi/platform_profile)

TEMPS=(30 40 50 60 70 75 80 90)

# Fan duty in percent
QUIET=(0 0 0 10 15 25 30 60)
BALANCED=(0 0 10 15 25 40 50 65)
PERFORMANCE=(0 15 20 25 30 50 60 70)

case "$MODE" in
    quiet)       declare -n CURVE=QUIET ;;
    balanced)    declare -n CURVE=BALANCED ;;
    performance) declare -n CURVE=PERFORMANCE ;;
    *) echo "g14-fan: unknown profile '$MODE', skipping" >&2; exit 0 ;;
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
echo "g14-fan: applied '$MODE' curve"