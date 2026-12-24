# 003 — Evaluasi & Pembersihan Overlay

**Status:** In Progress / Experiment

## What (Apa)
Mencoba menghapus seluruh atau sebagian RRO overlay di `overlay/` sementara, melakukan build, lalu menambahkan kembali hanya value overlay yang benar-benar diperlukan oleh hardware/ROM Infinix X670.

## Why (Mengapa)
Saat ini ada 6 paket overlay (`FrameworksResTarget`, `SettingsProviderResTarget`, `SettingsResTarget`, `SystemUIResTarget`, `TetheringConfigTarget`, `WifiResTarget`) yang sebagian membawa sisa ROM lain (mis. `lunaris_strings.xml`) atau kemungkinan berisi override yang sudah usang/tidak sesuai dengan Android 15 / LineageOS 22.2.

## Who (Siapa)
Maintainer device tree Infinix X670.

## When (Kapan)
Tahap 2 rewrite, setelah perubahan full 64-bit (`002`) di-commit.

## Where (Di mana)
- `overlay/*`
- `device.mk` (daftar `PRODUCT_PACKAGES` untuk RRO overlay)

## How (Bagaimana)
1. Hapus/nonaktifkan overlay di `device.mk` dan/atau direktori `overlay/`.
2. Lakukan test build untuk memverifikasi tidak ada error dependensi RRO.
3. Boot & audit kebutuhan minimum (power_profile, cutout/rounded corners, brightness, Wi-Fi/tethering config, defaults SettingsProvider).
## Hasil Build (2026-12-24)
Build `lunch lineage_X670-bp1a-eng && m installclean && m bacon` dengan seluruh 6 overlay dinonaktifkan **SUKSES (`exit 0`, 13m30s)**.

Langkah selanjutnya: boot test hasil build untuk mengecek apakah ada kekurangan fungsional (brightness, cutout, rounded corner, `power_profile`, tethering/Wi-Fi, defaults SettingsProvider) sebelum menghapus direktori `overlay/` secara permanen.
