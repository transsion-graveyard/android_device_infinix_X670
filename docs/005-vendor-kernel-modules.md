# 005 — Migrasi Modul Kernel ke `BOARD_VENDOR_KERNEL_MODULES`

**Status:** Accepted / Verified (`m vendorimage` & `m bacon` lulus tanpa `BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES`)

## What (Apa)
Memindahkan 16 modul kernel `*.ko` dan `modules.load` dari `vendor/infinix/X670` (`PRODUCT_COPY_FILES`) ke `device/infinix/X670-kernel/modules/` menggunakan `BOARD_VENDOR_KERNEL_MODULES`, serta menghapus `BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES := true` dari `BoardConfig.mk`.

## Why (Mengapa)
- Saat `BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES := true` dihapus pada tahap trim-down (`004`), satu-satunya error build adalah `vendor/lib/modules/*.ko: error: found ELF prebuilt in PRODUCT_COPY_FILES`.
- `BOARD_VENDOR_KERNEL_MODULES` adalah cara standar Android untuk memasang modul ke partisi `vendor/lib/modules/` dan otomatis menjalankan `depmod` saat build (sehingga `modules.alias`, `modules.dep`, `modules.softdep` tidak perlu di-copy manual).
- Tidak memengaruhi `boot.img` / recovery karena semua modul ini adalah modul runtime Android.

## Who (Siapa)
Maintainer device tree Infinix X670.

## When (Kapan)
Tahap 4 rewrite (2026-12-24).

## Where (Di mana)
- `BoardConfig.mk` (`BOARD_VENDOR_KERNEL_MODULES`, `BOARD_VENDOR_KERNEL_MODULES_LOAD`, hapus `BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES`)
- `proprietary-files.txt` (hapus 20 entri `vendor/lib/modules/*`, tetap pertahankan `vendor/bin/init.insmod.sh`)
- Di server: `device/infinix/X670-kernel/modules/` dan `vendor/infinix/X670/`

## How (Bagaimana)
1. Pindahkan `*.ko` + `modules.load` dari `vendor/infinix/X670/proprietary/vendor/lib/modules/` ke `device/infinix/X670-kernel/modules/`.
2. Regenerate `vendor/infinix/X670` dengan **`./extract-files.py /home/ikanbandengultra/Infinix-X670`** (jangan edit vendor tree secara manual).
3. Verifikasi dengan **`m vendorimage`** (tidak perlu `m bacon`).
