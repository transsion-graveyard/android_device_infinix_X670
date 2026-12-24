# 007 — Split Kernel Headers ke `device/common/kernel-headers`

**Status:** Accepted

## What (Apa)
Mengubah `TARGET_KERNEL_SOURCE` di `BoardConfig.mk` dari `device/infinix/X670-kernel/kernel-headers` menjadi `device/common/kernel-headers`, menggunakan repo `https://github.com/ardiandideyashidiq/android_device_common_kernel-headers`.

## Why (Mengapa)
- Header kernel yang ada di `X670-kernel/kernel-headers/` hanyalah stub untuk workaround Soong generator LineageOS.
- Memisahkannya ke `device/common/kernel-headers` (seperti referensi `ardiandideyashidiq/device_infinix_X6812B`) membuat `device/infinix/X670-kernel/` jauh lebih ramping dan fokus hanya berisi `Image.gz`, `dtb/`, dan `modules/`.

## Who (Siapa)
Maintainer device tree Infinix X670.

## When (Kapan)
Tahap 6 rewrite (2026-12-24).

## Where (Di mana)
- `BoardConfig.mk` (`TARGET_KERNEL_SOURCE := device/common/kernel-headers`)
- Server: `/home/ikanbandengultra/crdroid/device/common/kernel-headers`

## How (Bagaimana)
1. Clone `https://github.com/ardiandideyashidiq/android_device_common_kernel-headers` ke `device/common/kernel-headers` di server.
2. Ubah `TARGET_KERNEL_SOURCE` di `BoardConfig.mk`.
3. Verifikasi saat build berikutnya (`m bacon`).
