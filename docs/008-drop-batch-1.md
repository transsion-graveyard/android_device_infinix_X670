# 008 — Drop Service Batch 1 (Eksperimen Minimal Booting Tree)

**Status:** Accepted / Verified — lihat hasil lengkap & batas minimal 8 service di [009-minimal-boot-results.md](009-minimal-boot-results.md)

## What (Apa)
Menghapus service dan paket non-esensial Batch 1 dari `device.mk` beserta entri VINTF terkait di `configs/vintf/manifest.xml`:
- `android.hardware.biometrics.fingerprint@2.1-service`
- `PowerOffAlarm`
- `android.hardware.cas@1.2-service-lazy:64`
- `android.hardware.secure_element@1.2.vendor:64` (+ entri `manifest.xml`)
- `android.hardware.tetheroffload.{config@1.0,control@1.0,control@1.1}.vendor` (+ entri `manifest.xml`)
- `$(call inherit-product, vendor/mediatek/ims/ims.mk)`
- `MtkInCallService`

## Why (Mengapa)
Tujuan rewrite saat ini adalah mencari batas minimal device tree Infinix X670 yang masih dapat boot bersih ke crDroid 15 / Android 15 (bukan menjaga seluruh fitur opsional tetap aktif). Batch 1 berisi periferal dan stack tambahan yang paling kecil risikonya terhadap proses boot.

## Who (Siapa)
Maintainer device tree Infinix X670.

## When (Kapan)
Tahap 7 rewrite (2026-12-24), setelah build vanilla awal berhasil boot dengan SELinux `Enforcing` dan 0 crash.

## Where (Di mana)
- `device.mk`
- `configs/vintf/manifest.xml`

## How (Bagaimana)
1. Hapus paket Batch 1 dari `device.mk` dan entri VINTF terkait dari `configs/vintf/manifest.xml`.
2. Sync ke server dan jalankan `m vendorimage systemextimage productimage` (atau `m bacon` untuk zip OTA).
3. Verifikasi boot & log (`sys.boot_completed=1`, 0 crash, SELinux `Enforcing`).
