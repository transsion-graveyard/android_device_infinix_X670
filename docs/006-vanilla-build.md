# 006 — Build Vanilla (Tanpa GMS/GApps)

**Status:** Accepted

## What (Apa)
Mengubah `WITH_GMS` dan `WITH_GAPPS` di `lineage_X670.mk` dari `true` menjadi `false`.

## Why (Mengapa)
- Memastikan build dasar (bringup & verifikasi rewrite) bersih dan lebih cepat tanpa dependensi/ukuran GMS/GApps.
- Memungkinkan verifikasi partisi dan fitur inti ROM tanpa interferensi paket Google.

## Who (Siapa)
Maintainer device tree Infinix X670.

## When (Kapan)
Tahap 5 rewrite (2026-12-24).

## Where (Di mana)
- `lineage_X670.mk` (`WITH_GMS := false`, `WITH_GAPPS := false`)
- Implikasi otomatis di `BoardConfig.mk`: partisi SSI (`product`, `system`, `system_ext`) memakai `ext4` dan menyertakan `vendor/lineage/config/BoardConfigReservedSize.mk` (sedangkan `vendor` tetap `erofs`).

## How (Bagaimana)
1. Set `WITH_GMS := false` dan `WITH_GAPPS := false` di `lineage_X670.mk`.
2. Saat berpindah dari GMS → Vanilla pada tree build yang sudah ada, jalankan `m installclean` sekali sebelum build agar sisa APK/config GMS tidak tertinggal di `out/`.
