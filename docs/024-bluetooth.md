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
  Fork `hardware/mediatek` branch `sixteen` memuat perubahan
  [upstream 011c4155](https://github.com/LineageOS/android_hardware_mediatek/commit/011c4155ae46a9be512da3e12f6ffc27231073b4)
  langsung di `aidl/bluetooth/BluetoothHci.cpp`. Saat menyiapkan checkout
  baru, pastikan fork memanggil `mDeathRecipient->LinkToDeath(mCb)`;
  `vendorsetup.sh` tidak memasang patch Bluetooth.
  *(Crash `H4Protocol::Send` dari `transmit_cb` saat `libbt-vendor.so` mengirim
  paket sebelum `hci_ = h4_hci;` perlu diverifikasi ulang tanpa patch lokal.)*

Uji yang dibuktikan sebelumnya (dengan patch lama, setelah reboot):
`vendor.service.nvram_init=Ready`, `vendor.bluetooth-default.mediatek` running,
`cmd bluetooth_manager enable` memberi `enabled: true`, `state: ON`,
`name: Infinix X670`; disable lalu enable kembali juga ON tanpa crash.
Scan/pairing/audio profil diuji terpisah.

### 26 Des 2026 — pemulihan setelah restart Zygote

X670 slot A BP4A.251205.006: tiga restart SF dengan BT ON diikuti SIGABRT
`hci_backend_aidl.cc:40`. HAL lama (SHA-256 prefix `28c7242b`, sama dengan
staging awal) tidak mengimpor `AIBinder_linkToDeath`. Saat klien mati,
`BluetoothHci.cpp` bisa tetap `ONE_CLIENT` sehingga inisialisasi berikutnya
menerima `ALREADY_INITIALIZED`. Tombstone hanya membuktikan status non-SUCCESS.

Prediksi: callback kematian menutup sesi lama tanpa restart HAL. Build Ninja
modul berhasil; SHA-256 prefix staging dan proses `d446ff8c`. Bind dari
`/data` dan `/dev` nosuid ditolak `execute_no_trans`; pakai tmpfs terpisah
dengan label `mtk_hal_bluetooth_exec`, Enforcing tetap aktif. Satu restart
SF/Zygote dengan Bluetooth ON dan satu siklus OFF/ON berhasil, PID HAL tetap,
tidak ada fatal signal baru. Mount dan file uji dibersihkan; proses aktif
masih memakai build baru. Restart HAL atau reboot memuat binary lama sampai
vendor image baru terpasang. Belum menguji pairing/audio atau cold boot.
