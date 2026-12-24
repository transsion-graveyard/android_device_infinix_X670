# 002 — Migrasi ke Full 64-bit

**Status:** Rejected / Reverted — diganti keputusan hybrid (`core_64_bit_only.mk` untuk system/apps + `TARGET_2ND_ARCH := arm` untuk vendor)

## What (Apa)
Mengubah konfigurasi device tree menjadi **full 64-bit** (`arm64-v8a` only):
- Tetap mewarisi `core_64_bit_only.mk` di `lineage_X670.mk`.
- Menghapus konfigurasi 32-bit (`TARGET_2ND_ARCH*`, `TARGET_DYNAMIC_64_32_MEDIASERVER`, `TARGET_DYNAMIC_64_32_DRMSERVER`) dari `BoardConfig.mk`.
- Mengubah `android.hardware.graphics.mapper` di `configs/vintf/manifest.xml` dari `arch="32+64"` menjadi `arch="64"`.
- Menghapus entry shared library 32-bit (`vendor/lib/*.so`) dari `proprietary-files.txt` dan referensi `vendor/lib/libnvram.so` dari `extract-files.py`, sambil **tetap mempertahankan** `vendor/lib/modules/*` dan `vendor/lib/egl/egl.cfg` karena bukan library userspace 32-bit.

## Why (Mengapa)
- Sebelumnya tree tidak konsisten: `lineage_X670.mk` memakai `core_64_bit_only.mk`, tetapi `BoardConfig.mk` masih mendefinisikan `TARGET_2ND_ARCH := arm`, `manifest.xml` memakai `arch="32+64"`, dan `proprietary-files.txt` masih berisi ~93 library 32-bit.
- Hasil audit dump X670 menunjukkan mayoritas besar HAL sudah 64-bit:
  - `vendor/bin/hw/`: **42 binary 64-bit**, hanya **4 binary 32-bit**:
    - `android.hardware.audio.service.mediatek` (bisa dibangun 64-bit dari source LineageOS)
    - `android.hardware.cas@1.2-service-lazy` (sudah dibangun dari source dengan `:64`)
    - `android.hardware.media.c2@1.2-mediatek` (bisa pakai `android.hardware.media.c2-mtk-service` 64-bit dari source)
    - `android.hardware.media.omx@1.0-service` (legacy/deprecated di Android 15)
  - Library inti (`audio.primary.mt6781.so`, `android.hardware.audio@7.0-impl-mediatek.so`, `mapper@4.0`, `allocator@4.0`, `hwcomposer.mt6781.so`, `camera.provider@2.6-impl-mediatek.so`, `sensors.mt6781.so`, `android.hardware.sensors@2.X-subhal-mediatek.so`, `fpsensor_fingerprint.default.so`, `libcodec2_mtk_{c2store,vdec,venc}.so`, `libwvhidl.so`, `libwvdrmengine.so`, `libnvram.so`, `libsysenv.so`) semuanya tersedia di `vendor/lib64/`.
- Full 64-bit mengurangi penggunaan RAM/storage, mempercepat build, dan menyederhanakan pemeliharaan shim/VNDK.

## Who (Siapa)
Maintainer device tree Infinix X670.

## When (Kapan)
Tahap 1 rewrite (2026-12-24), sebelum pembersihan overlay dan refactor lanjutan.

## Where (Di mana)
- `BoardConfig.mk`
- `configs/vintf/manifest.xml`
- `extract-files.py`
- `proprietary-files.txt`
- `lineage_X670.mk` (verifikasi tetap `core_64_bit_only.mk`)

## How (Bagaimana)
1. Hapus `TARGET_2ND_ARCH*`, `TARGET_DYNAMIC_64_32_MEDIASERVER`, dan `TARGET_DYNAMIC_64_32_DRMSERVER` dari `BoardConfig.mk`.
2. Ubah `<transport arch="32+64">passthrough</transport>` pada `android.hardware.graphics.mapper` di `configs/vintf/manifest.xml` menjadi `<transport arch="64">passthrough</transport>`.
3. Bersihkan referensi `vendor/lib/*.so` dari `extract-files.py` dan `proprietary-files.txt` (kecuali `vendor/lib/modules/*` dan `vendor/lib/egl/egl.cfg`).
4. Catatan risiko & fallback:
   - APK 32-bit-only tidak dapat di-install di build full 64-bit.
   - Jika saat build/boot ditemukan blob 32-bit yang ternyata wajib (mis. audio effect `awinic.audio.effect.so`, codec software legacy, `libvolte_*`, atau `libfgauge_gm30.so`), fallback-nya adalah `git revert` commit ini atau beralih ke `core_64_bit.mk` sesuai stock `zygote64_32`.

## Hasil Eksperimen (2026-12-24)
Build `lunch lineage_X670-bp1a-eng && m installclean && m bacon` **gagal di `ckati`** (`build/make/core/main.mk:1117`) dengan 32 module 32-bit-only yang hilang saat `TARGET_2ND_ARCH := arm` dihapus.

Verifikasi ELF langsung pada firmware dump X670 membuktikan **12 daemon MTK berikut murni `ELF 32-bit ARM` (tanpa versi 64-bit)**:
- RIL / Modem: `gsm0710muxd`
- Battery / Fuelgauge: `fuelgauged`
- Thermal: `thermal_manager`, `thermalloadalgod`
- Video: `vpud`
- VoLTE / IMS / Wi-Fi Calling: `volte_imcb`, `volte_imsm_93`, `volte_md_status`, `volte_stack`, `volte_ua`, `bip`, `wfca`

6 library pendukung berikut juga tidak memiliki versi 64-bit di `vendor/lib64/` maupun `vendor/lib64/hw/`:
- `awinic.audio.effect.so`, `libfgauge_gm30.so`, `libthermalalgo.so`, `libvolte_core_shr.so`, `libvolte_xdmc_shr.so`, `vendor.mediatek.hardware.rcs@2.0.so`

**Keputusan akhir:** Commit `9313867` di-revert (`6fa5bf8`). Tree tetap memakai **`core_64_bit_only.mk`** (system/apps 64-bit-only) + **`TARGET_2ND_ARCH := arm`** (vendor 32+64 untuk daemon MTK legacy).
