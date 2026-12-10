#!/usr/bin/env bash
# LineageOS Device Support Requirements (DSR) Automated Bringup Test Script
# Usage: ./test_dsr.sh [adb-serial]

set -u

ADB="adb"
if [[ $# -ge 1 ]]; then
    ADB="adb -s $1"
fi

RED='\033[0;31m'
GRN='\033[0;32m'
YLW='\033[0;33m'
CYN='\033[0;36m'
BLD='\033[1m'
RST='\033[0m'

PASS=0
WARN=0
FAIL=0

pass() { echo -e "  [${GRN}PASS${RST}] $*"; PASS=$((PASS + 1)); }
warn() { echo -e "  [${YLW}WARN${RST}] $*"; WARN=$((WARN + 1)); }
fail() { echo -e "  [${RED}FAIL${RST}] $*"; FAIL=$((FAIL + 1)); }
hdr()  { echo -e "\n${BLD}${CYN}=== $* ===${RST}"; }

# Verify device connected
if ! $ADB get-state >/dev/null 2>&1; then
    echo -e "${RED}ERROR: No ADB device connected.${RST}"
    exit 1
fi

# Helper: run command with root if already uid 0, otherwise fall back to `su -c` if available
HAS_ROOT=0
if [[ "$($ADB shell id -u 2>/dev/null | tr -d '\r')" == "0" ]]; then
    HAS_ROOT=1
elif $ADB shell "su -c id -u" 2>/dev/null | tr -d '\r' | grep -qx "0"; then
    HAS_ROOT=2
fi

rsh() {
    if [[ "$HAS_ROOT" -eq 2 ]]; then
        $ADB shell "su -c '$1'"
    else
        $ADB shell "$1"
    fi
}

MODEL=$($ADB shell getprop ro.product.model | tr -d '\r')
DEVICE=$($ADB shell getprop ro.product.device | tr -d '\r')
ANDROID_VER=$($ADB shell getprop ro.build.version.release | tr -d '\r')
SDK=$($ADB shell getprop ro.build.version.sdk | tr -d '\r')
KERNEL=$($ADB shell uname -r | tr -d '\r')

echo -e "${BLD}LineageOS DSR Bringup Test — ${MODEL} (${DEVICE})${RST}"
echo "Android ${ANDROID_VER} (API ${SDK}) | Kernel ${KERNEL} | Root: $([[ $HAS_ROOT -gt 0 ]] && echo yes || echo no)"

# 1. Boot, Stability & SELinux
hdr "1. Boot, Stability & SELinux"
BOOT=$($ADB shell getprop sys.boot_completed | tr -d '\r')
[[ "$BOOT" == "1" ]] && pass "sys.boot_completed=1" || fail "sys.boot_completed='$BOOT'"

SELINUX=$($ADB shell getenforce | tr -d '\r')
[[ "$SELINUX" == "Enforcing" ]] && pass "SELinux is Enforcing" || fail "SELinux is $SELINUX (DSR requires Enforcing)"

AVC_CNT=$(rsh "dmesg | grep -c 'avc:  denied'" 2>/dev/null | tr -d '\r')
if [[ "${AVC_CNT:-0}" -eq 0 ]]; then
    pass "Zero SELinux denials in dmesg"
else
    warn "${AVC_CNT} SELinux denials in dmesg"
fi

CRASH_CNT=$($ADB logcat -b crash -d 2>/dev/null | grep -cE "Fatal signal|FATAL EXCEPTION" || true)
if [[ "${CRASH_CNT:-0}" -eq 0 ]]; then
    pass "Zero fatal crashes in logcat crash buffer"
else
    fail "${CRASH_CNT} fatal crash(es) in logcat crash buffer"
fi

# 2. Encryption
hdr "2. Encryption"
CRYPTO_STATE=$($ADB shell getprop ro.crypto.state | tr -d '\r')
CRYPTO_TYPE=$($ADB shell getprop ro.crypto.type | tr -d '\r')
if [[ "$CRYPTO_STATE" == "encrypted" ]]; then
    pass "Encryption enabled (state=$CRYPTO_STATE, type=$CRYPTO_TYPE)"
else
    fail "Encryption state='$CRYPTO_STATE' (expected encrypted)"
fi
$ADB shell "ps -A | grep -q keystore2" && pass "keystore2 running" || fail "keystore2 not running"
$ADB shell "ps -A | grep -qE 'keymaster|keymint'" && pass "Keymaster/KeyMint HAL running" || warn "Keymaster/KeyMint HAL not found"
$ADB shell "ps -A | grep -q gatekeeper" && pass "Gatekeeper HAL running" || warn "Gatekeeper HAL not found"

# 3. Display (auto-wake screen)
hdr "3. Display"
$ADB shell "input keyevent KEYCODE_WAKEUP" >/dev/null 2>&1
sleep 1
$ADB shell "ps -A | grep -q surfaceflinger" && pass "SurfaceFlinger running" || fail "SurfaceFlinger not running"
$ADB shell "ps -A | grep -qE 'composer@|composer3'" && pass "HWComposer HAL running" || fail "HWComposer HAL not running"
DISP_DUMP=$($ADB shell "dumpsys display" 2>/dev/null | tr -d '\r')
DISP_MODE=$(echo "$DISP_DUMP" | grep -m1 'real ' | sed 's/^[[:space:]]*//')
[[ -n "$DISP_MODE" ]] && pass "Display info: ${DISP_MODE:0:90}" || fail "No display info"
BL=$(rsh "cat /sys/class/leds/lcd-backlight/brightness 2>/dev/null" | tr -d '\r')
BL_MAX=$(rsh "cat /sys/class/leds/lcd-backlight/max_brightness 2>/dev/null" | tr -d '\r')
if [[ -n "$BL" ]]; then
    [[ "$BL" -gt 0 ]] && pass "Backlight active: ${BL}/${BL_MAX}" || warn "Backlight is 0/${BL_MAX}"
else
    warn "Backlight sysfs /sys/class/leds/lcd-backlight/brightness not found"
fi

# 4. Audio
hdr "4. Audio"
$ADB shell "ps -A | grep -q audioserver" && pass "audioserver running" || fail "audioserver not running"
$ADB shell "ps -A | grep -qE 'audio\.service|android\.hardware\.audio'" && pass "Audio HAL running" || fail "Audio HAL not running"
AUDIO_OUT=$($ADB shell "dumpsys media.audio_flinger" 2>/dev/null | grep -c 'Output thread' || true)
[[ "${AUDIO_OUT:-0}" -gt 0 ]] && pass "AudioFlinger has ${AUDIO_OUT} output thread(s)" || fail "AudioFlinger has no output threads"

# 5. Wi-Fi (auto-enable if off)
hdr "5. Wi-Fi"
$ADB shell "ps -A | grep -q android.hardware.wifi-service" && pass "Wi-Fi HAL running" || fail "Wi-Fi HAL not running"
$ADB shell "ps -A | grep -q wpa_supplicant" && pass "wpa_supplicant running" || fail "wpa_supplicant not running"
$ADB shell "test -f /vendor/etc/wifi/wpa_supplicant.conf" && pass "/vendor/etc/wifi/wpa_supplicant.conf present" || warn "/vendor/etc/wifi/wpa_supplicant.conf missing"
WIFI_STATUS=$($ADB shell "cmd wifi status" 2>/dev/null | head -n 1 | tr -d '\r')
if [[ "$WIFI_STATUS" != *"enabled"* ]]; then
    $ADB shell "cmd wifi set-wifi-enabled enabled" >/dev/null 2>&1
    sleep 3
    WIFI_STATUS=$($ADB shell "cmd wifi status" 2>/dev/null | head -n 1 | tr -d '\r')
fi
[[ "$WIFI_STATUS" == *"enabled"* ]] && pass "Wi-Fi status: $WIFI_STATUS" || fail "Wi-Fi failed to enable: $WIFI_STATUS"
rsh "ip link show wlan0 >/dev/null 2>&1" && pass "wlan0 interface exists" || fail "wlan0 interface missing"

# 6. Bluetooth (auto-enable if off)
hdr "6. Bluetooth"
$ADB shell "ps -A | grep -qE 'bluetooth@|bluetooth-service|com\.android\.bluetooth'" && pass "Bluetooth HAL/service running" || fail "Bluetooth HAL/service not running"
BT_DUMP=$($ADB shell "dumpsys bluetooth_manager" 2>/dev/null | tr -d '\r')
if ! echo "$BT_DUMP" | grep -qE "State:[[:space:]]+ON|enabled: true"; then
    $ADB shell "cmd bluetooth_manager enable" >/dev/null 2>&1
    sleep 3
    BT_DUMP=$($ADB shell "dumpsys bluetooth_manager" 2>/dev/null | tr -d '\r')
fi
BT_STATE=$(echo "$BT_DUMP" | grep -m1 -E 'State:|state:' | sed 's/^[[:space:]]*//')
BT_ADDR=$(echo "$BT_DUMP" | grep -m1 -E 'Address:|address:' | sed 's/^[[:space:]]*//')
if echo "$BT_DUMP" | grep -qE "State:[[:space:]]+ON|enabled: true"; then
    pass "Bluetooth enabled (${BT_STATE:-ON}, ${BT_ADDR:-no-addr})"
else
    fail "Bluetooth failed to enable (${BT_STATE:-OFF})"
fi

# 7. RIL / Telephony
hdr "7. RIL / Telephony"
BASEBAND=$($ADB shell getprop gsm.version.baseband | tr -d '\r')
[[ -n "$BASEBAND" ]] && pass "Baseband: $BASEBAND" || fail "Baseband empty (modem/RIL issue)"
$ADB shell "ps -A | grep -qE 'rild|mtkrild|radio'" && pass "RIL daemon/HAL running" || fail "RIL daemon/HAL not running"
SIM_STATE=$($ADB shell getprop gsm.sim.state | tr -d '\r')
pass "SIM state: ${SIM_STATE:-UNKNOWN}"

# 8. GPS / GNSS
hdr "8. GPS / GNSS"
$ADB shell "ps -A | grep -qE 'gnss|mnld'" && pass "GNSS HAL/daemon running" || warn "GNSS HAL/mnld not running"
LOC_DUMP=$($ADB shell "dumpsys location" 2>/dev/null | tr -d '\r')
echo "$LOC_DUMP" | grep -q 'gps provider' && pass "LocationManager has gps provider" || fail "gps provider missing in LocationManager"

# 9. Camera
hdr "9. Camera"
$ADB shell "ps -A | grep -q cameraserver" && pass "cameraserver running" || fail "cameraserver not running"
$ADB shell "ps -A | grep -qE 'camerahalserver|camera\.provider'" && pass "Camera HAL running" || fail "Camera HAL not running"
CAM_DUMP=$($ADB shell "dumpsys media.camera" 2>/dev/null | tr -d '\r')
CAM_CNT=$(echo "$CAM_DUMP" | grep -m1 'Number of camera devices:' | awk '{print $NF}')
if [[ "${CAM_CNT:-0}" -gt 0 ]]; then
    pass "Detected ${CAM_CNT} camera device(s)"
else
    fail "0 camera devices detected"
fi

# 10. Video Recording & Hardware Codecs
hdr "10. Video Recording & Codecs"
$ADB shell "ps -A | grep -qE 'media\.c2|mediaswcodec'" && pass "Codec2 service(s) running" || fail "No Codec2 service running"
$ADB shell "ps -A | grep -q vpud" && pass "vpud running" || warn "vpud not running"
$ADB shell "input keyevent KEYCODE_WAKEUP" >/dev/null 2>&1
sleep 1
REC_OUT=$($ADB shell "screenrecord --time-limit 1 /data/local/tmp/_dsr_test.mp4 2>&1; echo EXIT=\$?" | tr -d '\r')
$ADB shell "rm -f /data/local/tmp/_dsr_test.mp4" >/dev/null 2>&1
if [[ "$REC_OUT" == *"EXIT=0"* ]]; then
    pass "Hardware video encoding (screenrecord 1s) succeeded"
else
    fail "Hardware video encoding failed: $(echo "$REC_OUT" | tr '\n' ' ')"
fi

# 11. Fingerprint
hdr "11. Fingerprint"
$ADB shell "ps -A | grep -qE 'biometrics\.fingerprint|fingerprint'" && pass "Fingerprint HAL running" || warn "Fingerprint HAL not running"
FP_INFO=$($ADB shell "dumpsys fingerprint" 2>/dev/null | tr -d '\r' | grep -m1 -iE 'sensorId|hal' | sed 's/^[[:space:]]*//')
[[ -n "$FP_INFO" ]] && pass "Fingerprint service: ${FP_INFO:0:80}" || warn "No fingerprint sensor reported"

# 12. Sensors
hdr "12. Sensors (Accel, Gyro, Proximity, Light)"
SENSORS=$($ADB shell "dumpsys sensorservice" 2>/dev/null | tr -d '\r')
for s in "Accelerometer" "Light" "Proximity" "Gyroscope" "Magnetometer"; do
    if echo "$SENSORS" | grep -qi "$s"; then
        pass "Sensor present: $s"
    else
        warn "Sensor not listed: $s"
    fi
done

# 13. USB & Filesystems (exFAT / F2FS)
hdr "13. USB & Filesystems"
USB_CFG=$($ADB shell getprop sys.usb.config | tr -d '\r')
[[ -n "$USB_CFG" ]] && pass "USB config: $USB_CFG" || fail "sys.usb.config empty"
FS=$($ADB shell cat /proc/filesystems | tr -d '\r')
echo "$FS" | grep -qi "exfat" && pass "Kernel supports exFAT" || warn "Kernel exFAT support not found in /proc/filesystems"
echo "$FS" | grep -qi "f2fs" && pass "Kernel supports F2FS" || warn "Kernel F2FS support not found"

# 14. UI Smoothness Benchmark (gfxinfo 5x Settings <-> Home)
hdr "14. UI Smoothness (gfxinfo)"
LAUNCHER=$($ADB shell "cmd package resolve-activity --brief -c android.intent.category.HOME -a android.intent.action.MAIN" 2>/dev/null | tail -n 1 | tr -d '\r' | cut -d/ -f1)
if [[ -n "$LAUNCHER" ]]; then
    $ADB shell "input keyevent KEYCODE_HOME; sleep 1; dumpsys gfxinfo $LAUNCHER reset >/dev/null; for i in 1 2 3 4 5; do am start -n com.android.settings/.Settings >/dev/null 2>&1; sleep 1; input keyevent KEYCODE_HOME; sleep 1; done" >/dev/null 2>&1
    GFX=$($ADB shell "dumpsys gfxinfo $LAUNCHER" 2>/dev/null | tr -d '\r')
    FRAMES=$(echo "$GFX" | grep -m1 'Total frames rendered:' | awk '{print $NF}')
    JANK_LINE=$(echo "$GFX" | grep -m1 'Janky frames:' | sed 's/^[[:space:]]*//')
    P50=$(echo "$GFX" | grep -m1 '50th percentile:' | awk '{print $NF}' | tr -d 'ms')
    P90=$(echo "$GFX" | grep -m1 '90th percentile:' | awk '{print $NF}' | tr -d 'ms')
    P95=$(echo "$GFX" | grep -m1 '95th percentile:' | awk '{print $NF}' | tr -d 'ms')
    P99=$(echo "$GFX" | grep -m1 '99th percentile:' | awk '{print $NF}' | tr -d 'ms')
    if [[ "${FRAMES:-0}" -gt 10 ]]; then
        if [[ "${P95:-999}" -le 16 ]]; then
            pass "$LAUNCHER: ${FRAMES} frames, ${JANK_LINE} (50/90/95/99th: ${P50}/${P90}/${P95}/${P99}ms)"
        elif [[ "${P95:-999}" -le 25 ]]; then
            warn "$LAUNCHER: ${FRAMES} frames, ${JANK_LINE} (50/90/95/99th: ${P50}/${P90}/${P95}/${P99}ms)"
        else
            fail "$LAUNCHER: ${FRAMES} frames, ${JANK_LINE} (50/90/95/99th: ${P50}/${P90}/${P95}/${P99}ms)"
        fi
    else
        warn "$LAUNCHER: only ${FRAMES:-0} frames rendered (screen may be locked)"
    fi
else
    warn "Could not resolve default launcher package"
fi

# Summary
echo -e "\n${BLD}========================================${RST}"
echo -e "Summary: ${GRN}${PASS} PASS${RST} | ${YLW}${WARN} WARN${RST} | ${RED}${FAIL} FAIL${RST}"
echo -e "${BLD}========================================${RST}"
exit $(( FAIL > 0 ? 1 : 0 ))
