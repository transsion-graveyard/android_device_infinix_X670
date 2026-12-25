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
  Dua perbaikan source `hardware/mediatek` disimpan di
  `patches/0001-bluetooth-fix-mediatek-aidl-hci.patch`: antrean perintah HCI
  yang dikirim vendor library sebelum `h4_` siap, dan `LinkToDeath` agar HAL
  ditutup saat proses Bluetooth mati sehingga enable berikutnya bersih.

Uji yang dibuktikan (setelah reboot): `vendor.service.nvram_init=Ready`,
`vendor.bluetooth-default.mediatek` running, `cmd bluetooth_manager enable`
memberi `enabled: true`, `state: ON`, `name: Infinix X670`; disable lalu enable
kembali juga ON tanpa crash. Scan/pairing/audio profil diuji terpisah.

Patch `hardware/mediatek` disimpan untuk reproduksi:
`git -C hardware/mediatek apply patches/0001-bluetooth-fix-mediatek-aidl-hci.patch`
dari root device tree. Tanpa patch: `transmit_cb` crash null `hci_` saat
vendor library mengirim perintah sebelum `H4Protocol` siap; tanpa `nvram_daemon`,
HAL init melewati timeout 3 detik framework karena `bt_read_nvram` retry 5 detik.
