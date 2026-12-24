# AGENTS.md — Infinix X670 Device Tree

Panduan singkat untuk agen AI dan kontributor yang bekerja pada `android_device_infinix_X670`.

## Device & Target Baseline
- **Device:** Infinix X670 (Infinix NOTE 12), SoC **MT6781** (Helio G96), **UFS**, Virtual A/B, shipping API level **31**.
- **Target ROM / Android:** crDroid 15 / LineageOS 22.2 (**Android 15**, `TARGET_RELEASE=bp1a`).
- **Build flavor:** **Vanilla** (`WITH_GMS := false`, `WITH_GAPPS := false` di `lineage_X670.mk`).
  - Saat `WITH_GMS` bukan `true`, partisi SSI (`product`, `system`, `system_ext`) otomatis memakai `ext4` dan menyertakan `BoardConfigReservedSize.mk`; `vendor` tetap `erofs`.
- **Arsitektur (WAJIB hybrid — jangan hapus `TARGET_2ND_ARCH`):**
  - System / zygote / apps: `core_64_bit_only.mk` (`lineage_X670.mk`).
  - Vendor: `TARGET_2ND_ARCH := arm` (`BoardConfig.mk`).
  - **Alasan:** 12 daemon vendor MTK pada dump X670 hanya tersedia dalam `ELF 32-bit ARM` (`gsm0710muxd`, `fuelgauged`, `thermal_manager`, `thermalloadalgod`, `vpud`, `volte_imcb`, `volte_imsm_93`, `volte_md_status`, `volte_stack`, `volte_ua`, `bip`, `wfca`). Detail lengkap: `docs/002-full-64-bit.md`.

## Source of Truth & Proprietary Blobs
- **Firmware dump lokal:** `/home/rd/Projects/android/kernel/x670/Infinix-Note-12-X670-13-11`
- **Firmware dump server:** `/home/ikanbandengultra/Infinix-X670`
  - System: `Infinix/TSSI/FULL-64:13/TP1A.220624.014/240224V142:user/release-keys` (Android 13 / SDK 33)
  - Vendor: `Infinix/X670-GL/Infinix-X670:12/SP1A.210812.016/240224V150:user/release-keys` (Android 12 / SDK 31)
  - Preloader: `preloader_x670_h814.bin` (jangan pernah kembali ke `x6812`)
- **ATURAN KERAS:** **JANGAN pernah mengedit `vendor/infinix/X670` secara manual.** Selalu ubah `proprietary-files.txt` / `proprietary-firmware.txt` / `extract-files.py`, lalu regenerate dengan:
  ```bash
  ./extract-files.py /home/ikanbandengultra/Infinix-X670
  ```

## Kernel & Modules
- Prebuilt kernel & DTB berada di `device/infinix/X670-kernel/` (`Image.gz`, `dtb/`, `modules/`).
- `TARGET_KERNEL_SOURCE := device/common/kernel-headers` (di-clone di server dari `ardiandideyashidiq/android_device_common_kernel-headers`).
- Modul runtime Android (`16 *.ko` + `modules.load`) dipasang via `BOARD_VENDOR_KERNEL_MODULES` dari `device/infinix/X670-kernel/modules/` (hanya masuk ke `vendor/lib/modules/`, bukan `boot.img`/recovery).
- `BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES` sudah dihapus — jangan ditambahkan kembali.

## Remote Build Server Workflow
- **SSH:** `ssh ikanbandengultra@kitkat.serverhive.in -p 5156`
- **ROM root:** `/home/ikanbandengultra/crdroid/`
- **Aturan build:**
  - Gunakan **`m installclean`** (JANGAN full clean build kecuali diminta eksplisit).
  - Selalu gunakan **`set -eo pipefail`** agar kegagalan `ninja` tidak tertutup oleh `tee`.
  - **JANGAN pipe `lunch`** (e.g. hindari `lunch ... | tee`), karena subshell akan menghilangkan `TARGET_RELEASE=bp1a`.
  - Untuk iterasi cepat, build hanya partisi yang berubah:
    - `configs/audio/`, `media/`, `wifi/`, `vendor.prop`, `manifest.xml`, `init/*.rc`, `ueventd`, `sepolicy/vendor/`, `BOARD_VENDOR_KERNEL_MODULES` → `m vendorimage`
    - `system.prop`, `sepolicy/public/` → `m systemimage`
    - `sepolicy/private/`, `framework_compatibility_matrix.xml` → `m systemextimage`
    - `fstab.mt6781`, `init.recovery.usb.rc`, kernel/DTB → `m bootimage` (`BOARD_USES_RECOVERY_AS_BOOT := true`)
    - Lintas partisi / ubah GMS↔Vanilla / rilis OTA zip → `m bacon`
  - Sync commit lokal ke server dengan `git format-patch --stdout <base>..HEAD | ssh ... 'git -C /home/ikanbandengultra/crdroid/device/infinix/X670 am --3way'`.

## Eksperimen Minimization (Hemat Bandwidth)
- Untuk menguji service mana yang bisa di-drop tanpa berulang kali mendownload image besar:
  - Gunakan image baseline lokal di `/home/rd/Projects/android/custom-rom/x670/imgs/` (`vendor.img`, `system_ext.img`, `product.img`).
  - **`vendor.img` (`erofs`):** **JANGAN** extract/repack sebagai user non-root dengan `--all-root` (akan merusak `gid=2000` di `/vendor/bin/hw` dan menghilangkan xattr `security.selinux` pada direktori). Gunakan **`sudo mount -o loop,ro vendor.img /mnt/v && sudo cp -a /mnt/v <work>`**, hapus `.rc`/binary/XML manifest terkait, lalu repack quiet dengan **`sudo mkfs.erofs -zlz4 <img_baru> <work> >/dev/null 2>&1`** (verifikasi dengan `dump.erofs --path=/bin/hw`). Flash via `fastbootd` (`fastboot flash vendor <img_baru>`). Jika bootloop, pakai `/home/rd/.local/bin/force-fastboot` untuk kembali ke bootloader.
  - **`system_ext.img` / `product.img` (`ext4`):** konversi `simg2img` bila sparse, `mount -o loop,rw`, edit/hapus, lalu `umount` dan flash.
  - Setelah kombinasi minimal terbukti boot bersih (`sys.boot_completed=1`, SELinux `Enforcing`, 0 crash), baru terapkan ke `device.mk` / `manifest.xml` / `proprietary-files.txt` lalu build final sekali.
  - Jika perlu download ulang image dari server, gunakan `rsync -azP --inplace` (simpan image sebelumnya untuk delta transfer).

## Pencarian di Source AOSP/crDroid
- **Hindari broad search** di root AOSP (jutaan file). Selalu lakukan **targeted search** ke direktori spesifik (mis. `hardware/lineage/compat/`, `hardware/mediatek/`, `vendor/infinix/X670/`, `prebuilts/vndk/v32/`).

## Konvensi Perubahan & Dokumentasi
- **Satu perubahan logis = satu commit.**
- Dokumentasikan setiap keputusan arsitektur/konfigurasi besar di `docs/` menggunakan format **5W+1H** (What, Why, Who, When, Where, How) dan perbarui tabel di `docs/README.md`.
- Catatan khusus: patch `0001-libfs_avb` (fenrir) sudah ter-apply di `system/core` server, walaupun folder `patches/` dan `vendorsetup.sh` sudah dihapus dari DT. Jika `system/core` di-sync ulang dan perangkat masih memakai LK fenrir, terapkan ulang patch tersebut secara manual.
- `overlay/` dan `vndk/` sudah dihapus (compat lib seperti `libbinder-v32`, `libhidlbase-v32`, `libutils-v32`, `libstagefright_foundation-v33` disediakan oleh `hardware/lineage/compat/Android.bp`; `libssl-v33` tidak direferensikan di mana pun).
- Saat menjalankan `python3 -m py_compile extract-files.py`, pastikan `__pycache__/extract-files.cpython-314.pyc` yang ter-track tidak ikut berubah/kotor.
