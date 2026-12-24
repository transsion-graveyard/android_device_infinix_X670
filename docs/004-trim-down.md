# 004 — Trim Down Device Tree (Referensi `itel/P661N` `minimal`)

**Status:** Accepted

## What (Apa)
Memangkas file, flag, duplikasi, dan konfigurasi yang tidak dibutuhkan dengan referensi `ardiandideyashidiq/android_device_itel_P661N` branch `minimal`, serta membersihkan `vndk/` dan `proprietary-firmware.txt`.

## Why (Mengapa)
- Tree sebelumnya membawa banyak file & flag sisa ROM lain (AxionOS, Infinity, Lunaris) dan duplikasi.
- `hardware/lineage/compat/Android.bp` di source crDroid 15 sudah menyediakan:
  - `libbinder-v32` (line 309)
  - `libhidlbase-v32` (line 477)
  - `libutils-v32` (line 605)
  - `libstagefright_foundation-v33` (line 794)
  Sehingga prebuilt lokal `vndk/v32/arm64/libbinder-v32.so` redundan.
- Targeted check di `device/infinix/`, `vendor/infinix/`, dan `hardware/mediatek/` menunjukkan **tidak ada satupun referensi ke `libssl-v33`** (`vendor/infinix/X670/Android.bp` hanya memakai `libssl` dan `libssl-md`). Sehingga seluruh direktori `vndk/` dapat dihapus.
- Pada `vendorsetup.sh`, 2 dari 4 patch (`0002-fastbootd`, `0003-vndk-drop-libbinder-v32`) sudah **FAILED** dan `ax_deviceinfo` **SKIPPED**. Catatan: `0001-libfs_avb-Allow-LKs-patched-with-fenrir-to-boot-on-A.patch` sudah ter-apply di `system/core` server; jika nanti melakukan repo sync ulang pada `system/core` dan masih memakai LK fenrir, patch tersebut perlu diterapkan ulang secara manual.
- `proprietary-firmware.txt` sebelumnya mengarah ke `X6812B` (`preloader_x6812_h6912.bin`), bukan dump resmi X670 (`preloader_x670_h814.bin`).
- Catatan `BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES := true`: saat dihapus, build gagal di `check-non-elf-file-timestamps` karena `vendor/infinix/X670` meng-copy `vendor/lib/modules/*.ko` lewat `PRODUCT_COPY_FILES` (bukan `BOARD_VENDOR_KERNEL_MODULES`). Flag ini dikembalikan sementara sampai modul kernel dipindah ke `device/infinix/X670-kernel`.

## Who (Siapa)
Maintainer device tree Infinix X670.

## When (Kapan)
Tahap 3 rewrite (2026-12-24), paralel dengan test build overlay (`003`).

## Where (Di mana)
- Dihapus: `vendor_logtag.mk`, `Android.mk`, `upload-release.sh`, `configs/kernel/ax_kernel_manager_mt6781.xml`, `vndk/v32/arm64/libbinder-v32.so`, `patches/`, `vendorsetup.sh`.
- Dibersihkan: `BoardConfig.mk`, `device.mk`, `lineage_X670.mk`, `configs/props/system.prop`, `configs/props/vendor.prop`, `proprietary-firmware.txt`, `extract-files.py`.
- Ditunda sampai build `003` terverifikasi: penghapusan direktori `overlay/`.

## How (Bagaimana)
1. Audit targeted `hardware/lineage/compat/` dan `prebuilts/vndk/` di server crDroid (tanpa full-tree grep).
2. Hapus file/script/patch yang tidak dibutuhkan dan duplikat prebuilt `libbinder-v32.so`.
3. Rapikan makefile, props, `extract-files.py`, dan perbaiki `proprietary-firmware.txt` ke `preloader_x670_h814.bin`.
4. Simpan perubahan dalam commit terpisah per kategori agar mudah di-review dan di-revert bila diperlukan.
