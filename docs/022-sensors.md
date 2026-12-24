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
`timestamp=0 data=0,0,0 rate=5000` — semuanya ditolak, **belum berfungsi**.
Light tipe 5 menghasilkan 1 event valid. Proximity tipe 8 belum mengirim event;
sensor on-change membutuhkan stimulus fisik. Kernel mencatat `[GYRO] Cannot find
gyro device!` dan beberapa `scp_sensorHub_req_send fail!`; itu hipotesis berikutnya,
bukan alasan untuk menghapus sensor gyro. Jangan menganggap 13 sensor terdaftar
sebagai bukti semuanya berfungsi.

Uji daftar, sampel dan timestamp tiap sensor. Pastikan boot dan indikator
baterai tetap berfungsi. Backup vendor sebelum perubahan memiliki prefix
SHA-256 `5bedbcbbeb2a`; verifikasi seluruh digest sebelum rollback.
