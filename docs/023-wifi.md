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

Uji yang dibuktikan: service `wifi`, modul dan interface `wlan0`, `cmd wifi status`, scan dan hasil scan, koneksi STA (`STB`, `192.168.0.104`).

## Hotspot SoftAP & WPA2/WPA3 (`aba0c50`, `624c1e7`, `01bbae5`, `529c2f8`)
- Tanpa `ro.vendor.wifi.sap.interface=ap0` dan `ro.vendor.wifi.sap.concurrent.iface=ap1` (dibaca `hardware/interfaces/wifi/aidl/default/wifi_chip.cpp:109`), `android.hardware.wifi-service` memilih `wlan1` dan `hostapd` gagal `nl80211: Could not configure driver mode`.
- Driver MT6781 mendukung SAE (`iw phy0 info`: `Device supports SAE with AUTHENTICATE command`), tetapi default `ServiceWifiResources` menyetel `config_wifi_softap_sae_supported=false` sehingga `wpa3_transition` ditolak `ApConfigUtil: Error, SAE requires HAL support`.
- Fix: tambahkan kedua properti di `configs/props/vendor.prop` dan RRO statis `overlay/WifiResOverlay/` (lengkap sesuai stock `WifiResOverlay.apk`: 5 GHz, SAE H2E, ACS, 802.11ac, SAE, MAC randomization, channel list 2.4/5 GHz).
- Bukti live pasca-reboot: `SupportedFeatures=111`, `wpa2` dan `wpa3_transition` keduanya `SoftApState{mState=13, mFailureReason=0, mIface='ap0'}` (`SAP is enabled successfully`), stop bersih. Koneksi client ke hotspot belum diuji fisik.
