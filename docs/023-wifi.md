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

Build source berhasil. Deploy overlay 45 file awal lalu tambahan `fm_cust.cfg`,
FM patch/coeff, firmware BT/SCP, `libnl.so`, `libssl.so` dan tiga library NDK
(source dependency). Setelah reboot, `wlan0` terbentuk, WMT power-on berhasil,
`vendor.wifi_hal_legacy`/`wlan_assistant`/`wpa_supplicant` running dan service
`wifi` ditemukan. `cmd wifi set-wifi-enabled enabled`, `cmd wifi status`,
`cmd wifi start-scan`, dan `cmd wifi list-scan-results` berhasil; daftar scan
berisi jaringan sekitar dengan SSID/BSSID/RSSI. Koneksi WPA, WPS, soft AP dan
stabilitas belum diuji.

Catatan modul: stock `vendor/lib/modules` dari kernel 4.19.191 tidak cocok
dengan kernel aktif 4.19.325 (`disagrees about version of symbol module_layout`).
Custom kernel sudah membangun WLAN/WMT built-in (`CONFIG_WLAN_DRV_BUILD_IN=y`),
sehingga jangan mengandalkan `insmod` stock. Library NDK (`keystore2`, `keymint`,
`secureclock`) dan OpenSSL vendor ditambahkan otomatis oleh Soong sebagai
dependensi source service; verifikasi ada di image setelah clean build.

Uji yang dibuktikan: service `wifi`, modul dan interface wlan0, `cmd wifi
status`, scan dan hasil scan. Pemicu koneksi nyata, keamanan WPA, dan soft AP
diuji terpisah. Jangan menurunkan verifikasi menjadi keberadaan binary saja.
