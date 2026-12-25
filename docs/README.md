# Dokumentasi Rewrite Device Tree Infinix X670

Dokumentasi ini mencatat setiap keputusan teknis dalam proses rewrite device tree **Infinix X670 (NOTE 12 / MT6781 / Helio G96)** dari awal dengan format **5W+1H** (What, Why, Who, When, Where, How).

## Konteks Dasar
- **Device:** Infinix X670 (`MT6781`, UFS, Virtual A/B, shipping API 31)
- **Target ROM / Android:** LineageOS 22.2 (Android 15)
- **Source of Truth (Firmware Dump):** `/home/rd/Projects/android/kernel/x670/Infinix-Note-12-X670-13-11`
  - System fingerprint: `Infinix/TSSI/FULL-64:13/TP1A.220624.014/240224V142:user/release-keys` (Android 13 / SDK 33)
  - Vendor fingerprint: `Infinix/X670-GL/Infinix-X670:12/SP1A.210812.016/240224V150:user/release-keys` (Android 12 / SDK 31)
  - Preloader: `preloader_x670_h814.bin`

## Decision Log

| ID | Judul | Status | Dokumen |
|---|---|---|---|
| 001 | Strategi Rewrite Bertahap & Source of Truth | Accepted | [001-rewrite-strategy.md](001-rewrite-strategy.md) |
| 002 | Migrasi ke Full 64-bit | Superseded by `011` (awalnya rejected karena 12 daemon MTK 32-bit; kini tercapai di barebone) | [002-full-64-bit.md](002-full-64-bit.md) |
| 003 | Evaluasi & Pembersihan Overlay | Accepted / Removed | [003-overlay-cleanup-plan.md](003-overlay-cleanup-plan.md) |
| 004 | Trim Down Device Tree (`P661N/minimal` ref) | Accepted | [004-trim-down.md](004-trim-down.md) |
| 005 | Migrasi Modul Kernel ke `BOARD_VENDOR_KERNEL_MODULES` | Accepted / Verified | [005-vendor-kernel-modules.md](005-vendor-kernel-modules.md) |
| 006 | Build Vanilla (Tanpa GMS/GApps) | Accepted | [006-vanilla-build.md](006-vanilla-build.md) |
| 007 | Split Kernel Headers ke `device/common/kernel-headers` | Accepted | [007-common-kernel-headers.md](007-common-kernel-headers.md) |
| 008 | Drop Service Batch 1 (Minimal Booting Tree) | Accepted / Verified | [008-drop-batch-1.md](008-drop-batch-1.md) |
| 009 | Hasil Eksperimen Minimal Booting Tree (Batas 8 Service) | Accepted / Verified | [009-minimal-boot-results.md](009-minimal-boot-results.md) |
| 010 | Barebone Device Tree Pass (`vendor.img` 64 MB) | Accepted / Verified | [010-barebone-tree.md](010-barebone-tree.md) |
| 011 | Pure 64-bit (`arm64-v8a` only) & `ext4` `vendor.img` | Accepted / Verified | [011-pure-64-bit-ext4-vendor.md](011-pure-64-bit-ext4-vendor.md) |
| 012 | Audit Trim Pass (Sepolicy, `ueventd.rc`, MEOW/EGL & `mcRegistry`) | Accepted / Verified | [012-audit-trim-pass.md](012-audit-trim-pass.md) |
| 013 | Trim Lanjutan (`init.mt6781.usb.rc`, `init.mt6781.rc`, `device.mk`) | Accepted / Verified | [013-usb-rc-and-device-mk-trim.md](013-usb-rc-and-device-mk-trim.md) |
| 014 | PoC Source-Built AIDL `IUsb` v3 (`extcon` Backend) | Accepted / Verified (PoC) | [014-aidl-usb-extcon-poc.md](014-aidl-usb-extcon-poc.md) |
| 015 | Second-Pass Barebone Trim | Accepted | [015-second-pass-trim.md](015-second-pass-trim.md) |
| 016 | Migrasi `erofs`, Stock `ueventd.rc`, VINTF/OTA `m bacon`, & Fix MDP Wallpaper | Accepted / Verified | [016-erofs-vintf-bacon-and-mdp-fix.md](016-erofs-vintf-bacon-and-mdp-fix.md) |
| 017 | Investigasi ADB/`ro.debuggable` crDroid 15, Offline Edit `system.img`, & SELinux Permissive Kernel | Accepted / Verified | [017-crdroid15-adb-debug-and-selinux-permissive.md](017-crdroid15-adb-debug-and-selinux-permissive.md) |
| 018 | Lineage Lights HAL (`android.hardware.light-service.lineage`) | Accepted / Build Verified | [018-lineage-light.md](018-lineage-light.md) |
| 019 | Runtime ARM32 untuk daemon vendor, Zygote 64-bit | Build terverifikasi | [019-native-multilib.md](019-native-multilib.md) |
| 020 | Fuel gauge MTK dan kalibrasi NVRAM | Level terverifikasi, kalibrasi tertunda | [020-fuel-gauge.md](020-fuel-gauge.md) |
| 021 | Validasi fitur X670 terhadap charter LineageOS | Diperbarui (RRO/SF/Codec2/SoftAP/Call) | [021-charter-validation.md](021-charter-validation.md) |
| 022 | Multi-HAL sensor MT6781 | Enumerasi berhasil; gyro/proximity tertunda | [022-sensors.md](022-sensors.md) |
| 023 | Wi-Fi MT6631 / MT6781 | STA + Hotspot WPA2/WPA3 (`ap0`) terverifikasi | [023-wifi.md](023-wifi.md) |
| 024 | Bluetooth MT6631 / MT6781 | Source service + adapter ON | [024-bluetooth.md](024-bluetooth.md) |
| 025 | Audio MTK dan Bluetooth Audio | Musik + loudspeaker call OK; earpiece & BT vol 1/15 pending | [025-audio.md](025-audio.md) |
| 026 | Hardware Media Codec2 (`c2.mtk.*` + `vpud`) | 13/13 HW codec + HW `h264` encode verified | [026-codec2.md](026-codec2.md) |
| 027 | Performance Tuning (SF, PowerHAL, Kernel, Affinity 6+2) | Cold L3 `0.00%` / Cold SysUI `0.89%` / Shade `1.37%` | [027-performance-tuning.md](027-performance-tuning.md) |
