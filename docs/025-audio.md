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

## Call Audio 64-bit, `SpeechVol_AudioParam.xml`, dan Volume Bluetooth
- **`Hostless_Speech` (`pcm22p`) `pcm_start` `-EPIPE` (`9de3e72` → `aaff8b9`):** `audio.primary.mt6781.so` (baik 32-bit maupun 64-bit) menyetel `config.stop_threshold = 0xffffffff` (`~0U`). Di 32-bit lolos karena `sound/core/pcm_compat.c:349-351` mengecilkan `runtime->boundary <= 0x7fffffff`, sedangkan di 64-bit `runtime->boundary` 64-bit sehingga `snd_pcm_playback_data()` return `0` → `-EPIPE` (`modemPcmStart` melaporkan `-38` = `INVALID_OPERATION` = `-ENOSYS`). Awalnya diperbaiki via fork `tinyalsa/` (`9de3e72`), lalu diganti lebih bersih (`aaff8b9`) dengan shim minimal **`shims/tinyalsa/` (`libtinyalsa_mtk_shim`, `+105/-4986` baris)**: intercept `pcm_open()`/`pcm_set_config()` via `dlsym(RTLD_NEXT, ...)`, isi `snd_pcm_sw_params` dari `pcm_get_config()` dengan `stop_threshold = ~0UL`, lalu `ioctl(SNDRV_PCM_IOCTL_SW_PARAMS)`, di-wire via `.add_needed("libtinyalsa_mtk_shim.so")` di `extract-files.py`.
- **Volume panggilan (`697b865`):** `AudioALSAStreamManager::setVoiceVolume(float)` hardcode `(int)(volume * 5.0f) + 1` (maks `index = 6`), sedangkan `SpeechVol_AudioParam.xml` stock punya 15 entri (`dl_gain[6] = 24 dB`). `configs/audio/SpeechVol_AudioParam.xml` me-rescale indeks `0..6` ke seluruh rentang stock. Loudspeaker panggilan (`scene:0002`) terkonfirmasi keras fisik; earpiece (`scene:8000`, `3-0034` ON, `3-0035` OFF, `zcd2=0x0000`, `zcd3=0x001f`) masih pelan/mati.
- **Volume Bluetooth (`70b8d44`):** `ro.config.media_vol_steps=15` di `configs/props/system.prop` sudah aktif di `system_a` hasil flash (`vol_steps=15`), menyelaraskan `AvrcpVolumeManager` `mDeviceMaxVolume` dengan `indexMax=15`. Uji fisik headset BT vol 1 & 15 masih menunggu konfirmasi.

## Android 16 QPR2 — Fix Crash Loop `libtinyxml2.so` (`6688261`)
- **Gejala:** Saat boot Android 16 QPR2 (`BP4A.251205.006`), `android.hardware.audio.service` crash loop setiap ~5 detik (`SIGSEGV SEGV_MAPERR`, `pc=0x0`, `lr=0x0`, `esr=0x82000005`), menyeret `audioserver` (`loadHwModule() error -2147483646`) dan memicu `Watchdog` kill pada `system_server` di `AudioService.<init>` (`sys.boot_completed` kosong).
- **Akar masalah:** `AudioALSADeviceParser::getCardName()` (`0x1a63e8`) mengalokasikan `tinyxml2::XMLDocument` di stack sebesar **`0x308` byte** (ukuran VNDK v31/`v34`). Di `libtinyxml2.so` Android 16 QPR2, `sizeof(XMLDocument)` membengkak menjadi **`0x370` byte** → konstruktornya menulis nol ke `[x0 + 0x340 .. 0x36f]` (persis 48 byte), menimpa saved `x29`/`x30`/`x23`/`x22`/`x21` milik `AudioALSADeviceParserC2Ev` sehingga `ret` melompat ke `0x0`.
- **Perbaikan (`6688261`, sama dengan `mt6781-devs/android_device_xiaomi_fleur`):** `.replace_needed("libtinyxml2.so", "libtinyxml2-v34.so")` di `extract-files.py` untuk kedua blob yang link ke `libtinyxml2` (`audio.primary.mt6781.so` dan `vendor.mediatek.hardware.pq@2.15-impl.so`), memakai prebuilt `libtinyxml2-v34` dari `hardware/lineage/compat/Android.bp` (`sizeof(XMLDocument) == 0x308`).
- **Verifikasi:**
  - Live bind-mount `libtinyxml2-v34.so` → `/vendor/lib64/libtinyxml2.so` langsung menghentikan crash loop (`sys.boot_completed=1`, `bootanim=stopped`, `vendor.audio-hal`/`audioserver`/`system_server` stabil, `AudioFlinger` `Hardware status: 0`).
  - Regenerasi `extract-files.py` terhadap dump stock `Infinix-Note-12-X670-13-11` sukses (`exit 0`), `vendor/infinix/X670/Android.bp` memakai `libtinyxml2-v34` di kedua modul dan `DT_NEEDED` cocok.
  - Perlu rebuild & flash `vendor.img` agar permanen tanpa bind-mount.
