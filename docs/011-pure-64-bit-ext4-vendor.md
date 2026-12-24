# 011 — Pure 64-bit (`arm64-v8a` only) & `ext4` `vendor.img`

**Status:** Accepted / Verified on Hardware (`ASALE37681000041`)

## What (Apa)
Menyelesaikan transisi penuh ke arsitektur **100% Pure 64-bit** (`arm64-v8a` only) dan mengubah partisi `vendor` ke **`ext4`**:
- Menghapus `TARGET_2ND_ARCH*` dan `TARGET_DYNAMIC_64_32_{MEDIASERVER,DRMSERVER}` dari `BoardConfig.mk`.
- Mengubah `android.hardware.graphics.mapper` di `configs/vintf/manifest.xml` dari `arch="32+64"` menjadi `arch="64"`.
- Mengubah `BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE` menjadi `ext4` di `BoardConfig.mk` (selaras dengan `system`, `system_ext`, `product`; `fstab.mt6781` mendukung `erofs` dan `ext4`).
- Mempertahankan dua komponen wajib yang sempat terhapus saat sweep:
  - `BOOT_SECURITY_PATCH` & `VENDOR_SECURITY_PATCH` di `BoardConfig.mk`
  - `android.hardware.audio.effect@7.0-impl` (`device.mk`) + `<hal>android.hardware.audio.effect` (`configs/vintf/manifest.xml`)

## Why (Mengapa)
- Pada eksperimen awal (`002-full-64-bit.md`), full 64-bit gagal karena 12 daemon vendor MTK 32-bit-only.
- Setelah pass barebone (`009` & `010`), seluruh 12 daemon 32-bit tersebut dan 9 duplikat `vendor/lib/*.so` sudah dihapus — sehingga **0 binary 32-bit** tersisa.
- Format `ext4` untuk `vendor.img` (95 MB hasil build server) memungkinkan edit offline instan (`sudo mount -o loop,rw`) dan `adb remount` tanpa repack `erofs`.

## Who (Siapa)
Maintainer device tree Infinix X670.

## When (Kapan)
2026-12-24 (setelah `010-barebone-tree.md`).

## Where (Di mana)
- `BoardConfig.mk` (136 baris)
- `device.mk` (94 baris)
- `configs/vintf/manifest.xml`
- `proprietary-files.txt` (98 baris)
- `extract-files.py` (2 blob fixup: `usb@1.2` + `hwcomposer.mt6781.so`)

## How (Bagaimana) & Masalah yang Diselesaikan
1. **Reboot ke recovery (`Invalid session handle`):** `ro.vendor.build.security_patch=` kosong karena `BOOT_SECURITY_PATCH`/`VENDOR_SECURITY_PATCH` terhapus → Trustonic Keymaster 4.1 & `keystore2` gagal → `/data` FBE gagal di-decrypt. **Fix:** kembalikan kedua flag ke `$(PLATFORM_SECURITY_PATCH)` (`84b0c8b`).
2. **`audio.service` abort (`Could not register Audio Effect API`):** `android.hardware.audio.effect@7.0-impl` & entri VINTF-nya terhapus. **Fix:** kembalikan keduanya (`7827f47`). Saat menyalin `.so` ini secara offline, wajib sertakan juga `vendor/lib64/android.hardware.audio.effect@7.0-util.so`.
3. **Verifikasi Build & Hardware:**
   - Server `m vendorimage` (`task-1009`): **sukses** (`02:40`, `95M` `ext4`).
   - Device cold-boot (`task-1035`, `vendor_pure64_ext4_ae.img`, `100M` `ext4`, `92M` used): **`sys.boot_completed = 1`**, `init.svc.bootanim = stopped`, SELinux **`Enforcing`**, **`/dev/mali0` `0666 system graphics`**, **0 crash**, **0 `*:E`**.
