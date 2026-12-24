# 001 — Strategi Rewrite Bertahap & Source of Truth

**Status:** Accepted

## What (Apa)
Melakukan rewrite bertahap pada device tree `android_device_infinix_X670` menuju **LineageOS 22.2 (Android 15)** dengan satu sumber kebenaran firmware dump resmi X670, di mana setiap perubahan besar dipisah per commit dan didokumentasikan.

## Why (Mengapa)
Kondisi tree sebelumnya memiliki banyak utang teknis:
- `proprietary-firmware.txt` mengarah ke `X6812B-H6912KL-R-OP-241128V1218` dan `preloader_x6812_h6912.bin` (bukan X670).
- `proprietary-files.txt` memuat komentar/blob dari ROM perangkat lain (`missi_phoneext4_global ... V816.0.4.0.TGDMIXM`).
- Config dan props tercampur sisa-sisa beberapa ROM (AxionOS, Infinity, Lunaris, crDroid, LineageOS).
- Terdapat duplikasi di `BoardConfig.mk`, `device.mk`, `extract-files.py`, `system.prop`, dan `vendor.prop`.

## Who (Siapa)
Maintainer device tree Infinix X670.

## When (Kapan)
Dimulai pada 2026-12-24 sebelum perubahan besar lainnya dilakukan pada branch aktif.

## Where (Di mana)
Repository `android_device_infinix_X670`, dengan referensi firmware dump lokal di:
`/home/rd/Projects/android/kernel/x670/Infinix-Note-12-X670-13-11`

## How (Bagaimana)
1. Catat setiap keputusan arsitektur/konfigurasi di `docs/` dengan format 5W+1H.
2. Terapkan perubahan satu per satu (satu topik = satu commit) agar mudah diverifikasi dan di-revert bila build atau runtime bermasalah.
3. Mulai dari keputusan paling fundamental terlebih dahulu: arsitektur full 64-bit (`002`), baru lanjut ke pembersihan overlay (`003`), props, `BoardConfig.mk`/`device.mk`, `extract-files.py`, `proprietary-files.txt`/`proprietary-firmware.txt`, `rootdir/`, dan `sepolicy/`.
