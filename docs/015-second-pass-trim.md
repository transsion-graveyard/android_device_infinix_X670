# 015 — Second-Pass Barebone Trim

## What
Pembersihan putaran kedua berdasarkan audit silang terhadap `vendor/infinix/X670/Android.bp`, `build/target/product/*`, `readelf -d`, dan `device/mediatek/sepolicy_vndr/`:
- **`device.mk`:** hapus duplikat `handheld_core_hardware.xml` (sudah di-copy `full_base_telephony.mk`), 3 lib audio tanpa consumer (`audioclient-types-aidl-cpp.vendor`, `libaudioroute.vendor`, `libaudiofoundation.vendor`), serta 2 dep redundan yang sudah ditarik otomatis (`libprocessgroup.vendor`, `libunwindstack.vendor`).
- **`BoardConfig.mk`:** hapus `ZYGOTE_FORCE_64` (redundan di Pure 64-bit), `BOARD_HAS_MTK_HARDWARE` (0 referensi), dan `DEVICE_FRAMEWORK_COMPATIBILITY_MATRIX_FILE` (hanya entry opsional yang tidak ada di `manifest.xml`).
- **`configs/props/vendor.prop`:** hapus 7 key tanpa consumer (`ro.vendor.mediatek.platform`, `ro.vendor.mtk_f2fs_enable`, `ro.vendor.mtk_ufs_support`, `ro.vendor.composer_version`, `ro.vendor.mtk_trustonic_tee_support`, `ro.vendor.mtk_tee_gp_support`, `ro.vendor.keymaster_version`).
- **`aidl/usb/`:** hapus `chown/chmod .../mt_usb/portmode` di `.rc` dan `#include <sys/epoll.h>` yang tidak terpakai di `Usb.cpp`.
- **`rootdir/etc/init/hw/init.mt6781.rc`:** hapus duplikat `mkdir /data/vendor/mcRegistry` dan `chown/chmod/restorecon_recursive /mnt/vendor/persist` (sudah ditangani `vendor/etc/init/tee.rc`).
- **`sepolicy/vendor/`:** hapus `property_contexts` (17 baris mati), `system_server.te` (2 baris OTG), `vendor_sysfs_display` & `sysfs_OTG_*` di `file.te`/`file_contexts`/`genfs_contexts`, `vendor_mtk_audio*` di `vendor_init.te`, dan `vendor_mtk_service_nvram_restore_prop` di `init.te`.

## Why
Menghapus konfigurasi, package, dan SELinux policy mati/duplikat yang tersisa setelah migrasi Pure 64-bit dan source-built AIDL USB (`docs/011`–`docs/014`).

## Who
Audit oleh subagent `Deep Barebone Trim Auditor`, penerapan oleh agen utama atas persetujuan pengguna.

## When
2026-12-24.

## Where
- Repo: `android_device_infinix_X670` (branch `crdroid15`).

## How
Setiap item diverifikasi terhadap source tree crDroid 15 & `readelf -d` di server build sebelum dihapus.
- **Catatan tambahan:**
  - `libprocessgroup_shim.so` di `extract-files.py` tetap **wajib** (dibuktikan via `nm -D`: `hwcomposer.mt6781.so` meng-import simbol C `SetTaskProfiles`, sedangkan `libprocessgroup.so` Android 15 hanya mengekspor simbol C++ mangled).
  - `hardware/mediatek/aidl/health/Health.cpp` tidak memiliki kode MTK khusus (salinan dari AOSP `health-service.example`), jadi `health-service.mediatek{,-recovery}` dapat diuji penggantian/penghapusannya pada eksperimen berikutnya.
