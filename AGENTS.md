# AGENTS.md — Infinix X670 Device Tree

Panduan singkat untuk agen AI dan kontributor yang bekerja pada `android_device_infinix_X670`.

## Mulai di sini — satu layanan per iterasi

**Perbarui bagian ini dalam commit fitur atau hasil uji** setiap kali bukti,
status, penyebab, prosedur atau rollback berubah. Ganti kesimpulan usang.
Catat detail panjang di `docs/` dan perbarui indeks; jangan menyalin log penuh.

1. **Identifikasi.** Baca `git status --short`, `docs/021-charter-validation.md` dan dokumen fitur. Pastikan produk X670, slot aktif dan build yang terpasang; jangan gunakan ulang transport ID lama. Bedakan checkout lokal, tree server yang dirty, staging `out/`, image, overlay dan file yang dilihat proses.
2. **Buktikan gejala.** Ambil `adb_rom_probe` untuk `boot`, `battery`, `sensors`. Telusuri dari node kernel dan izin → ELF/linker → init → VINTF dan registrasi HAL → service framework → UI → fungsi nyata. Berhenti pada lapisan pertama yang gagal. `pm list features` dan proses `running` saja tidak membuktikan fungsi.
3. **Uji satu hipotesis.** Tulis prediksi sebelum edit. Cocokkan device tree pembanding, source crDroid di server, dump stock dan hardware. Jika gagal, laporkan error pertama, bukan rangkaian error turunannya. Periksa AVC walau Permissive; jangan membuat aturan luas dari satu denial.
4. **Pilih eksperimen termurah.** Pisahkan build, transfer, deploy dan reboot. Jangan otomatis mengunduh image sesudah build. Contoh Lights: bandingkan hash binary, library transitif, rc dan fragmen VINTF di `out/target/product/X670/vendor/` dengan HP. Ambil hanya file berbeda, pakai dump lokal jika hash sama. Cek `restorecon`, mode, owner, hash dan visibilitas dari init. Bind untuk uji sementara; bind hilang saat reboot. Untuk rc/VINTF baru uji overlay persisten + reboot bila overlay terpasang sejak first stage. Flash hanya jika jalur file tidak memadai (misalnya APEX multilib, policy saat boot, atau overlay gagal). Hapus hanya override uji milik sendiri.
5. **Verifikasi.** Ulangi probe yang sama, cek `sys.boot_completed`, crash, PID stabil dan fungsi sebelumnya. Catat hasil negatif juga. Untuk log gunakan filter subsystem, jumlah pengulangan dan maksimal beberapa baris bukti; simpan log penuh di luar repo. Perubahan yang membutuhkan stimulus fisik tetap berstatus parsial hingga diuji.
6. **Sebelum reboot/flash.** Pastikan backup sesuai build dan slot, SHA-256 penuh cocok, akses pemulihan tersedia. Sesi ini mengizinkan flash partisi logis via fastbootd saja. Hindari wipe, sideload dan modifikasi partisi kalibrasi. Setelah reboot identifikasi ulang target; jangan mengasumsikan perangkat yang sempat hilang masih memakai serial/transport yang sama.

### Status terakhir dan titik pemulihan

- **Multilib dan baterai, build `64f9352`, slot A:** flash empat partisi logis berhasil; `boot_completed=1`, `zygote64`, linker ARM32 tersedia, buffer crash kosong. Salinan `../imgs/fg-64f9352/` memiliki `SHA256SUMS`. Backup sebelum multilib `../imgs/before-fg.q0IC1A/` **tidak** menyediakan linker ARM32. Untuk regresi sensor pilih vendor multilib yang cocok (`5bedbcbbeb2a…`); prefix hanya untuk identifikasi.
- **USB:** bila ADB hilang, cek `lsusb`, `adb devices -l`, `fastboot devices` dan log USB host. `0e8d:2008` + `iConfiguration=mtp` berarti tidak ada interface ADB. `unauthorized` berarti interface ada dan perlu persetujuan pengguna. `0e8d:201c` tanpa transport pernah pulih setelah server ADB akun `rd` memakai `ADB_LIBUSB=1` dan key yang sama. Jangan me-restart server saat transfer berlangsung. Jangan mencetak key atau mematikan autentikasi.
- **Sesudah flash multilib** USB sempat MTP saja; setelah kembali terhubung, `persist.sys.usb.config=adb` terverifikasi di runtime dan penyimpanan properti, `ro.adb.secure=1` dan `ro.debuggable=0`. Hash rc USB sama dengan backup. Default offline lama berbeda (`docs/020`). Periksa persistensi pada reboot berikutnya sebelum mengubah konfigurasi USB.
- **Sensor (docs/022):** baseline `devInitCheck=-19`, 8 node `m_*misc` ada `0600 root:root`, probe event `active=False`. Multi-HAL source + sub-HAL stock wajib mengekspor namespace `libaedv` di `PRODUCT_SOONG_NAMESPACES`, bukan hanya extract-utils. Properti `ro.vendor.mtk.sensor.support=yes` diperlukan sub-HAL; sudah ditambahkan ke `vendor.prop`. Runtime terverifikasi lewat overlay lalu reboot: 13 sensor terdaftar, `sensors.mt6781.so` termuat. Probe NDK: accel 703 valid, magnetometer 175 valid, light 1 valid. Gyro `MTK` memberi 702 event `ts=0 data=0` (invalid); kernel `[GYRO] Cannot find gyro device!`, `scp_sensorHub_req_send fail!` menjadi hipotesis. Proximity perlu stimulus fisik. Bila daftar ada tapi event kosong, cek `accactive`, `accbatch`, `accflush`, izin node, log SCP dan HAL. Gunakan `adb_sensor_events` dengan `ROM_MCP_NDK=/home/rd/Android/Sdk/ndk/28.2.13676358`. Sensor on-change memerlukan stimulus untuk membuktikan respons.
- **Soong `undefined module`:** ambil baris `depends on undefined module` dan `can be found in these namespaces` dari log, gunakan `patch_resolve_namespace`. Contoh `libaedv`: `hardware/mediatek/libaedv/Android.bp` mendefinisikan namespace sendiri. Impor eksplisit di `extract-files.py`, regen, periksa `vendor/infinix/X670/Android.bp`. Jangan menggandakan modul stock atau melewati cek ELF. Untuk `Unresolved symbol` periksa simbol termangle, ABI dan ekspor provider (`readelf -Ws`) sebelum `add_needed`.

> **ATURAN KERAS — JANGAN PERNAH RECALL DARI MEMORI.** Selalu verifikasi flag, property (`ro.debuggable`, `ro.adb.secure`, dll.), perilaku build variant (`eng`/`userdebug`/`user`), dan konfigurasi langsung dari source crDroid 15 / output `out/target/product/X670/` (mis. `system/build.prop`) sebelum menjawab atau mengubah file. Contoh nyata: crDroid 15 `userdebug` meng-set `ro.debuggable=0` & `ro.adb.secure=1` (berbeda dari asumsi AOSP standar).

## Device & Target Baseline
- **Device:** Infinix X670 (Infinix NOTE 12), SoC **MT6781** (Helio G96), **UFS**, Virtual A/B, shipping API level **31**.
- **Target ROM / Android:** crDroid 15 / LineageOS 22.2 (**Android 15**, `TARGET_RELEASE=bp1a`).
- **Build flavor:** **Vanilla** (default di crDroid 15; `WITH_GMS` hanya dicek untuk `true`, sehingga `WITH_GMS`/`WITH_GAPPS`/`PRODUCT_BUILD_PROP_OVERRIDES` sudah dihapus dari `lineage_X670.mk`).
- **Filesystem:** Semua partisi dinamis (`system`, `system_ext`, `product`, `vendor`) saat ini memakai **`erofs`** di `BoardConfig.mk` (hemat ruang & flash cepat). `rootdir/etc/fstab.mt6781` mendukung keduanya (`erofs` dan `ext4`).
- **Tujuan branch:** Pulihkan satu fitur per iterasi dari baseline barebone. Cek `sys.boot_completed=1`, buffer crash dan `getenforce` setiap kali. Enforcing adalah target akhir; build investigasi memakai Permissive. Angka berikut berasal dari baseline lama:
  - Ukuran `vendor.img` (`erofs`, `userdebug`, Pure 64-bit, AIDL USB) berhasil dipangkas dari **551 MB → 47 MB** (~91.5% lebih kecil; `product` 353 MB, `system_ext` 454 MB, `system` 548 MB, `boot` 32 MB, OTA zip **1.1 GB**).
  - Detail lengkap hasil uji empiris: `docs/009-minimal-boot-results.md`–`docs/015-second-pass-trim.md`.
- **Arsitektur saat ini (docs/019):** aplikasi dan Zygote 64-bit, native arm64 + arm. `lineage_X670.mk` mewarisi `core_64_bit_only.mk` yang langsung memilih `zygote64`. Pertahankan `ZYGOTE_FORCE_64 := true` di `BoardConfig.mk` bersama `TARGET_2ND_ARCH := arm` (`armv8-2a`, `cortex-a55`) dan kedua `TARGET_DYNAMIC_64_32_{MEDIASERVER,DRMSERVER}`.
  - Pisahkan ABI aplikasi dari target native. Cek `build/make/core/{board_config,soong_config}.mk`, `build/soong/android/arch.go` (`DeviceSecondaryArch`) dan `build/soong/scripts/gen_build_prop.py` (`ZygoteForce64`). `abilist32` kosong tidak membuktikan linker ARM32 hilang. Referensi GitHub: `mt6781-devs/android_device_xiaomi_fleur`, `LineageOS/android_device_xiaomi_rosemary`.
  - Jangan beralih ke `core_64_bit.mk` tanpa mengecek urutan evaluasi: file itu membaca `ZYGOTE_FORCE_64` saat produk diproses, sebelum BoardConfig (`build/make/core/envsetup.mk`).

## Baterai — diagnosis dan kriteria uji (docs/020)
- **Bukti sebelum → sesudah:** `/sys/class/power_supply/battery/capacity`, `dumpsys android.hardware.health.IHealth/default`, `dumpsys battery` dan `dumpsys activity service com.android.systemui/.SystemUIService BatteryController` semuanya berubah `-1 → 100` setelah multilib + `fuelgauged`. `drivers/power/supply/mediatek/battery/mtk_battery_core.c` menginisialisasi `gm.ui_soc = -1` lalu memakai `daemon_ui_soc`. Status Charging → Full terlihat, discharge dan drain belum diuji.
- **Kalibrasi belum tuntas:** `fuelgauged_nvram` masih `running` >285 detik, `vendor.service.nvram_init` kosong. String `nvram_daemon` stock menunjukkan `Ready`, ketergantungan `vendor.connsys.driver.ready` dan fungsi restore. Verifikasi alur sebelum integrasi terpisah. Jangan menyetel properti siap secara manual atau menjalankan restore untuk menghilangkan gejala.
- **Sembilan file stock:** dua binary dan dua `*_init.rc`, `vendor/lib/{libfgauge_gm30,libmtk_drvb}.so`, `vendor/lib64/{libnvram,libnvram_sec,libcustom_nvram}.so`. `fuelgauged` ARM32 kelas core memuat `libfgauge_gm30.so` secara dinamis. `fuelgauged_nvram` ARM64 kelas main adalah oneshot; periksa exit status di log init sebelum menyimpulkan `stopped` itu gagal. `libbh_gm30.so` muncul sebagai string tetapi tidak ada di dump; cek log sebelum mencari pengganti.
- **Setelah boot:** cek `getprop ro.zygote`, kedua linker `/system/bin/linker{,64}`, `getprop init.svc.fuelgauged`, log `fuelgauge|CANNOT LINK|dlopen|avc: denied`, mount `nvdata`/`nvcfg` dan `ls -lZ /dev/MT_pmic_adc_cali /mnt/vendor/nvcfg/fg`. PMIC ditargetkan `0660 root:system`. Domain kedua daemon sudah disediakan `device/mediatek/sepolicy_vndr/basic/non_plat/`. Jangan reset data kalibrasi atau simulasi level baterai untuk memvalidasi fix.
- **Lulus uji perangkat:** level 0–100 konsisten dari kernel hingga UI, berubah seiring waktu, status charger mengikuti sambung/lepas, tanpa restart daemon. Catat hasil build dan hasil perangkat secara terpisah.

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
- Setiap menambah/menghapus blob, cek `readelf -hld` rekursif per ABI (interpreter, `NEEDED`), juga `strings` untuk kandidat `dlopen`, path konfigurasi dan node. Bandingkan dengan dump stock serta init/ueventd. Sesudah regen periksa `compile_multilib`, `shared_libs`, `PRODUCT_PACKAGES`, salinan rc dan diff seluruh hasil terhadap backup. Verifikasi lagi di output build dan namespace linker perangkat.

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
- **Baseline grafis dan TEE:** Mali GPU, HWC/PQ/MMS dan Trustonic TEE masih memakai prebuilt. Penggantian `gralloc.default.so` berisiko karena ION/metadata MTK.
- **Shim:** `libprocessgroup_shim.so` untuk `hwcomposer.mt6781.so` dan `libbase_shim.so` untuk `libnvram.so` (`Trim` ABI lama, docs/020). Keduanya ditambahkan melalui `extract-files.py`.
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
- **GPU:** Pertahankan `chmod 0666 /dev/mali0` di `on post-fs`. Regen stock menghilangkan baris tambahan `/dev/mali0` dari ueventd lama. Cek `ls -lZ /dev/mali0` dan log `uku_open` saat validasi boot.
- **Struktur ramping saat ini:**
  - `configs/` hanya berisi: `props/vendor.prop`, `vintf/manifest.xml`, `vintf/framework_compatibility_matrix.xml` (`props/system.prop` sudah dihapus).
  - Dihapus permanen: `overlay/`, `vndk/`, `patches/`, `vendorsetup.sh`, `vendor_logtag.mk`, `Android.mk`, `upload-release.sh`, `configs/{audio,media,wifi,keylayout,kernel,hals.conf,powerhint.json,thermal_info_config.json,public.libraries.txt,props/system.prop}`, `rootdir/etc/ueventd.mt6781.rc`, `rootdir/etc/init/hw/init.{connectivity,modem,sensor_1_0,mt6781.power,project}.rc`, `libbase_shim`, `egl.cfg`, `libGLES_meow.so`/`libMEOW_*`, `vulkan.mali.so`, 13 file non-inti `mcRegistry/*`, dan sepolicy mati (`409a043`, `50ac0b9`).

## Kernel & Modules
- Prebuilt kernel & DTB berada di `device/infinix/X670-kernel/` (`Image.gz`, `dtb/`, `modules/`). Custom kernel `4.19.325-cip121-st5+` (`/home/rd/Projects/android/kernel/x670/out/arch/arm64/boot/Image.gz`) sudah terverifikasi boot bersih (`BOOT_OK=1`, `Enforcing`, 0 crash); gunakan `rsync -azP --inplace` (jangan `scp`) saat upload ke server.
- `TARGET_KERNEL_SOURCE := device/common/kernel-headers` (di-clone di server dari `ardiandideyashidiq/android_device_common_kernel-headers`).
- Modul runtime Android (`16 *.ko` + `modules.load`) dipasang via `BOARD_VENDOR_KERNEL_MODULES` dari `device/infinix/X670-kernel/modules/` (hanya masuk ke `vendor/lib/modules/`, bukan `boot.img`/recovery).
- `BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES` sudah dihapus — jangan ditambahkan kembali.

## Remote Build Server Workflow
- **MCP lokal:** `/home/rd/Projects/ai/aosp/android-rom-mcp/.venv/bin/android-rom-mcp`. Jika sesi lama belum menampilkan tool baru, sambungkan ulang atau gunakan klien stdio pada entry point itu. `ROM_MCP_RELOAD=1` memuat perubahan implementasi sinkron tertentu; perubahan skema perlu reconnect. Jalankan sebagai `rd`, `ROM_MCP_ADB=1` memakai key pengguna. Jangan cetak key atau serial.
- **Hemat konteks dan bandwidth:** gunakan `adb_rom_probe` (`boot`, `battery`, `sensors`) dan `adb_logcat(subsystem=...)` lalu `logcat_close`. `elf_dependency_tree` memisahkan `wrong_abi`, `missing` dan `dlopen_candidates`; `patch_resolve_elf` hanya membuat draf bila bukti cocok. Untuk build gunakan `rom_sync_input`, `rom_build`, `rom_fetch` dengan profil tepercaya sesuai `docs/setup.md` di repo MCP. Simpan log penuh di server, tampilkan error pertama dan bukti verifikasi singkat.
- **Deploy:** hanya untuk sesi yang diizinkan, set `ROM_MCP_DEPLOY=X670`. Gunakan `adb_vendor_push` untuk file baru di overlay atau bind file lama jika linker, VINTF, init dan policy sudah cocok. Perubahan runtime APEX perlu image. Verifikasi `device_backup_logical` dan SHA-256 sebelum `device_fastbootd`; cocokkan produk, slot, userspace, unlocked dan snapshot. Tanpa sideload, wipe, atau pindah slot. Jangan reboot setelah flash parsial.
- **SSH:** `ssh ikanbandengultra@kitkat.serverhive.in -p 5156`
- **ROM root:** `/home/ikanbandengultra/crdroid/`
- **Aturan build:**
  - Server dapat memiliki perubahan lokal. Bandingkan checksum input lokal/server, simpan backup di luar ROM root dan sinkronkan hanya file yang diperlukan. Perubahan ABI memerlukan `m installclean` lalu `m bacon`. Periksa log pertama yang gagal, waktu pembuatan zip dan isi `out/target/product/X670/` sebelum menyatakan build berhasil.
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
  - Gunakan `git am --3way` hanya pada tree bersih dengan basis sesuai. Untuk tree dirty gunakan `rsync -azR -e 'ssh -p 5156' BoardConfig.mk rootdir/etc/init/hw/init.mt6781.rc ikanbandengultra@kitkat.serverhive.in:crdroid/device/infinix/X670/`. Hindari `--delete`.

## Eksperimen Minimization (Hemat Bandwidth)
- Cek format image aktual dahulu. Pada X670 dengan shell root KernelSU dan OverlayFS `/vendor` sudah terpasang, `mount -o remount,rw /vendor` pernah berhasil: overlay menjadi `rw`, EROFS tetap `ro`. Cek `/proc/mounts` dan `/mnt/scratch/overlay/vendor/upper` karena override dapat menutupi hasil flash. Persistensi belum diuji. Remount atau flash hanya dengan izin.
- Gunakan image baseline lokal di `/home/rd/Projects/android/custom-rom/x670/imgs/` (`vendor.img`, `system_ext.img`, `product.img`).
- **Utamakan edit offline** dibanding rebuild berulang di server bila hanya mengubah file/config/blob yang sudah ada.
- **Image ext4 lama:** edit salinan dengan `sudo mount -o loop,rw`, pertahankan label `security.selinux`, lalu `umount`. Jangan gunakan prosedur ext4 untuk EROFS.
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
