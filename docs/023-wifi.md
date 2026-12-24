# 023 — Wi-Fi MT6631 / MT6781

- **Apa:** Bootstrap Wi-Fi stock di atas framework crDroid 15.
- **Siapa:** `wmt_loader`/`wmt_launcher`, driver WLAN dan `wlan_assistant`
  stock; `android.hardware.wifi-service` (AIDL 3), `wpa_supplicant`,
  `hostapd` dan `libwifi-hal-wrapper:64` dibangun dari source crDroid 15.
  Stock `libwifi-hal.so` disimpan sebagai `libwifi-hal-mtk.so` dan dimuat
  dinamis oleh wrapper.
- **Kapan:** Boot normal; modul dimuat oleh `init.wifi.rc` dan driver WLAN
  menunggu `vendor.connsys.driver.ready=yes`.
- **Di mana:** `proprietary-files.txt`, `configs/props/vendor.prop`,
  `BoardConfig.mk`, `device.mk`, `rootdir/etc/init/hw/init.wifi.rc`,
  `rootdir/Android.bp`.
- **Mengapa:** Sebelumnya `/data/vendor/wifi` tidak ada, `wifi` service tidak
  ditemukan, `/vendor/etc/wifi` dan firmware tidak ada, `ro.vendor.wlan.*`
  kosong, dan init gagal melaporkan `Unable to open /lib/modules`, sehingga
  modul WLAN stock tidak pernah dimuat.
- **Bagaimana:** Ambil binary, library, konfigurasi, permission XML, tiga
  fragmen VINTF dan firmware Wi-Fi yang diperlukan dari firmware dump. Import
  rc vendor stock; tambahkan `init.wifi.rc` yang menginsmod `wmt_drv.ko` dan
  `connfem.ko`, menyiapkan direktori data, lalu menjalankan loader/launcher.
  Pakai `libnl` dan `libwifi-system-iface` dari system crDroid 15.

Build source berhasil. Deployed lewat overlay 45 file (termasuk `libnl.so`).
Setelah reboot, `vendor.wifi_hal_legacy` dan `wlan_assistant` running, service
`wifi` ditemukan, `vendor.connsys.driver.ready=yes`. Namun belum ada `wlan0`:
`wmt_launcher` melaporkan `power on 6781 failed` dan HAL gagal menulis
`/dev/wmtWifi` (`I/O error`). Modul stock di `vendor/lib/modules` dari kernel
4.19.191 ditolak kernel aktif 4.19.325 (`disagrees about version of symbol
module_layout`); driver custom juga dibangun built-in (`CONFIG_WLAN_DRV_BUILD_IN=y`).
Log kernel menunjukkan firmware patch terbaca tetapi kalibrasi WMT gagal (-36).
Langkah berikutnya: selesaikan inisialisasi WMT/calibration atau sediakan modul
yang cocok dengan kernel aktif sebelum menguji scan.

Uji yang dibuktikan: service `wifi`, modul dan interface wlan0, `cmd wifi
status`, scan dan hasil scan. Pemicu koneksi nyata, keamanan WPA, dan soft AP
diuji terpisah. Jangan menurunkan verifikasi menjadi keberadaan binary saja.
