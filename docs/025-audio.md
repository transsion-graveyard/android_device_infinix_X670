# 025 — Audio MTK dan Bluetooth Audio

- **Apa:** Pulihkan output speaker/headset/BT memakai primary HAL MTK, audio policy
  stock, volume engine Android 15, dan Bluetooth audio source-built.
- **Siapa:** `audio.primary.mt6781.so` (64-bit) + library/config audio stock,
  source `android.hardware.audio.service` (64-bit, `run_64bit`), `android.hardware.audio@7.0-impl:64`,
  `android.hardware.audio.effect@7.0-impl:64`, `android.hardware.bluetooth.audio-impl:64`,
  `audio.bluetooth.default:64`, `audio.r_submix.default:64`.
- **Kapan:** Audio dimuat saat boot; Bluetooth audio saat adapter dan perangkat
  BT aktif.
- **Di mana:** `device.mk`, `proprietary-files.txt`, `vendor/etc/audio*`.
- **Mengapa:** Sebelumnya hanya `audio.primary.default.so` AOSP yang termuat
  (bukan MTK), vektor volume engine Android 15 belum ada sehingga rentang volume
  media `[0..0]`, dan Bluetooth audio library belum tersedia.
- **Bagaimana:** Tambahkan library/config audio stock; rename
  `vendor/lib64/libalsautils.so:vendor/lib64/libalsautils-v31.so;FIX_SONAME`
  dengan `.replace_needed("libalsautils.so", "libalsautils-v31.so")` pada
  `audio.primary.mt6781.so` (pola LineageOS/MTK, tanpa patch `system/media` atau
  `frameworks/av`); salin empat file `audio_policy_engine_*.xml` dari AOSP
  `enginedefault`; pakai source service audio yang sudah ada; tambahkan
  `android.hardware.bluetooth.audio-impl` dan `audio.bluetooth.default`. AIDL
  audio service melakukan `dlopen` `android.hardware.bluetooth.audio-impl.so`
  untuk mendaftarkan provider BT.

Bukti runtime (64-bit service): AudioFlinger mengeluarkan output 48 kHz PCM
32-bit dari HAL MTK tanpa crash; `cmd media_session volume --stream 3 --get`
menunjukkan `[0..25]`; volume diset 7/25 (28%, bukan penuh); probe AAudio menulis
96000 frame. `android.hardware.bluetooth.audio-impl.so` ter-dlopen berhasil
(`createIBluetoothAudioProviderFactory success`), `service check
android.hardware.bluetooth.audio.IBluetoothAudioProviderFactory/default` found,
audio policy memuat module `bluetooth` dengan route `a2dp output`/`BT A2DP Out`.
Properti `bluetooth.profile.a2dp.source.enabled=true` (dan AVRCP/HFP/HID/MAP/
PBAP) mengaktifkan A2DP Source (sebelumnya `A2DP Source State: Disabled`).
Pairing dan suara A2DP/SCO nyata tetap harus diuji dengan headset nyata.

Catatan crash yang sudah diatasi: tanpa `aurisys_config*.xml` playback crash
di `new_aurisys_lib_manager`; tanpa `libblisrc32_vendor`/`libmtklimiter_vendor`/
`libmtkshifter_vendor`/`libmtk_drvb` 64-bit (dan `libtinyalsa.so` 64-bit dari
system stock), dlopen/playback crash di `aurisys_pool_buf_formatter_init` atau
gagal memuat HAL. File dikonfigurasi di `proprietary-files.txt`; `init.mt6781.rc`
membuat `/data/vendor/audiohal/audio_param` untuk `AudioParamParser-vnd`.
Setelah perbaikan: probe AAudio selesai `frames=96000`, HAL tetap running
(`init.svc.vendor.audio-hal=running`), audio policy memuat module `bluetooth`
dan A2DP provider terdaftar.
