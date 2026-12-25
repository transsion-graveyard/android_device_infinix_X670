# 022 — Sensor MT6781

- **Apa:** Daftarkan `ISensors/default` HIDL 2.0 dan muat sub-HAL MediaTek.
- **Siapa:** `android.hardware.sensors@2.0-service.multihal` dari source
  crDroid dengan `android.hardware.sensors@2.X-subhal-mediatek.so` stock.
- **Kapan:** Setelah validasi level baterai. Sebelum perubahan, kernel mencatat
  `sensor_send_dram_info_to_hub success` tetapi SensorService mengembalikan
  `devInitCheck : -19` dan delapan `/dev/m_*misc` masih `0600 root:root`.
- **Di mana:** `device.mk`, `proprietary-files.txt` dan `init.mt6781.rc`.
- **Mengapa:** `hals.conf`, modul dan akses ke node hilang dari baseline.
  `pm list features` sudah mengiklankan akselerometer dan kompas.
- **Bagaimana:** `hardware/interfaces/sensors/2.0/multihal/Android.bp`
  menyertakan rc dan fragmen VINTF. `HalProxy.cpp` membaca
  `/vendor/etc/sensors/hals.conf` dan mencari sub-HAL di `/vendor/lib64/hw`.
  Gunakan `libaedv` dari `hardware/mediatek`, antarmuka NVRAM 1.0/1.1 stock
  dan `libsensor_custom.so` yang direferensikan dinamis. Impor rc sensor
  stock untuk izin node dan sysfs. Tidak perlu menduplikasi manifest.

`libaedv` memiliki namespace sendiri. Setelah mengimpornya di extract-utils,
`shared_libs` berisi `libaedv` tetapi perintah Make `check_elf_file` masih
kehilangan provider. Ekspor `hardware/mediatek/libaedv` juga lewat
`PRODUCT_SOONG_NAMESPACES` di `device.mk`.

Setelah flash, `ISensors/default` terdaftar dan `devInitCheck=-19 → 0`, tetapi
enumerasi kosong dan sub-HAL sub-mediatek saja yang termuat. `ro.vendor.mtk.sensor.support`
tidak ada di `vendor.prop`; sub-HAL memeriksanya. Properti stock
`ro.vendor.mtk.sensor.support=yes` (domain label sudah disediakan policy)
ditambahkan ke `configs/props/vendor.prop` dan diuji lewat append `/vendor/build.prop`
pada overlay milik root. Setelah reboot, `sensors.mt6781.so` termuat dan
`dumpsys sensorservice` melaporkan **13 sensor**, antara lain accelerometer
`mxc4005xc`, kompas `mmc5603_x670`, light/proximity `stk33562`, dan gyro `MTK`.

Probe `adb_sensor_events` (3,5 detik): tipe 1 menghasilkan 703 event valid,
tipe 2 menghasilkan 175 event valid. Gyro tipe 4 menghasilkan 702 event
`timestamp=0 data=0,0,0 rate=5000` — semuanya ditolak.

**Update 2026-12-25 (`libmmc5603_x670.so`):**
Saat diperiksa live, `MAGNETOMETER` dan `ORIENTATION` sempat kembali mengeluarkan
`0.00, 0.00, 0.00` dan `GYROSCOPE` mengeluarkan `ts=0, 0.00`. Penyebabnya:
`sensors.mt6781.so` membaca `/sys/class/sensor/m_mag_misc/maglibinfo`
(`mmc5603_x670`) lalu me-`dlopen()` **`libmmc5603_x670.so`**, tetapi library itu
hilang dari `proprietary-files.txt` dan `/vendor/lib64/` (ada di stock dump,
`DT_SONAME` asli `libmmc5603.so`).

Setelah `vendor/lib64/libmmc5603_x670.so;FIX_SONAME` ditambahkan ke
`proprietary-files.txt` (`# Sensors`), di-push live, dan
`vendor.sensors-hal-2-0-multihal` di-restart:
- `VendorInterface: get lib_interface success.` (`MEMSIC_CALI_20211207`, memakai
  SI Matrix default karena `/vendor/etc/magpara` tidak ada di stock dump).
- `MAGNETOMETER`: valid (`27.77, 20.16, 22.95` → `34.12, 13.09, 18.51`).
- `ORIENTATION`: valid (`275.23, -12.18, 77.79` → `281.00, -28.23, 61.75`).
- `GYROSCOPE` (`VGyroscope` virtual MEMSIC): valid (`0.01, 0.15, 0.61` →
  `0.09, -0.14, -0.59`).
- Sensor fusion virtual AOSP (`Game Rotation Vector`, `Rotation Vector`,
  `Linear Acceleration`, `Gravity`), `PROXIMITY` (`0.00` ↔ `10.00`), `LIGHT`
  (`0.00` → `2721.00` → `0.00`), `ACCELEROMETER`, dan `WAKE_GESTURE` (`1.00`)
  semua terverifikasi live di `dumpsys sensorservice`.
- `STEP_COUNTER` / `STEP_DETECTOR`: belum ada event (`step_cactive=0`; butuh
  izin `ACTIVITY_RECOGNITION` dan gerakan jalan fisik).

Uji daftar, sampel dan timestamp tiap sensor. Pastikan boot dan indikator
baterai tetap berfungsi. Backup vendor sebelum perubahan memiliki prefix
SHA-256 `5bedbcbbeb2a`; verifikasi seluruh digest sebelum rollback.
