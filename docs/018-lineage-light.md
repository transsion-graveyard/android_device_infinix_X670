# 016 — Lineage Lights HAL (`android.hardware.light-service.lineage`)

## What
Menambahkan Lineage Lights HAL ke build X670 dengan memasukkan
`android.hardware.light-service.lineage` ke `PRODUCT_PACKAGES` di `device.mk`.

## Why
Tree rewrite belum memiliki implementasi `android.hardware.light`. Tanpa HAL ini,
framework tidak punya jalur resmi AIDL `android.hardware.light` v2 untuk mengatur
backlight panel. Lineage Lights HAL sudah membaca `/sys/class/leds/lcd-backlight`
(termasuk dalam `kLedBacklightDevices`) sehingga tidak perlu konfigurasi custom
maupun `lineagelight.scan_for_backlight_devices`.

## Who
Maintainer device tree X670 / agen yang mengerjakan rewrite `rewrite-lineage-22.2`.

## When
Branch `rewrite-lineage-22.2`, commit `0761bb8` (perubahan kode pertama pada
rewrite proper ROM).

## Where
- `device.mk`: blok `# Lights` → `PRODUCT_PACKAGES += android.hardware.light-service.lineage`.
- Tanpa perubahan `sepolicy/vendor/file_contexts`: `device/lineage/sepolicy/common/vendor/file_contexts`
  (sudah di-include oleh konfigurasi Lineage) sudah memberi label
  `u:object_r:hal_light_default_exec:s0` ke binary ini.
- Tanpa perubahan `configs/vintf/manifest.xml`: modul sudah membawa
  `vintf_fragments` sehingga build menyalin
  `vendor/etc/vintf/manifest/android.hardware.light-service.lineage.xml`
  (AIDL `android.hardware.light` v2, `ILights/default`).

## How
1. Referensi device tree lain via GitHub MCP (bukan history X670):
   `device/xiaomi/sm6125-common/common.mk` dan `device/motorola/sm8250-common/common.mk`
   hanya menambahkan nama modul ke `PRODUCT_PACKAGES`.
2. Tambahkan paket di `device.mk`.
3. Build validasi di server:
   `source build/envsetup.sh && lunch lineage_X670-bp1a-userdebug && m vendorimage`
   (24 detik, `BUILD_RC=0`).
4. Verifikasi artefak:
   - `vendor/bin/hw/android.hardware.light-service.lineage` (64K)
   - `vendor/etc/init/android.hardware.light-service.lineage.rc` (12K)
   - `vendor/etc/vintf/manifest/android.hardware.light-service.lineage.xml`
   - `vendor.img` erofs 47M

## Catatan / Pitfall
- Menambahkan entri `file_contexts` untuk binary ini di `sepolicy/vendor/file_contexts`
  akan gagal build: `Multiple same specifications for ...light-service.lineage`
  karena `device/lineage/sepolicy/common/vendor/file_contexts` sudah memilikinya.
- Service berjalan sebagai `vendor.light-default` dengan domain `hal_light_default`.
  `system/sepolicy` sudah mengizinkan `hal_light` menulis `sysfs_leds`, dan rc
  Lineage melakukan `chown system system` node `lcd-backlight` pada `early-boot`.
- Verifikasi runtime di perangkat (brightness slider, layar ON/OFF, SELinux
  Enforcing tanpa avc denial) belum dilakukan pada commit ini; yang sudah
  terverifikasi adalah build image berhasil.
