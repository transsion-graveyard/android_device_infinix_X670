# Android Device Tree for the Infinix NOTE 12 G96 (X670)

**Melanjutkan debug?** Mulai dari [028 — Alur debug dan serah terima](028-debug-workflow.md).

## Device Specifications

| Feature                  | Specification                                           |
|:-------------------------|:--------------------------------------------------------|
| **Chipset**              | MediaTek MT6781 Helio G96 (12nm)                        |
| **CPU**                  | Octa-core (2x2.05 GHz Cortex-A76 & 6x2.0 GHz Cortex-A55)|
| **GPU**                  | Mali-G57 MC2                                            |
| **Memory**               | 8GB RAM                                                 |
| **Storage**              | 128GB/256GB UFS (dedicated microSDXC slot)              |
| **Display**              | 6.7" AMOLED, 1080x2400 pixels, 20:9 (~393 ppi)          |
| **Camera (Rear)**        | 50MP f/1.6 (wide, PDAF) + 2MP f/2.4 (depth) + QVGA, 1440p@30fps |
| **Camera (Front)**       | 16MP, 1080p@30fps                                       |
| **Battery**              | 5000 mAh Li-Po with 33W Fast Charging (USB Type-C 2.0, OTG) |
| **Android Version**      | Android 12, XOS 10.6 (shipping API 31)                  |
| **Connectivity**         | GSM / HSPA / LTE, Dual SIM, Wi-Fi 802.11 a/b/g/n/ac, Bluetooth, GPS |
| **Audio**                | Dual stereo speakers, 3.5mm jack                        |
| **Sensors**              | Fingerprint (side-mounted), accelerometer, proximity, compass |
| **Colors**               | Volcanic Grey, Tuscany Blue, Alpine White               |
| **Models**               | X670                                                    |
| **Architecture**         | ARM64 (64-bit apps, native ARM32 runtime for vendor daemons) |

Source: [GSMArena](https://www.gsmarena.com/infinix_note_12_g96-11526.php)

## Device Picture

![Infinix NOTE 12 G96](https://fdn2.gsmarena.com/vv/bigpic/infinix-note12-g96.jpg)

## Credits

- [LineageOS](https://github.com/LineageOS)
- [crDroid Android](https://github.com/crdroidandroid)
- [transsion-graveyard](https://github.com/transsion-graveyard)
- [mt6781-devs](https://github.com/mt6781-devs)

## Decision Log

| ID | Judul | Status | Dokumen |
|---|---|---|---|
| 001 | Strategi Rewrite Bertahap & Source of Truth | Accepted | [001-rewrite-strategy.md](001-rewrite-strategy.md) |
| 002 | Migrasi ke Full 64-bit | Superseded by `011` | [002-full-64-bit.md](002-full-64-bit.md) |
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
| 021 | Validasi fitur X670 terhadap charter LineageOS | Diperbarui (RRO/SF/Codec2/SoftAP/Call/IMS/PQ) | [021-charter-validation.md](021-charter-validation.md) |
| 022 | Multi-HAL sensor MT6781 | Enumerasi berhasil; gyro/proximity tertunda | [022-sensors.md](022-sensors.md) |
| 023 | Wi-Fi MT6631 / MT6781 | STA + Hotspot WPA2/WPA3 (`ap0`) terverifikasi | [023-wifi.md](023-wifi.md) |
| 024 | Bluetooth MT6631 / MT6781 | Source service + adapter ON | [024-bluetooth.md](024-bluetooth.md) |
| 025 | Audio MTK dan Bluetooth Audio | Musik + loudspeaker call OK; earpiece & BT vol 1/15 pending | [025-audio.md](025-audio.md) |
| 026 | Hardware Media Codec2 (`c2.mtk.*` + `vpud`) | 13/13 HW codec + HW `h264` encode verified | [026-codec2.md](026-codec2.md) |
| 027 | Performance Tuning (SF, PowerHAL, Kernel, Affinity 6+2) | Cold L3 `0.00%` / Cold SysUI `0.89%` / Shade `1.37%` | [027-performance-tuning.md](027-performance-tuning.md) |
| 028 | Alur debug X670 dan serah terima | Baseline, A/B, Perfetto, rollback, uji rilis | [Panduan](028-debug-workflow.md) · [SQL](028-frametimeline.sql) |
| 029 | Deep sleep (`deep` vs `s2idle`) & wakeup modem | `deep` flashed (`0` `R12_SCP2SPM`); `CCIF_AP_DATA`/`ttyC0` wakeup tersisa | [029-deep-sleep.md](029-deep-sleep.md) |
| 030 | Offline charger (`kpoc_charger`) C11 di `vendor/TranssionParts` | Live verified (`logo_b` 61-slot, DRM, Power ON/OFF & long-press) | [030-kpoc-charger.md](030-kpoc-charger.md) |
| 031 | PowerOffAlarm (`rtc`) & `PowerOffAlarmBridge` untuk Google Clock | Live verified (`SET`/`UPDATE`/`CANCEL`, `bootreason=rtc`, alarm berbunyi) | [031-poweroff-alarm.md](031-poweroff-alarm.md) |
| 032 | `lmkd`, MGLRU, Droidspaces dan Docker | Resolved di kernel `#144` (Classic LRU + BPF netns bypass); `kaliw` `4.1 GB` & Juice Shop (`65532`) HTTP 200 | [032-lmkd-dirty-writeback.md](032-lmkd-dirty-writeback.md) |
| 033 | Play Store (`ro.opengles.version` & dEQP) dan investigasi Play Integrity | Live verified (`reqGlEsVersion=0x30002`, dEQP `132383489`, 0 crash/denial); Integrity tetap `BASIC` | [033-play-store-opengles-and-integrity.md](033-play-store-opengles-and-integrity.md) |

## Copyright

```
Copyright (C) 2025 The LineageOS Project
SPDX-License-Identifier: Apache-2.0
```
