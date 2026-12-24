# 009 — Hasil Eksperimen Minimal Booting Tree (Offline `vendor.img`)

**Status:** Verified on Hardware (ASALE37681000041)

## What (Apa)
Menguji secara bertahap seberapa minimal partisi `vendor` Infinix X670 yang masih dapat boot bersih (`sys.boot_completed = 1`, SELinux `Enforcing`, 0 crash) pada **crDroid 15 / LineageOS 22.2 (Android 15)** dengan metode offline repack zero-loss (`sudo mount -o loop,ro` + `sudo cp -a` + `sudo mkfs.erofs -zlz4`).

## Why (Mengapa)
Mengetahui batas keras (*hard floor*) service vendor MTK/AOSP yang benar-benar wajib untuk proses boot Android 15 tanpa membuang bandwidth untuk berulang kali mendownload image besar dari build server.

## Who (Siapa)
Maintainer device tree Infinix X670.

## When (Kapan)
2026-12-24 (setelah build vanilla + `BOARD_VENDOR_KERNEL_MODULES` berhasil boot).

## Where (Di mana)
- Eksperimen offline pada baseline `/home/rd/Projects/android/custom-rom/x670/imgs/vendor.img`
- Penerapan permanen di `device.mk`, `configs/vintf/manifest.xml`, `configs/props/system.prop`, `configs/props/vendor.prop`, serta penghapusan `configs/{hals.conf,thermal_info_config.json,wifi/,media/,powerhint.json}`

## How (Bagaimana) — Matriks Hasil Uji Empiris

| Batch | Yang Di-drop | Hasil Boot | SELinux / Error |
|---|---|---|---|
| Baseline (Vanilla, no `overlay/`, no `vndk/`) | `overlay/`, `vndk/`, `patches/`, `vendorsetup.sh`, `vendor_logtag.mk`, `Android.mk`, `upload-release.sh` | ✅ `sys.boot_completed=1` | `Enforcing`, 0 crash |
| Batch 1 (`device.mk` + `manifest.xml` saja) | `fingerprint@2.1`, `PowerOffAlarm`, `cas@1.2`, `secure_element@1.2`, `tetheroffload`, `ims.mk`, `MtkInCallService` | ❌ Stall | `mtk_secure_element_hal_service` blob di `vendor.img` exit 4× karena entri VINTF dihapus |
| Batch 1 + Batch 2 (`vendor_b2_exact.img`) | Sisa blob Batch 1 + Camera, Sensors, BT, Wi-Fi, Thermal, Vibrator, Light, DRM (Clearkey+Widevine), GNSS, NN, VoLTE/IMS/BIP/WFCA/VT | ✅ `sys.boot_completed=1` (~57s) | `Enforcing`, 0 crash, 0 `*:E` |
| Batch 3a (`vendor_b3a.img`) | RIL/modem (`mtkfusionrild`, `gsm0710muxd`, `ccci_*`), `mms`, `mmagent`, `keymaster_attestation`, `wmt_drv`, `connfem`, `fpsgo`, `vpud`, `fuelgauged_nvram` | ✅ `sys.boot_completed=1` | `Enforcing`, 0 crash |
| **Batch 3b (`vendor_b3b.img`)** | `media.c2`, `power-libperfmgr`, `mtkpower`, `pq`, `nvram` | ✅ **`sys.boot_completed=1` (~120s)** | `Enforcing`, 0 crash *(catatan: spam log ringan ~30ms dari `hwcomposer: [IPqDevice] Can't get PQ service`)* |
| Batch 3c (`vendor_b3c.img`) | `android.hardware.audio.service` + `memtrack` | ❌ **Stuck di `bootanim`** | `AS.AudioService: Audioserver died.` (`setRttEnabled: -32`) |

## Batas Minimal Terbukti (8 Service di `/vendor/bin/hw/`)
1. `android.hardware.audio.service` *(wajib — tanpa ini `audioserver` mati dan boot berhenti)*
2. `android.hardware.gatekeeper@1.0-service`
3. `android.hardware.graphics.allocator@4.0-service-mediatek`
4. `android.hardware.graphics.composer@2.3-service`
5. `android.hardware.health-service.mediatek`
6. `android.hardware.keymaster@4.1-service.trustonic`
7. `android.hardware.memtrack-service.mediatek`
8. `android.hardware.usb@1.2-service-mediatekv2` *(untuk ADB/USB)*

> **Catatan opsional:** Tambahkan kembali `vendor.mediatek.hardware.pq@2.2-service` (atau matikan PQ di `hwcomposer`) jika ingin menghilangkan spam log `hwcomposer: [IPqDevice] Can't get PQ service`.
