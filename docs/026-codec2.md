# 026 — Hardware Media Codec2 (`c2.mtk.*` + `vpud`)

**Apa dan mengapa:** Mengaktifkan seluruh 13 codec video hardware MediaTek
(`c2.mtk.*`, 8 decoder + 5 encoder) pada **Infinix X670 (MT6781)** di crDroid 15 /
LineageOS 22.2 (Android 15). Sebelumnya hanya software codec `c2.android.*` yang
terdaftar, dan setelah codec hardware terdaftar `c2.mtk.avc.encoder` mengalami
deadlock `start()` timeout 3,3 detik (`err=-2147483648`).

**Siapa dan di mana:** `android_device_infinix_X670`, slot A, dump stock
`Infinix-Note-12-X670-13-11`. Referensi GitHub MCP:
`mt6781-devs/android_device_xiaomi_fleur`, `LineageOS/android_device_xiaomi_rosemary`,
dan `akifakif32/android_device_infinix_X6833B`.

**Kapan:** 25 Desember 2026.

## Akar Masalah (4 lapis berurutan)

1. **Konfigurasi XML Codec2 tidak dimuat:**
   - `/vendor/etc/mtk_platform_codecs_config.xml` dan `/vendor/etc/media_profiles_V1_0.xml` belum ada.
   - `/vendor/etc/media_codecs.xml` stock hanya menyertakan XML audio; `media_codecs_c2.xml` hanya dimuat jika `ro.media.xml_variant.codecs=_c2` diset di `configs/props/system.prop`.
   - File stock `vendor/etc/media_codecs_c2.xml` diawali UTF-8 BOM (`\xef\xbb\xbf<?xml`); salinan tanpa BOM diletakkan di `configs/media_codecs_c2.xml` dan di-copy via `device.mk` (tidak lagi memakai `binary_regex_replace` di `extract-files.py`).
2. **Daemon firmware VCU (`vpud`) hilang:**
   - Kernel menolak `/dev/video0` dengan `fops_vcodec_open:103: Invalid vcu firmware, should be 0.2.14!` (`EPERM`).
   - Ditambahkan `vendor/bin/vpud`, `vendor/etc/init/vpud.rc`, 12 blob 32-bit `vendor/lib/*.so` (ditambah `libion.vendor:32` dan `libmtkperf_client_vendor:32` dari source di `device.mk`; `libaedv.so` dan `libmtk_drvb.so` sudah ada di `proprietary-files.txt`), serta izin `/dev/vcu` (`0660 media:system`) di `rootdir/etc/init/hw/init.mt6781.rc`.
3. **ABI mismatch `libstagefright_foundation.so` (Android 13 → 15):**
   - `debuggerd -b` pada `android.hardware.media.c2-mtk-service` menunjukkan thread `mtk.avc.encoder` deadlock di `AHandler::deliverMessage()` → `NonPI::MutexLockWithTimeout()`.
   - Pada Android 15 (`frameworks/av/media/module/foundation/include/media/stagefright/foundation/AHandler.h`), `AHandler` menambah field `Mutex mLock`, `mDeliveringMessage`, `mCurrentMessageWhat`, dan `mCurrentMessageStartTimeUs`. Subclass dari blob Android 12/13 menimpa area memori `mLock`.
   - Fix sesuai referensi `fleur` dan `X6833B`:
     - `device.mk`: `$(call soong_config_set_bool,android_hardware_mediatek_codec2,link_v33_libstagefright_foundation,true)` (diaktifkan pada `hardware/mediatek/aidl/codec2/Android.bp`).
     - `extract-files.py`: `.replace_needed("libstagefright_foundation.so", "libstagefright_foundation-v33.so")` untuk `libcodec2_mtk_{c2store,vdec,venc}.so` dan `libcodec2_vpp_{qt,rs}_plugin.so`.
4. **Catatan OverlayFS saat uji live:**
   - Saat menimpa file di `/vendor/lib64/` yang sudah ada di `lowerdir` EROFS dengan ukuran baru lebih besar, `cp` langsung dapat membuat `st_size` dentry stale (`bionic/linker/linker_phdr.cpp:500` `CheckFileRange` gagal). Selalu gunakan `rm -f` sebelum `cp` di OverlayFS.

## Verifikasi Live

- **13/13 codec hardware terdaftar:**
  - Decoder (8): `avc`, `h263`, `heif`, `hevc`, `mpeg2`, `mpeg4`, `vp9`, `vpx`
  - Encoder (5): `avc`, `h263`, `heif`, `hevc`, `mpeg4`
- **Real HW encode (`screenrecord` dengan `LD_PRELOAD=/vendor/lib64/libstagefright_foundation-v33.so` untuk mensimulasikan `DT_NEEDED` di `android.hardware.media.c2-mtk-service`):**
  - `REC_EXIT=0`, `ScreenRecord: success`
  - `/data/local/tmp/hw_rec.mp4`: `490307` bytes (`479K`), `MOOV atom written`, `stop()` & `release()` bersih
  - `ffprobe`: `codec_name=h264`, `width=1080`, `height=2400`, `duration=0.740189`
  - Buffer crash kosong.

## Pembaruan 25 Desember 2026 (`30eb0ce` / `d5b5321`)

- **`media.c2.hal.selection=aidl`** ditambahkan ke `configs/props/vendor.prop`:
  - `android.hardware.media.c2.IComponentStore/default` (AIDL) terdaftar di `service list`.
  - `CCodec` membuat `aidl based PersistentSurface` saat `debug.stagefright.c2inputsurface=-1` (`configs/props/system.prop`).
- **Verifikasi build `system.img`, `vendor.img`, `system_ext.img` (`d5b5321`):**
  - `readelf -d out/target/product/X670/vendor/bin/hw/android.hardware.media.c2-mtk-service` mengonfirmasi `DT_NEEDED: libstagefright_foundation-v33.so` (menghilangkan deadlock `C2MtkComponent::start()` yang muncul di binary lama).
  - `vendor/build.prop`: `media.c2.hal.selection=aidl`.
  - `system/build.prop`: `debug.stagefright.c2inputsurface=-1`, `ro.media.xml_variant.codecs=_c2`.
- **Verifikasi live pasca-flash `d5b5321` (slot A):**
  - `android.hardware.media.c2.IComponentStore/default` (AIDL) terdaftar (`PID 833`), `vpud` auto-start (`PID 1022`), `readelf -d` di perangkat mengonfirmasi `libstagefright_foundation-v33.so`.
  - `screenrecord --time-limit 2`: `REC_EXIT=0` (`3.2M` `test_d5b.mp4`).
  - Stock `TranssionCamera` mode `VIDEO` (4 detik): `VID_20261225_174247.mp4` (`1.08 MB`), semua PID stabil, crash=0.
