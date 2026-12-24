# AGENTS.md — Infinix X670 Device Tree

Panduan singkat untuk agen AI dan kontributor yang bekerja pada `android_device_infinix_X670`.

> **ATURAN KERAS — JANGAN PERNAH RECALL DARI MEMORI.** Selalu verifikasi flag, property (`ro.debuggable`, `ro.adb.secure`, dll.), perilaku build variant (`eng`/`userdebug`/`user`), dan konfigurasi langsung dari source crDroid 15 / output `out/target/product/X670/` (mis. `system/build.prop`) sebelum menjawab atau mengubah file. Contoh nyata: crDroid 15 `userdebug` meng-set `ro.debuggable=0` & `ro.adb.secure=1` (berbeda dari asumsi AOSP standar).

## Device & Target Baseline
- **Device:** Infinix X670 (Infinix NOTE 12), SoC **MT6781** (Helio G96), **UFS**, Virtual A/B, shipping API level **31**.
- **Target ROM / Android:** crDroid 15 / LineageOS 22.2 (**Android 15**, `TARGET_RELEASE=bp1a`).
- **Build flavor:** **Vanilla** (default di crDroid 15; `WITH_GMS` hanya dicek untuk `true`, sehingga `WITH_GMS`/`WITH_GAPPS`/`PRODUCT_BUILD_PROP_OVERRIDES` sudah dihapus dari `lineage_X670.mk`).
- **Filesystem:** Semua partisi dinamis (`system`, `system_ext`, `product`, `vendor`) saat ini memakai **`erofs`** di `BoardConfig.mk` (hemat ruang & flash cepat). `rootdir/etc/fstab.mt6781` mendukung keduanya (`erofs` dan `ext4`).
- **Tujuan branch saat ini:** **Ultra-minimal barebone booting tree** (`sys.boot_completed=1`, SELinux `Enforcing`, 0 crash) — bukan menjaga semua fitur hardware tetap aktif.
  - Ukuran `vendor.img` (`erofs`, `userdebug`, Pure 64-bit, AIDL USB) berhasil dipangkas dari **551 MB → 47 MB** (~91.5% lebih kecil; `product` 353 MB, `system_ext` 454 MB, `system` 548 MB, `boot` 32 MB, OTA zip **1.1 GB**).
  - Detail lengkap hasil uji empiris: `docs/009-minimal-boot-results.md`–`docs/015-second-pass-trim.md`.
- **Arsitektur (100% Pure 64-bit — `arm64-v8a` only):**
  - System / zygote / apps: `core_64_bit_only.mk` (`lineage_X670.mk`).
  - Vendor: `TARGET_2ND_ARCH := arm` dan `TARGET_DYNAMIC_64_32_*` **sudah dihapus** (`BoardConfig.mk`) karena seluruh 12 daemon MTK 32-bit dan 9 duplikat `vendor/lib/*.so` sudah di-drop. Detail riwayat: `docs/002-full-64-bit.md` & `docs/010-barebone-tree.md`.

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
  8. `android.hardware.usb-service.mediatek-legacy` (source-built AIDL `IUsb` v3 di `aidl/usb/`, menggantikan prebuilt `usb@1.2-service-mediatekv2` + `libbase_shim`; memakai `extcon0/state` + `mt_usb/usb_role/mt_usb-role-switch/role`, bukan `/sys/class/typec/` yang tidak ada di MT6781).
- **USB Gadget (`init.mt6781.usb.rc`):** Dipangkas 922 → 102 baris. **Jangan** memakai syarat `vendor.usb.ffs.{mtp,ptp}.ready=1` di trigger `mtp`/`ptp` (property legacy MTK itu tidak diset di Android 15 sehingga `idProduct` nyangkut di mode sebelumnya). 4/4 mode terverifikasi end-to-end (`ptp 0e8d:200c`, `rndis 0e8d:2005`, `mtp 0e8d:201d`, `adb 0e8d:201c`). Untuk `dumpsys usb` / `UsbService`, `android.hardware.usb.{host,accessory}.xml` harus ada di `device.mk`.
- **Backlight / Panel AMOLED & Lights HAL:** `android.hardware.light-service.lineage` sudah masuk `PRODUCT_PACKAGES` (`device.mk`, docs/018). Tidak perlu entri `file_contexts`/`manifest.xml` tambahan: label `hal_light_default_exec` sudah ada di `device/lineage/sepolicy/common/vendor/file_contexts`, dan VINTF fragment AIDL `android.hardware.light` v2 (`ILights/default`) otomatis terpasang dari modul. Service rc Lineage melakukan `chown system system` `/sys/class/leds/lcd-backlight/{brightness,max_brightness}` saat `early-boot`; `lcd-backlight` sudah dikenali `kLedBacklightDevices` sehingga tidak butuh soong config `lineagelight`. Hardware note: menulis `/sys/class/leds/lcd-backlight/brightness` saat layar `OFF` tidak memicu `tianma_setbacklight_cmdq`; toggle `0 → 255` saat layar `ON` (`state ON`). `ro.hardware.egl=mali` (tanpa `libGLES_meow.so`/`libMEOW_*`/`egl.cfg`) terbukti merender lockscreen dengan `GLES: ARM, Mali-G57 MC2, OpenGL ES 3.2`.
- **Lantai minimum `proprietary-files.txt` (69 baris):** Hanya `gralloc.default.so` yang punya padanan AOSP (risiko tinggi karena ION/metadata MTK). Mali GPU, HWC/PQ/MMS (tidak ada source di `hardware/mediatek/`/`vendor/mediatek/`), dan Trustonic TEE wajib prebuilt.
- **Shim:** Hanya tersisa 1 shim (`libprocessgroup_shim.so` untuk `hwcomposer.mt6781.so`). `libbase_shim` sudah dihapus bersamaan dengan `usb@1.2`.
- **Stock `vendor/etc/ueventd.rc`:** `rootdir/etc/ueventd.mt6781.rc` sudah dihapus; `vendor/etc/ueventd.rc` stock di-copy langsung lewat `proprietary-files.txt` tanpa `blob_fixup` (node hardware tak terpakai bersifat harmless). Stock Infinix X670 sendiri mengatur `/dev/mali0` via `chmod 666 /dev/mali0` di `init.mt6781.rc`, bukan di `ueventd.rc`.
- **MDP Overlay Permissions (`init.mt6781.rc`):** **WAJIB** mempertahankan `chmod 0640` + `chown system system` untuk `/dev/mtk_mdp` dan `/dev/mdp_sync` di `on post-fs`. Tanpa ini keduanya tetap `0600 root:root` → `hwcomposer` gagal `E MDP : DpSync: createFence error -1, 9, Bad file descriptor` → layer yang di-scale (seperti `Wallpaper BBQ wrapper`) tampil **blank** pada `Comp Type = DEVICE` walau ikon/status bar normal dan mode `CLIENT` normal. *(Sebelum menyalahkan kernel saat layer blank di HWC, cek `logcat -d | grep -E 'MDP|DpSync|hwcomposer'` dan uji `service call SurfaceFlinger 1008 i32 1`.)*
- **VINTF & `m bacon`:**
  - `configs/vintf/framework_compatibility_matrix.xml` **WAJIB** (mendeklarasikan `android.hardware.health` v3 & `android.hardware.usb` v3, `optional="true"`) selama `manifest.xml` memakai `target-level="6"` bersama HAL AIDL v3.
  - `AB_OTA_UPDATER := true` + `AB_OTA_PARTITIONS := boot product system system_ext vendor vbmeta vbmeta_system` (taruh **sebelum** `inherit-product vendor/infinix/X670/X670-vendor.mk`) **WAJIB** untuk `m bacon` (`delta_generator`).
  - `PRODUCT_OTA_ENFORCE_VINTF_KERNEL_REQUIREMENTS := false` diperlukan untuk custom kernel `4.19.325-cip121-st5+` (racing/Droidspaces: `DEBUG_LIST`/`PROFILING` off, `SYSVIPC`/`IP6_NF_NAT` on), walau `CONFIG_SONY_FF=y` & `CONFIG_TRACE_GPU_MEM=y` sudah aktif.
  - Setelah mengganti `device/infinix/X670-kernel/Image.gz`, hapus cache lama `out/target/product/X670/obj/PACKAGING/check_vintf_all_intermediates/kernel_configs.txt` dan `out/target/product/X670/kernel` agar `check_vintf_all` membaca config kernel baru.
- **Perilaku barebone yang diketahui:** App `Settings` langsung exit saat membuka dashboard (`ServiceNotFoundException: No service published for: wifi` di `DeviceNamePreferenceController`) karena Wi-Fi sengaja belum aktif.
- **`userdebug` ADB & `ro.debuggable` (crDroid 15):**
  - `build/soong/scripts/gen_build_prop.py:28-32` meng-hardcode `get_build_variant()` mengembalikan `"user"` untuk semua build non-`eng` (termasuk `userdebug`!). Akibatnya `ro.build.type=user`, `ro.adb.secure=1` (line 353), dan `ro.debuggable=0` (line 354 → 381) — bukan karena `PRODUCT_NOT_DEBUGGABLE_IN_USERDEBUG` (`False`).
  - `vendor/lineage/config/common.mk:33-38` mengevaluasi `WITH_ADB_INSECURE` langsung saat `inherit-product` (unset → `ro.adb.secure=1` kedua), tetapi meski diset `true`, `post_process_props` menolak konflik `ro.adb.secure=1` vs `0` (`error: found duplicate sysprop assignments`).
  - `PRODUCT_SYSTEM_DEFAULT_PROPERTIES` tidak dapat menimpa `ro.debuggable`/`ro.adb.secure` (`post_process_props` gagal), dan `PRODUCT_DEFAULT_PROPERTY_OVERRIDES` masuk ke `vendor/build.prop` (`gen_build_prop.py:572`, `sysprop.mk:253`) yang diload setelah `system`/`system_ext`.
  - `build/make/tools/post_process_props.py:35-42` otomatis menambahkan `adb` ke `persist.sys.usb.config` saat `ro.adb.secure=0`.
  - Di **runtime**, `system/core/init/property_service.cpp:1154-1190,1316-1320` (`SetSafetyNetProps()` saat `SPOOF_SAFETYNET` aktif dan bukan recovery) menimpa `ro.debuggable=0`, `ro.force.debuggable=0`, `ro.adb.secure=1`, `ro.secure=1`, dan `ro.build.type=user` — jadi edit offline `system/build.prop` hanya mengaktifkan auto-ADB (`persist.sys.usb.config=adb`), bukan `adb root`.
  - Opsi bersih di crDroid 15: patch `gen_build_prop.py` (+ `WITH_ADB_INSECURE=true`) dan matikan `SPOOF_SAFETYNET` bila butuh `adb root`, build `eng`, atau edit offline `system/build.prop` di `system.img` (+ root via KernelSU `CONFIG_KSU=y`).
- **Audio:** Blob audio MTK & seluruh `configs/audio/` **tidak dibutuhkan** untuk boot; AOSP `audio.primary.default` + `audio_policy_configuration_7_0.xml` + `primary_audio_policy_configuration_7_0.xml` + `audio_policy_volumes.xml` + `default_volume_tables.xml` sudah cukup. **`android.hardware.audio.effect@7.0-impl` (di `device.mk`) + `<hal>android.hardware.audio.effect` (di `manifest.xml`) WAJIB dipertahankan**, kalau tidak `audio.service` abort (`Could not register Audio Effect API`). Jika menyalin `.so` ini secara offline, sertakan juga `vendor/lib64/android.hardware.audio.effect@7.0-util.so`.
- **Trustonic Keymaster 4.1:** `BOOT_SECURITY_PATCH` & `VENDOR_SECURITY_PATCH` (`$(PLATFORM_SECURITY_PATCH)`) **WAJIB dipertahankan** di `BoardConfig.mk`. Jika dihapus, `ro.vendor.build.security_patch` menjadi kosong → Keymaster 4.1 gagal (`Invalid session handle`) → `keystore2` crash → decrypt FBE `/data` gagal → reboot ke recovery.
- **Display / PQ / MMS:** `hwcomposer.mt6781.so` memiliki `NEEDED` langsung ke `libpqparamparser.so` & `vendor.mediatek.hardware.pq@2.0..2.14.so` (serta closure transitif `libaal_mtk.so`, `pq@2.15.so`, `mms@1.0..1.5.so`). Interface `.hal` tidak tersedia di `hardware/mediatek/`/`vendor/mediatek/` crDroid 15 sehingga harus tetap prebuilt. **Daemon `vendor.mediatek.hardware.pq@2.2-service` tidak wajib** untuk boot (hanya menimbulkan spam log ringan `hwcomposer: [IPqDevice] Can't get PQ service`).
- **Recovery USB:** `rootdir/etc/init.recovery.usb.rc` (`setprop sys.usb.configfs 1`) **WAJIB dipertahankan** karena `bootable/recovery/etc/init.rc:13` menset default `sys.usb.configfs 0`.
- **Storage:** `emulated_storage.mk` **WAJIB dipertahankan** (mengatur `projid`, `casefold`, `sdcardfs=0` untuk F2FS `/data/media`).
- **Hapus service dari VINTF:** Jangan pernah menghapus entri `<hal>` dari `manifest.xml` tanpa menghapus binary + `.rc`-nya dari `vendor.img` — jika masih ada (contoh: `mtk_secure_element_hal_service`), proses akan gagal register 4× sebelum `boot_completed` dan menggagalkan boot.
- **SELinux contexts:** Setiap kali menghapus file `.te` di `sepolicy/vendor/`, bersihkan juga entri yang menggantung di `sepolicy/vendor/file_contexts` & `hwservice_contexts` (contoh sebelumnya: `trancamserver_exec`). **Sebelum menambah `file_contexts` untuk HAL Lineage**, cek dulu `device/lineage/sepolicy/common/vendor/file_contexts` — binary seperti `light-service.lineage`, camera provider, fingerprint, health, IR, LiveDisplay sudah dilabel di sana; entri duplikat (walau beda spasi) menggagalkan build dengan `Multiple same specifications for ...`.
- **GPU node `/dev/mali0`:** `ueventd.mt6781.rc` harus memiliki `/dev/mali0 0666 system graphics` (bukan hanya `/dev/mali`), dan `init.mt6781.rc` memiliki `chmod 0666 /dev/mali0` di `on post-fs`. Tanpa ini `surfaceflinger` crash (`uku_open: failed to open device file /dev/mali0`).
- **Struktur ramping saat ini:**
  - `configs/` hanya berisi: `props/vendor.prop`, `vintf/manifest.xml`, `vintf/framework_compatibility_matrix.xml` (`props/system.prop` sudah dihapus).
  - `vendor.img` resmi terbaru (`erofs`, `userdebug`, Pure 64-bit, AIDL USB): **47 MB** (sebelumnya `ext4` **88–89 MB**).
  - Dihapus permanen: `overlay/`, `vndk/`, `patches/`, `vendorsetup.sh`, `vendor_logtag.mk`, `Android.mk`, `upload-release.sh`, `configs/{audio,media,wifi,keylayout,kernel,hals.conf,powerhint.json,thermal_info_config.json,public.libraries.txt,props/system.prop}`, `rootdir/etc/ueventd.mt6781.rc`, `rootdir/etc/init/hw/init.{connectivity,modem,sensor_1_0,mt6781.power,project}.rc`, `libbase_shim`, `egl.cfg`, `libGLES_meow.so`/`libMEOW_*`, `vulkan.mali.so`, 13 file non-inti `mcRegistry/*`, dan sepolicy mati (`409a043`, `50ac0b9`).

## Kernel & Modules
- Prebuilt kernel & DTB berada di `device/infinix/X670-kernel/` (`Image.gz`, `dtb/`, `modules/`). Custom kernel `4.19.325-cip121-st5+` (`/home/rd/Projects/android/kernel/x670/out/arch/arm64/boot/Image.gz`) sudah terverifikasi boot bersih (`BOOT_OK=1`, `Enforcing`, 0 crash); gunakan `rsync -azP --inplace` (jangan `scp`) saat upload ke server.
- `TARGET_KERNEL_SOURCE := device/common/kernel-headers` (di-clone di server dari `ardiandideyashidiq/android_device_common_kernel-headers`).
- Modul runtime Android (`16 *.ko` + `modules.load`) dipasang via `BOARD_VENDOR_KERNEL_MODULES` dari `device/infinix/X670-kernel/modules/` (hanya masuk ke `vendor/lib/modules/`, bukan `boot.img`/recovery).
- `BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES` sudah dihapus — jangan ditambahkan kembali.

## Remote Build Server Workflow
- **SSH:** `ssh ikanbandengultra@kitkat.serverhive.in -p 5156`
- **ROM root:** `/home/ikanbandengultra/crdroid/`
- **Aturan build:**
  - Lunch combo yang valid di tree ini: `source build/envsetup.sh && lunch lineage_X670-bp1a-userdebug` (format 3 bagian `<product>-<release>-<variant>`; `lineage_X670-userdebug` ditolak). Jangan pipe `lunch` agar `TARGET_RELEASE=bp1a` tidak hilang.
  - Gunakan **`m installclean`** (JANGAN full clean build kecuali diminta eksplisit).
  - Selalu gunakan **`set -eo pipefail`** agar kegagalan `ninja` tidak tertutup oleh `tee`.
  - Jika build sebelumnya terputus/cancel dan muncul timeout `out/.lock`, cek proses `soong_ui`/`ninja` milik `ikanbandengultra` yang masih nyangkut sebelum rebuild.
  - Build hanya partisi yang berubah untuk iterasi cepat:
    - `vendor.prop`, `manifest.xml`, `init/*.rc`, `ueventd`, `sepolicy/vendor/`, `BOARD_VENDOR_KERNEL_MODULES` → `m vendorimage`
    - `system.prop`, `sepolicy/public/` → `m systemimage`
    - `sepolicy/private/` → `m systemextimage`
    - `fstab.mt6781`, `init.recovery.usb.rc`, kernel/DTB → `m bootimage` (`BOARD_USES_RECOVERY_AS_BOOT := true`)
    - Lintas partisi / rilis OTA zip → `m bacon`
  - Sync commit lokal ke server dengan `git format-patch --stdout <base>..HEAD | ssh ... 'git -C /home/ikanbandengultra/crdroid/device/infinix/X670 am --3way'`. Jika `git am` gagal pada penghapusan file, fallback dengan `rsync -az --delete --exclude='.git' --exclude='__pycache__'`. Untuk iterasi cepat saat server masih di branch `crdroid15` dirty, sync file spesifik dengan `rsync -azR device.mk sepolicy/vendor/file_contexts ...:/home/ikanbandengultra/crdroid/device/infinix/X670/` (selalu pakai `-R` bila >1 file; tanpa `-R` rsync menaruh file di root tujuan).

## Eksperimen Minimization (Hemat Bandwidth)
- Gunakan image baseline lokal di `/home/rd/Projects/android/custom-rom/x670/imgs/` (`vendor.img`, `system_ext.img`, `product.img`).
- **Utamakan edit offline** dibanding rebuild berulang di server bila hanya mengubah file/config/blob yang sudah ada.
- **`vendor.img` (`ext4`, hasil build terbaru **89 MB**, Pure 64-bit + AIDL USB boot verified):** `sudo mount -o loop,rw` (jika 100% penuh, perbesar dulu dengan `truncate -s 96M <img> && e2fsck -f -y <img> && resize2fs <img>`), edit/copy file, pastikan label `security.selinux` benar (`sudo chcon --reference=<file_sejenis> <file_baru>` atau `setfattr -n security.selinux`), `umount`, lalu flash via `fastbootd`.
- **Monitoring boot (fail-fast & anti-bloat):** Saat menunggu boot via ADB, langsung cek `logcat -d -b crash` dan hentikan loop segera jika ada crash (jangan menunggu timeout 2 menit). Selalu filter `logcat` (contoh: `grep -E "Cmdline:|Abort message:"` dan `grep -vE "IPqDevice|IVirtualHal"`).
- **`vendor.img` (`erofs`, image lama):** **JANGAN** extract/repack sebagai user non-root dengan `--all-root` (merusak `gid=2000` di `/vendor/bin/hw` dan menghilangkan xattr `security.selinux` pada direktori). Gunakan **`sudo mount -o loop,ro vendor.img /mnt/v && sudo cp -a /mnt/v <work>`**, hapus `.rc`/binary/XML manifest terkait, lalu repack quiet dengan **`sudo mkfs.erofs -zlz4 <img_baru> <work> >/dev/null 2>&1`** (verifikasi dengan `dump.erofs --path=/bin/hw`).
- Flash via `fastbootd` (`fastboot flash vendor <img_baru>`). Jika HP bootloop, pakai `/home/rd/.local/bin/force-fastboot` untuk kembali ke bootloader.
- **`system_ext.img` / `product.img` (`ext4`):** konversi `simg2img` bila sparse, `mount -o loop,rw`, edit/hapus, lalu `umount` dan flash.
- Jika perlu download ulang image dari server, gunakan `rsync -azP --inplace` (simpan image sebelumnya untuk delta transfer).

## Pencarian & Verifikasi di Source AOSP/crDroid
- **WAJIB cari referensi device tree lain via GitHub MCP dulu** sebelum membaca source AOSP/crDroid atau menulis implementasi/konfigurasi baru: `search_code` lalu `get_file_contents` (contoh: pola `android.hardware.light-service.lineage` dan `androidboot.selinux=permissive` di `BoardConfig.mk` device lain).
- **JANGAN mengintip history X670** (`git log -p`/`git show` commit lama) sebagai referensi implementasi awal rewrite — patokan adalah device tree lain + source AOSP/crDroid saat ini.
- Setelah dapat pola dari device tree lain, verifikasi di source tree server (`hardware/lineage`, `device/lineage/sepolicy`, `system/sepolicy`, `build/make`) sebelum menyalin; jangan salin mentah tanpa cek.
- **Hindari broad search** di root AOSP (jutaan file). Selalu lakukan **targeted search** ke direktori spesifik (`hardware/lineage/compat/`, `hardware/mediatek/`, `vendor/infinix/X670/`, `vendor/lineage/config/`, `build/make/core/`, `bootable/recovery/etc/init.rc`).
- **DILARANG mengandalkan memori/asumsi AOSP standar** — selalu verifikasi flag, property, dan default value langsung di source atau hasil build (`out/target/product/X670/system/build.prop`, `vendor/lineage/config/common.mk`, `build/soong/scripts/gen_build_prop.py`).
- **SELinux permissive (saat ini):** `BoardConfig.mk` menambahkan `androidboot.selinux=permissive` di `BOARD_KERNEL_CMDLINE` (sudah boot verified: `getenforce` = `Permissive`). Untuk `setenforce` runtime, kernel tetap butuh `CONFIG_SECURITY_SELINUX_DEVELOP=y` & `CONFIG_SECURITY_SELINUX_BOOTPARAM=y`.

## Konvensi Perubahan & Dokumentasi
- **Satu perubahan logis = satu commit.**
- Dokumentasikan setiap keputusan arsitektur/konfigurasi besar di `docs/` dengan format **5W+1H** dan perbarui tabel di `docs/README.md`.
- Catatan khusus: `0001-libfs_avb` (fenrir) masih ter-apply di `system/core` server walau `patches/` & `vendorsetup.sh` sudah dihapus dari DT. Jika `system/core` di-sync ulang dan masih memakai LK fenrir, terapkan ulang patch tersebut secara manual.
- Saat menjalankan `python3 -m py_compile extract-files.py`, pastikan `__pycache__/extract-files.cpython-314.pyc` yang ter-track tidak ikut berubah/kotor.
