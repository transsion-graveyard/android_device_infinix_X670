# AGENTS.md — Infinix X670 Device Tree

Panduan singkat untuk agen AI dan kontributor yang bekerja pada `android_device_infinix_X670`.

## Device & Target Baseline
- **Device:** Infinix X670 (Infinix NOTE 12), SoC **MT6781** (Helio G96), **UFS**, Virtual A/B, shipping API level **31**.
- **Target ROM / Android:** crDroid 15 / LineageOS 22.2 (**Android 15**, `TARGET_RELEASE=bp1a`).
- **Build flavor:** **Vanilla** (default di crDroid 15; `WITH_GMS` hanya dicek untuk `true`, sehingga `WITH_GMS`/`WITH_GAPPS`/`PRODUCT_BUILD_PROP_OVERRIDES` sudah dihapus dari `lineage_X670.mk`).
- **Filesystem:** Semua partisi dinamis (`system`, `system_ext`, `product`, `vendor`) saat ini memakai **`ext4`** di `BoardConfig.mk` (memudahkan `adb root && adb remount` / edit offline). `rootdir/etc/fstab.mt6781` mendukung keduanya (`erofs` dan `ext4`).
- **Tujuan branch saat ini:** **Ultra-minimal barebone booting tree** (`sys.boot_completed=1`, SELinux `Enforcing`, 0 crash) — bukan menjaga semua fitur hardware tetap aktif.
  - Ukuran `vendor.img` (`erofs`) berhasil dipangkas dari **551 MB → 61 MB** (~88.5% lebih kecil; flash via `fastbootd` ~2 detik).
  - Detail lengkap hasil uji empiris: `docs/009-minimal-boot-results.md` & `docs/010-barebone-tree.md`.
- **Arsitektur (saat ini hybrid — `core_64_bit_only.mk` + `TARGET_2ND_ARCH := arm`):**
  - System / zygote / apps: `core_64_bit_only.mk` (`lineage_X670.mk`).
  - Vendor: `TARGET_2ND_ARCH := arm` + `TARGET_DYNAMIC_64_32_{MEDIASERVER,DRMSERVER} := true` (`BoardConfig.mk`).
  - **Alasan awal:** 12 daemon vendor MTK pada dump X670 hanya tersedia dalam `ELF 32-bit ARM` (`gsm0710muxd`, `fuelgauged`, `thermal_manager`, `thermalloadalgod`, `vpud`, `volte_imcb`, `volte_imsm_93`, `volte_md_status`, `volte_stack`, `volte_ua`, `bip`, `wfca`). Detail: `docs/002-full-64-bit.md`.
  - **Status terkini:** Semua 12 daemon 32-bit tersebut sudah di-drop di pass barebone, tetapi `TARGET_2ND_ARCH := arm` belum diuji ulang untuk dihapus (masih ada beberapa entri `vendor/lib/*.so` di `proprietary-files.txt`).

## Source of Truth & Proprietary Blobs
- **Firmware dump lokal:** `/home/rd/Projects/android/kernel/x670/Infinix-Note-12-X670-13-11`
- **Firmware dump server:** `/home/ikanbandengultra/Infinix-X670`
  - System: `Infinix/TSSI/FULL-64:13/TP1A.220624.014/240224V142:user/release-keys` (Android 13 / SDK 33)
  - Vendor: `Infinix/X670-GL/Infinix-X670:12/SP1A.210812.016/240224V150:user/release-keys` (Android 12 / SDK 31)
  - Preloader: `preloader_x670_h814.bin` (jangan pernah kembali ke `x6812`)
  - **Bootloader `lk.img`:** Stock `lk.img` (`sha256: afc5da73...`) sudah di-flash ke `lk_a` & `lk_b` perangkat dan di-update di server (backup lama: `/home/ikanbandengultra/Infinix-X670/lk.img.bak`). `fastbootd` sekarang asli **`unlocked: yes`** (tidak perlu lagi `bypass_lock_state` / spoof locked).
- **ATURAN KERAS:** **JANGAN pernah mengedit `vendor/infinix/X670` secara manual.** Selalu ubah `proprietary-files.txt` / `proprietary-firmware.txt` / `extract-files.py`, lalu regenerate dengan:
  ```bash
  ./extract-files.py /home/ikanbandengultra/Infinix-X670
  ```
- Sebelum regen setelah menghapus blob di `proprietary-files.txt`, lakukan **recursive `readelf -d` closure check** terhadap dump lokal agar Soong tidak gagal karena transitive deps.

## Temuan Teknis Penting (Hasil Uji Hardware & Audit Source)
- **Batas minimal 8 service `/vendor/bin/hw/` terbukti boot bersih:**
  1. `android.hardware.audio.service` — **WAJIB** (tanpa ini `audioserver` mati dan stuck di `bootanim`: `AS.AudioService: Audioserver died.`).
  2. `android.hardware.gatekeeper@1.0-service`
  3. `android.hardware.graphics.allocator@4.0-service-mediatek`
  4. `android.hardware.graphics.composer@2.3-service`
  5. `android.hardware.health-service.mediatek`
  6. `android.hardware.keymaster@4.1-service.trustonic`
  7. `android.hardware.memtrack-service.mediatek`
  8. `android.hardware.usb@1.2-service-mediatekv2`
- **Audio:** Blob audio MTK & seluruh `configs/audio/` **tidak dibutuhkan** untuk boot; AOSP `audio.primary.default` + `audio_policy_configuration_7_0.xml` + `primary_audio_policy_configuration_7_0.xml` + `audio_policy_volumes.xml` + `default_volume_tables.xml` sudah cukup.
- **Display / PQ / MMS:** `hwcomposer.mt6781.so` memiliki `NEEDED` langsung ke `libpqparamparser.so` & `vendor.mediatek.hardware.pq@2.0..2.14.so` (serta closure transitif `libaal_mtk.so`, `pq@2.15.so`, `mms@1.0..1.5.so`). Interface `.hal` tidak tersedia di `hardware/mediatek/`/`vendor/mediatek/` crDroid 15 sehingga harus tetap prebuilt. **Daemon `vendor.mediatek.hardware.pq@2.2-service` tidak wajib** untuk boot (hanya menimbulkan spam log ringan `hwcomposer: [IPqDevice] Can't get PQ service`).
- **Recovery USB:** `rootdir/etc/init.recovery.usb.rc` (`setprop sys.usb.configfs 1`) **WAJIB dipertahankan** karena `bootable/recovery/etc/init.rc:13` menset default `sys.usb.configfs 0`.
- **Storage:** `emulated_storage.mk` **WAJIB dipertahankan** (mengatur `projid`, `casefold`, `sdcardfs=0` untuk F2FS `/data/media`).
- **Hapus service dari VINTF:** Jangan pernah menghapus entri `<hal>` dari `manifest.xml` tanpa menghapus binary + `.rc`-nya dari `vendor.img` — jika masih ada (contoh: `mtk_secure_element_hal_service`), proses akan gagal register 4× sebelum `boot_completed` dan menggagalkan boot.
- **SELinux contexts:** Setiap kali menghapus file `.te` di `sepolicy/vendor/`, bersihkan juga entri yang menggantung di `sepolicy/vendor/file_contexts` & `hwservice_contexts` (contoh sebelumnya: `trancamserver_exec`).
- **Struktur ramping saat ini:**
  - `lineage_X670.mk` (16 baris), `device.mk` (95 baris), `BoardConfig.mk` (149 baris), `rootdir/etc/init/hw/init.mt6781.rc` (63 baris), `extract-files.py` (5 blob fixup).
  - `configs/` hanya berisi: `props/system.prop`, `props/vendor.prop`, `vintf/manifest.xml`.
  - Dihapus permanen: `overlay/`, `vndk/`, `patches/`, `vendorsetup.sh`, `vendor_logtag.mk`, `Android.mk`, `upload-release.sh`, `configs/{audio,media,wifi,keylayout,kernel,hals.conf,powerhint.json,thermal_info_config.json,public.libraries.txt,vintf/framework_compatibility_matrix.xml}`, `rootdir/etc/init/hw/init.{connectivity,modem,sensor_1_0,mt6781.power,project}.rc`, dan 22 file `.te`.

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
  - **JANGAN pipe `lunch`** (hindari `lunch ... | tee`), karena subshell menghilangkan `TARGET_RELEASE=bp1a`.
  - Jika build sebelumnya terputus/cancel dan muncul timeout `out/.lock`, cek proses `soong_ui`/`ninja` milik `ikanbandengultra` yang masih nyangkut sebelum rebuild.
  - Build hanya partisi yang berubah untuk iterasi cepat:
    - `vendor.prop`, `manifest.xml`, `init/*.rc`, `ueventd`, `sepolicy/vendor/`, `BOARD_VENDOR_KERNEL_MODULES` → `m vendorimage`
    - `system.prop`, `sepolicy/public/` → `m systemimage`
    - `sepolicy/private/` → `m systemextimage`
    - `fstab.mt6781`, `init.recovery.usb.rc`, kernel/DTB → `m bootimage` (`BOARD_USES_RECOVERY_AS_BOOT := true`)
    - Lintas partisi / rilis OTA zip → `m bacon`
  - Sync commit lokal ke server dengan `git format-patch --stdout <base>..HEAD | ssh ... 'git -C /home/ikanbandengultra/crdroid/device/infinix/X670 am --3way'`. Jika `git am` gagal pada penghapusan file, fallback dengan `rsync -az --delete --exclude='.git' --exclude='__pycache__'`.

## Eksperimen Minimization (Hemat Bandwidth)
- Gunakan image baseline lokal di `/home/rd/Projects/android/custom-rom/x670/imgs/` (`vendor.img`, `system_ext.img`, `product.img`).
- **`vendor.img` (`erofs`):** **JANGAN** extract/repack sebagai user non-root dengan `--all-root` (merusak `gid=2000` di `/vendor/bin/hw` dan menghilangkan xattr `security.selinux` pada direktori). Gunakan **`sudo mount -o loop,ro vendor.img /mnt/v && sudo cp -a /mnt/v <work>`**, hapus `.rc`/binary/XML manifest terkait, lalu repack quiet dengan **`sudo mkfs.erofs -zlz4 <img_baru> <work> >/dev/null 2>&1`** (verifikasi dengan `dump.erofs --path=/bin/hw`).
- Flash via `fastbootd` (`fastboot flash vendor <img_baru>`). Jika HP bootloop, pakai `/home/rd/.local/bin/force-fastboot` untuk kembali ke bootloader.
- **`system_ext.img` / `product.img` (`ext4`):** konversi `simg2img` bila sparse, `mount -o loop,rw`, edit/hapus, lalu `umount` dan flash.
- Jika perlu download ulang image dari server, gunakan `rsync -azP --inplace` (simpan image sebelumnya untuk delta transfer).

## Pencarian & Verifikasi di Source AOSP/crDroid
- **Hindari broad search** di root AOSP (jutaan file). Selalu lakukan **targeted search** ke direktori spesifik (`hardware/lineage/compat/`, `hardware/mediatek/`, `vendor/infinix/X670/`, `vendor/lineage/config/`, `build/make/core/`, `bootable/recovery/etc/init.rc`).
- **Selalu verifikasi flag langsung di source**, jangan menebak dari ingatan.

## Konvensi Perubahan & Dokumentasi
- **Satu perubahan logis = satu commit.**
- Dokumentasikan setiap keputusan arsitektur/konfigurasi besar di `docs/` dengan format **5W+1H** dan perbarui tabel di `docs/README.md`.
- Catatan khusus: `0001-libfs_avb` (fenrir) masih ter-apply di `system/core` server walau `patches/` & `vendorsetup.sh` sudah dihapus dari DT. Jika `system/core` di-sync ulang dan masih memakai LK fenrir, terapkan ulang patch tersebut secara manual.
- Saat menjalankan `python3 -m py_compile extract-files.py`, pastikan `__pycache__/extract-files.cpython-314.pyc` yang ter-track tidak ikut berubah/kotor.
