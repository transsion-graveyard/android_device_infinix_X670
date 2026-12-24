# 017 — Investigasi ADB/`ro.debuggable` crDroid 15, Offline Edit `system.img`, & SELinux Permissive Kernel

## What
1. **Audit sumber crDroid 15 untuk `userdebug` ADB & `ro.debuggable`:**
   - Ditemukan bahwa `ro.build.type=user`, `ro.adb.secure=1`, dan `ro.debuggable=0` berasal dari **dua lapisan berbeda** di source crDroid 15 (bukan `PRODUCT_NOT_DEBUGGABLE_IN_USERDEBUG`, yang bernilai `False`):
     1. **Build-time:** `build/soong/scripts/gen_build_prop.py:28-32` meng-hardcode `get_build_variant()` mengembalikan `"user"` untuk semua build non-`eng` (termasuk `userdebug`), sehingga line `353` emit `ro.adb.secure=1` dan line `354 → 381` emit `ro.debuggable=0`. `vendor/lineage/config/common.mk:33-38` juga emit `ro.adb.secure=1` kedua saat `WITH_ADB_INSECURE` tidak di-set.
     2. **Runtime (`init`):** `system/core/init/property_service.cpp:1154-1190,1316-1320` memanggil `SetSafetyNetProps()` saat `SPOOF_SAFETYNET` aktif dan bukan recovery, yang menimpa `ro.debuggable=0`, `ro.force.debuggable=0`, `ro.adb.secure=1`, `ro.secure=1`, dan `ro.build.type=user` langsung di memori saat boot.
2. **Revert eksperimen `lineage_X670.mk` (`adbd47e`):** Menghapus blok `PRODUCT_SYSTEM_DEFAULT_PROPERTIES` (`ecfe358`, `8f1e8ef`) karena `post_process_props` menolak nilai konflik (`error: found duplicate sysprop assignments`). Source crDroid server (`gen_build_prop.py`, `property_service.cpp`, `build/make`, `vendor/lineage`) tidak diubah.
3. **Edit offline `system.img` (`system_debug_erofs.img`):** Mengubah `ro.adb.secure=1 → 0`, `ro.debuggable=0 → 1`, dan menambahkan `persist.sys.usb.config=adb` (mempertahankan `security.selinux="u:object_r:system_file:s0"`).
4. **Cleanup tracking `__pycache__` (`4821fb0`):** Menambahkan `.gitignore` (`__pycache__/`, `*.py[cod]`) dan menjalankan `git rm --cached __pycache__/extract-files.cpython-314.pyc` tanpa rewrite history (karena `d92cc16` menjadi ancestor semua branch).
5. **Aktifkan `CONFIG_SECURITY_SELINUX_DEVELOP=y` & `CONFIG_SECURITY_SELINUX_BOOTPARAM=y` di custom kernel (`4.19.325-cip121-st5+ #133`):** Rebuild `Image.gz`, upload ke server `device/infinix/X670-kernel/Image.gz`, repack `boot_custom_kernel_selinux.img` dengan `magiskboot`, dan flash ke `boot_a`.

## Why
- Build `userdebug` barebone tidak menyalakan ADB secara default dan tidak punya root debugging, sementara app `Settings` crash karena Wi-Fi belum aktif.
- `PRODUCT_DEFAULT_PROPERTY_OVERRIDES` tidak bisa dipakai karena masuk ke `vendor/build.prop` (`gen_build_prop.py:572`, `sysprop.mk:253`) yang diload setelah `system`/`system_ext` (`property_service.cpp:1270-1277`).
- Dengan root KernelSU, `setenforce 0` gagal (`Invalid argument`) karena kernel sebelumnya meng-nonaktifkan `CONFIG_SECURITY_SELINUX_DEVELOP` (always enforcing).

## Who
- User & agen (branch `crdroid15`, di-push ke `origin/minimum-lineage-22.2` dan `origin/rewrite-lineage-22.2`).

## When
- 2026-12-25.

## Where
- Device tree: `lineage_X670.mk`, `.gitignore`, `AGENTS.md`
- Kernel tree: `/home/rd/Projects/android/kernel/x670/android_kernel_infinix_mt6781_4.19/arch/arm64/configs/infinix_x670_defconfig` (baris 5246–5249)
- Local image: `/home/rd/Projects/android/custom-rom/x670/imgs/system_debug_erofs.img` (571 MB `erofs`), `boot_custom_kernel_selinux.img` (32 MB)
- Server prebuilt kernel: `/home/ikanbandengultra/crdroid/device/infinix/X670-kernel/Image.gz` (`15,185,358` bytes)

## How (Verifikasi)
- **Offline `system_debug_erofs.img` (`system_a`, flash `16.419s`):**
  - `sys.boot_completed=1`, `selinux=Enforcing`, **auto-ADB aktif di 30s** (`persist.sys.usb.config=adb`, `sys.usb.state=adb`).
  - `ro.adb.secure=1` dan `ro.debuggable=0` tetap tertimpa saat runtime oleh `SetSafetyNetProps()` di `init` (`adb root` tidak aktif; root diperoleh via built-in KernelSU `CONFIG_KSU=y`).
  - Crash buffer hanya mencatat 2 `FATAL EXCEPTION` NPE di `org.lineageos.audiofx` (`SessionManager.addSession`/`removeSession`), tidak menghalangi boot.
- **Custom kernel `4.19.325-cip121-st5+ #133` (`boot_a`, flash `1.112s`):**
  - `BOOT_OK=1` di `36s`.
  - Live `/proc/config.gz`: `CONFIG_SECURITY_SELINUX_BOOTPARAM=y` dan `CONFIG_SECURITY_SELINUX_DEVELOP=y`.
  - Verifikasi via `su`: `getenforce` → **`Permissive`** (`/sys/fs/selinux/enforce` = `0`).
