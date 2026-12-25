# 024 — Bluetooth MT6631 / MT6781

- **Apa:** Aktifkan Bluetooth memakai service AIDL source crDroid dan vendor
  library stock.
- **Siapa:** `android.hardware.bluetooth-service.mediatek` (source),
  `libbt-vendor.so` dan `libbluetooth_mtk.so` (stock), serta permission XML.
- **Kapan:** Boot normal setelah WMT/connsys siap.
- **Di mana:** `device.mk`, `proprietary-files.txt`, `configs/vendor.prop`
  (firmware BT sudah tersedia dari iterasi Wi-Fi).
- **Mengapa:** Sebelumnya `cmd bluetooth_manager enable` membuat Bluetooth
  crash dengan `Could not find android.hardware.bluetooth.IBluetoothHci` dan
  `HidlHci: assert failed: hci_ != nullptr`.
- **Bagaimana:** Service source `hardware/mediatek/aidl/bluetooth` dimuat
  sebagai `vendor.bluetooth-default.mediatek`; ia melakukan `dlopen` pada
  `libbt-vendor.so` yang bergantung pada `libbluetooth_mtk.so` dan `libnvram`.
  Kernel BT/WMT sudah built-in pada kernel custom; jangan `insmod` modul stock
  4.19.191. `nvram_daemon` stock wajib berjalan lebih awal agar `bt_read_nvram`
  tidak menunggu 5 detik dan memicu timeout inisialisasi AIDL framework.
  `hardware/mediatek` di server di-cherry-pick dari commit upstream
  `LineageOS/android_hardware_mediatek` `011c4155` (`aidl: bluetooth: Link to
  death of the HCI callback`) tanpa patch file lokal di `patches/`.
  *(Crash `H4Protocol::Send` dari `transmit_cb` saat `libbt-vendor.so` mengirim
  paket sebelum `hci_ = h4_hci;` perlu diverifikasi ulang tanpa patch lokal.)*

Uji yang dibuktikan sebelumnya (dengan patch lama, setelah reboot):
`vendor.service.nvram_init=Ready`, `vendor.bluetooth-default.mediatek` running,
`cmd bluetooth_manager enable` memberi `enabled: true`, `state: ON`,
`name: Infinix X670`; disable lalu enable kembali juga ON tanpa crash.
Scan/pairing/audio profil diuji terpisah.
