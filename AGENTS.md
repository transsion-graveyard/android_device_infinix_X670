# AGENTS.md — Infinix X670 Device Tree

Panduan singkat untuk agen AI dan kontributor yang bekerja pada `android_device_infinix_X670`.

## Mulai di sini — satu layanan per iterasi

**Perbarui bagian ini dalam commit fitur atau hasil uji** setiap kali bukti,
status, penyebab, prosedur atau rollback berubah. Ganti kesimpulan usang.
Catat detail panjang di `docs/` dan perbarui indeks; jangan menyalin log penuh.

1. **Identifikasi.** Baca `git status --short`, `docs/021-charter-validation.md` dan dokumen fitur. Pastikan produk X670, slot aktif dan build yang terpasang; jangan gunakan ulang transport ID lama. Bedakan checkout lokal, tree server yang dirty, staging `out/`, image, overlay dan file yang dilihat proses.
2. **Buktikan gejala.** Ambil `adb_rom_probe` untuk `boot`, `battery`, `sensors`. Telusuri dari node kernel dan izin → ELF/linker → init → VINTF dan registrasi HAL → service framework → UI → fungsi nyata. Berhenti pada lapisan pertama yang gagal. `pm list features` dan proses `running` saja tidak membuktikan fungsi.
3. **Uji satu hipotesis.** Tulis prediksi sebelum edit. Cocokkan device tree pembanding, source crDroid di server, dump stock dan hardware. Jika gagal, laporkan error pertama, bukan rangkaian error turunannya. Periksa AVC walau Permissive; jangan membuat aturan luas dari satu denial.
4. **Pilih eksperimen termurah.** Pisahkan build, transfer, deploy dan reboot. Jangan otomatis mengunduh image sesudah build. Contoh Lights: bandingkan hash binary, library transitif, rc dan fragmen VINTF di `out/target/product/X670/vendor/` dengan HP. Ambil hanya file berbeda, pakai dump lokal jika hash sama. Cek `restorecon`, mode, owner, hash dan visibilitas dari init. Bind untuk uji sementara; bind hilang saat reboot. Untuk rc/VINTF baru uji overlay persisten + reboot bila overlay terpasang sejak first stage. Flash hanya jika jalur file tidak memadai (misalnya APEX multilib, policy saat boot, atau overlay gagal). Hapus hanya override uji milik sendiri.
5. **Verifikasi.** Ulangi probe yang sama, cek `sys.boot_completed`, crash, PID stabil dan fungsi sebelumnya. Catat hasil negatif juga. Untuk log gunakan filter subsystem, jumlah pengulangan dan maksimal beberapa baris bukti; simpan log penuh di luar repo. Perubahan yang membutuhkan stimulus fisik tetap berstatus parsial hingga diuji.
6. **Sebelum reboot/flash.** Pastikan backup sesuai build dan slot, SHA-256 penuh cocok, akses pemulihan tersedia. Sesi ini mengizinkan flash partisi logis via fastbootd saja. Hindari wipe, sideload dan modifikasi partisi kalibrasi. Setelah reboot identifikasi ulang target; jangan mengasumsikan perangkat yang sempat hilang masih memakai serial/transport yang sama.

### Status terakhir dan titik pemulihan

- **Multilib dan baterai, build `64f9352`, slot A:** flash empat partisi logis berhasil; `boot_completed=1`, `zygote64`, linker ARM32 tersedia, buffer crash kosong. Salinan `../imgs/fg-64f9352/` memiliki `SHA256SUMS`. Backup sebelum multilib `../imgs/before-fg.q0IC1A/` **tidak** menyediakan linker ARM32. Untuk regresi sensor pilih vendor multilib yang cocok (`5bedbcbbeb2a…`); prefix hanya untuk identifikasi.
- **USB:** bila ADB hilang, cek `lsusb`, `adb devices -l`, `fastboot devices` dan log USB host. `0e8d:2008` + `iConfiguration=mtp` berarti tidak ada interface ADB. `unauthorized` berarti interface ada dan perlu persetujuan pengguna. `0e8d:201c` tanpa transport pernah pulih setelah server ADB akun `rd` memakai `ADB_LIBUSB=1` dan key yang sama. Jangan me-restart server saat transfer berlangsung. Jangan mencetak key atau mematikan autentikasi.
- **Sesudah flash multilib** USB sempat MTP saja; setelah kembali terhubung, `persist.sys.usb.config=adb` terverifikasi di runtime dan penyimpanan properti, `ro.adb.secure=1` dan `ro.debuggable=0`. Hash rc USB sama dengan backup. Default offline lama berbeda (`docs/020`). Periksa persistensi pada reboot berikutnya sebelum mengubah konfigurasi USB.
- **Sensor (docs/022):** baseline `devInitCheck=-19`, 8 node `m_*misc` ada `0600 root:root`, probe event `active=False`. Multi-HAL source + sub-HAL stock wajib mengekspor namespace `libaedv` di `PRODUCT_SOONG_NAMESPACES`, bukan hanya extract-utils. Properti `ro.vendor.mtk.sensor.support=yes` diperlukan sub-HAL; sudah ditambahkan ke `vendor.prop`. Runtime terverifikasi: 13 sensor terdaftar, `sensors.mt6781.so` termuat. `ACCELEROMETER` (`mxc4005xc`, 3-axis accel only) valid live (`0.34, 1.11, 9.77`), magnetometer (`mmc5603_x670`) dan light (`stk33562_l`) valid. Gyro `MTK` memberi `ts=0 data=0` karena `infinix_x670_defconfig` hanya mengaktifkan `CONFIG_MTK_GYROHUB=y` tanpa driver chip gyro fisik. Proximity (`stk33562_p`) perlu stimulus fisik.
- **Camera (docs/021):** `camerahalserver` + `libaaa_ltm{,x}.so` (`liblog.so`) + `vendor/lib64/mtkcam/libmtkcam_streaminfo_plugin-p1stt.so` + `libmtkperf_client_vendor` + 40 tuning libs `s5kjn1`/`hi1631q` + source `vendor.mediatek.hardware.mtkpower@1.2-service.stub` (`DM Y`) + `vendor.transsion.hardware.trancam.trancamserver@1.0-service` (`DM Y`) + `atms@1.0`/`bgservice@1.1`/`isphal@1.0`/`postproc@1.0` (`DM Y`) + 14 props `persist.vendor.camera3.pipeline.bufnum.*` + izin `/dev/{seninf,kd_camera_hw,camera-*,flashlight,MAINAF}` & `/dev/MTK_SMI` (`0660 media:media`) di `init.mt6781.rc`. Fix `incStrongRequireStrong()` wajib memakai `replace_needed("libutils.so", "libutils-v32.so")` pada `camerahalserver` **dan** `android.hardware.camera.provider@2.6-impl-mediatek.so`/`libmtkcam_stdutils.so`/`libmtkcam_device3_utils.so`/`libmtkcam_device3_app.so` (kalau hanya di `libmtkcam_device3_app.so`, tetap ter-preempt oleh `libutils.so` dari `camerahalserver`). **Root cause `CAMA Lost p1 done` / `WAIT_IRQ`:** `vendor/lib64/mtkcam/libmtkcam_streaminfo_plugin-p1stt.so` hilang (`Couldn't find the plugin id(P1STT)`). Setelah di-push ke `/vendor/lib64/mtkcam/`, `StreamInfoPluginManager` memuat plugin P1STT, `dma done` berubah `0x36005 → 0x3f385`, `WAIT_IRQ=0`, crash buffer kosong, dan depan (`hi1631q`, `P1_DON_2..188`, `exe_us: ~15.6 ms`) + belakang (`s5kjn1`, `dma done(0x3f785)`, `exe_us: ~32.9 ms`, `int_us: ~70 ms`) mengalir kontinu tanpa `Lost p1 done`. **Stock `TranssionCamera` (`8d910b9`, `84d0d3c`, `c5734b6`):** wajib di `/system_ext/app/TranssionCamera/` (bukan `/data/app/` karena `libnativeloader` memfilter `vendor/etc/public.libraries.txt` jika `uses_libraries=` kosong pada `target_sdk_version=33`) bersama lib `/system_ext/lib64/` (`libzbar`, `libiconv`, `libArcFilter`, `libarcsoft_frc`, `libjniarcsoft_frc`, `libNvStreamingSdkCore`, `libcvface_api`, `libjni_cvface_api`, `libaudiotoolkit`, `libeffect`, `libc++_shared`, `libjnistblur_preview_api`, `libstblur_preview_api`) + 18 model AI `/vendor/data/camera/model/` (`scene.tflite`, `facesr_hd_composite_ref_4.1.15_mtkg96_ppl3_ocl.model`, `lightforgender*`, dll.). Uji live: `AI CAM`, `FRONT`, `BEAUTY`, `PORTRAIT`, dan `FILM` **0 crash** dan menyimpan 5 JPG baru. Mode `VIDEO` menunggu flash build `d5b5321` (`android.hardware.media.c2-mtk-service` ter-link `libstagefright_foundation-v33.so`, `vpud.rc`, `media.c2.hal.selection=aidl`, `debug.stagefright.c2inputsurface=-1`).
- **RIL / Telephony (docs/021):** `ccci_mdinit` + `vendor.ccci_rpcd` + `gsm0710muxd` (ELF32 + 32-bit `libmtk{cutils,property,rillog}.so`) + `muxreport` + `mtkfusionrild` (`libutils-v32.so`) + `/dev/radio` + manifest `android.hardware.radio@1.6`/`ISap@1.2`/`radio.config@1.3` + props `ro.vendor.mtk_protocol1_rat_config=Lf/Lt/W/G`, `ro.vendor.mtk_ril_mode=c6m_1rild`, `persist.radio.multisim.config=dsds`, dll. Terverifikasi auto-start bersih di boot: `radio@1.6::IRadio/slot{1,2}` & `radio.config@1.3` `DM,FC Y`, `Service phone: found`, baseband `MOLY.LR13.R2.MP.V97.6.P21`, `gsm.sim.state=[LOADED,LOADED]`, SIM1 `by.U` `IN_SERVICE` LTE (`level=3`), SIM2 `Telkomsel` `IN_SERVICE` GSM (`level=4`), crash buffer kosong. Panggilan/data/112 nyata belum diuji.
- **Fingerprint (docs/021):** source `android.hardware.biometrics.fingerprint@2.1-service` + wrapper `shims/fingerprint` (`fingerprint.fpsensor.so`, `id = "fingerprint"`) + `fpsensor_fingerprint.default.so` (unpatched) + TA `85fbf4cc` + Trustonic `mcRegistry` `.drbin`/`.tlbin` (`030c*`, `0609*`, `0805*`, `4018*`, `5020*`). Tanpa 10 file `mcRegistry` tersebut, `TCI_FP_CMD_INIT` gagal `-510` (`0xfffffe02`). Setelah di-push & reboot, `uinput-fpsensor` (`/dev/input/event6`) langsung muncul saat boot, `CHIP HARDWARE_ID: 0x7312`, `CAL_DATA_INIT_DONE: 1`, `fp_openHal ret = 2004318071`, `HAL deaths: 0`, crash kosong. Enroll/unlock fisik belum diuji.
- **Soong `undefined module`:** ambil baris `depends on undefined module` dan `can be found in these namespaces` dari log, gunakan `patch_resolve_namespace`. Contoh `libaedv`: `hardware/mediatek/libaedv/Android.bp` mendefinisikan namespace sendiri. Impor eksplisit di `extract-files.py`, regen, periksa `vendor/infinix/X670/Android.bp`. Jangan menggandakan modul stock atau melewati cek ELF. Untuk `Unresolved symbol` periksa simbol termangle, ABI dan ekspor provider (`readelf -Ws`) sebelum `add_needed`.
- **Wi-Fi (docs/023):** prefer source-built `android.hardware.wifi-service`, `wpa_supplicant`, `hostapd`, `libwifi-hal-wrapper:64` (pola Fleur). Stock `libwifi-hal.so` di-rename menjadi `libwifi-hal-mtk.so` (`FIX_SONAME`) agar wrapper memuatnya. `libnl.so` dan `libssl.so` perlu di `/vendor/lib64`; source service juga membutuhkan NDK `android.system.keystore2-V1-ndk`, `android.hardware.security.keymint-V1-ndk` dan `secureclock-V1-ndk`. Stock `fm_cust.cfg`, `mt6631_fm_v1_{coeff,patch}.bin`, firmware BT dan `remoteproc_scp` wajib ada agar WMT launcher/kalibrasi berhasil (tanpa ini WMT power-on gagal -36 dan `/dev/wmtWifi` I/O error). Setelah deploy overlay + reboot: `wlan0` tersambung (`STB`), service `wifi`, `vendor.wifi_hal_legacy`, `wlan_assistant`, `wpa_supplicant` running. **Hotspot SoftAP + WPA2/WPA3 (`aba0c50`, `624c1e7`, `01bbae5`, `529c2f8`):** `ro.vendor.wifi.sap.interface=ap0` + `ro.vendor.wifi.sap.concurrent.iface=ap1` (dibaca `hardware/interfaces/wifi/aidl/default/wifi_chip.cpp:109`) + RRO `overlay/WifiResOverlay/` (lengkap sesuai stock `WifiResOverlay.apk`: `config_wifi_softap_sae_supported=true`, 5 GHz, SAE H2E, ACS, 802.11ac, MAC randomization, channel list 2.4/5 GHz). Terverifikasi live pasca-reboot: `SupportedFeatures=111`, `wpa2` & `wpa3_transition` (`SoftApState{mState=13, mIface='ap0'}`) **enabled successfully**. BT/GPS/FM dan modul stock mismatch tetap terpisah; jangan `insmod` modul 4.19.191 di kernel 4.19.325 (WLAN/WMT built-in).
- **Bluetooth (docs/024):** source `android.hardware.bluetooth-service.mediatek` + stock `libbt-vendor.so`/`libbluetooth_mtk.so`; kernel BT/WMT built-in (jangan insmod modul 4.19.191). Tidak lagi memakai patch lokal `patches/`; `LinkToDeath` diambil langsung dari commit upstream `LineageOS/android_hardware_mediatek` (`011c4155`, cherry-pick di server `hardware/mediatek`). Terverifikasi setelah reboot tanpa `pending_hci_packets`: `state: ON`, `disable` → `state: OFF`, `enable` → `state: ON`, crash buffer kosong. `vendor/bin/nvram_daemon` + rc stock wajib dijalankan lebih awal; ia mengeset `vendor.service.nvram_init=Ready` dan mencegah `bt_read_nvram` retry 5 detik > timeout framework 3 detik.
- **Audio (docs/025):** `audio.primary.mt6781.so` + config stock + `audio_policy_engine_*.xml` AOSP + source `android.hardware.bluetooth.audio-impl:64` / `audio.bluetooth.default:64` / `audio.r_submix.default:64` + `run_64bit=true` (service audio 32-bit crash di HAL MTK `AudioSpeechEnhanceInfo::IsAPDMNRTuningEnable` saat probe input). **Jangan** patch `system/media` (`libalsautils`) atau `frameworks/av` (`libaudioclient_aidl_conversion`); pakai pola Fleur: `vendor/lib64/libalsautils.so:vendor/lib64/libalsautils-v31.so;FIX_SONAME` di `proprietary-files.txt` dan `.replace_needed("libalsautils.so", "libalsautils-v31.so")` di `extract-files.py`. `audio.primary.mt6781.so` tidak membutuhkan `libaudioclient_aidl_conversion.so` maupun `libaudiofoundation.so`. **Fix crash `aurisys_arsi_parsing_param_file` (`SIGSEGV`, `73c5a47`):** tambahkan `libMtkSpeechEnh.so`, `lib_speech_enh.so`, dan `lib_iir.so` ke `proprietary-files.txt` (tanpa ini `AudioALSAPlaybackHandlerNormal::open()` memicu `AUD_ASSERT(dlopen_handle != NULL)`). **Fix speaker bisu (`0c92c1d`):** tambahkan `vendor/firmware/fs1599.fsm` (tanpa ini `fs15xx 3-0034` gagal `request fs1599.fsm failed: -2` dan `fsm_speaker_onn: init failed: -22`). **Fix call audio (`35edcd8` + stock `audio_policy_configuration.xml`):** `/dev/usip` wajib `0660 media:media` di `init.mt6781.rc` (tanpa ini `SpeechExtMemUSIP` gagal `errno: 13`). Pastikan `/vendor/etc/audio_policy_configuration.xml` memakai `<attachedDevices>` stock lengkap (8 device termasuk `Built-In Mic`, `Voice Call In`, `Telephony Tx`; versi overlay lama yang terpotong membuat `updateCallRoutingInternal()` gagal). Bukti `TC@6`: `routingOutputDevicePhoneCall()`, `setVoiceVolume(index=6, mode=2)`, `SpeechDriverNormal` ↔ MD1, `modemPcmStop/Close` bersih. **Fix `pcm_start` `Broken pipe` (`-EPIPE`) pada `Hostless_Speech` (`pcm22p`) di 64-bit:** `audio.primary.mt6781.so` (baik 32-bit maupun 64-bit) menyetel `config.stop_threshold = 0xffffffff` (`~0U`). Di 32-bit ini lolos karena `sound/core/pcm_compat.c:349-351` mengecilkan `runtime->boundary <= 0x7fffffff`, sedangkan di 64-bit `runtime->boundary` 64-bit (`~0x4000000000000000`) sehingga `snd_pcm_playback_data()` return 0 → `-EPIPE` (`modemPcmStart` melaporkan `-38` = `INVALID_OPERATION` = `-ENOSYS`). Fix di dalam device tree (`9de3e72` → `aaff8b9`): diganti dari fork `tinyalsa/` menjadi shim minimal `shims/tinyalsa/` (`libtinyalsa_mtk_shim`, `+105/-4986` baris) yang meng-intercept `pcm_open()`/`pcm_set_config()` via `dlsym(RTLD_NEXT, ...)`, mengisi `snd_pcm_sw_params` dari `pcm_get_config()` dengan `stop_threshold = ~0UL`, lalu `.add_needed("libtinyalsa_mtk_shim.so")` di `extract-files.py` (`~/crdroid/external/tinyalsa` tetap bersih). Aman karena `CONFIG_MTK_AUDIODSP_SUPPORT` dan `CONFIG_MTK_VOW_BARGE_IN_SUPPORT` tidak aktif di `infinix_x670_defconfig`. Setelah push `libtinyalsa.so` hasil uji, `modemPcmStart()` sukses tanpa `Broken pipe` dan `fsm_speaker_onn` tetap aktif. **Fix volume panggilan pelan (`697b865`):** `AudioALSAStreamManager::setVoiceVolume(float)` hardcode `(int)(volume * 5.0f) + 1` (maks `index = 6`), sedangkan `SpeechVol_AudioParam.xml` stock memiliki 15 entri (`dl_gain[6] = 24 dB` redaman, bukan `1..3 dB`). `configs/audio/SpeechVol_AudioParam.xml` me-rescale indeks `0..6` ke seluruh rentang stock (`voice_call` tetap `<indexMax>7</indexMax>`). **Belum tuntas:** suara panggilan di **loudspeaker** (`scene:0002`) sudah keluar & lebih keras (terkonfirmasi fisik), tetapi **earpiece** (`scene:8000`, `3-0034` ON dengan `18h=0x0004`, `19h=0x0007`, `21h=0x8410`, `22h=0x0300`, `3-0035` OFF, `zcd2=0x0000`, `zcd3=0x001f`) masih mati/terlalu pelan sehingga masih perlu loudspeaker. **Volume Bluetooth (`mDeviceMaxVolume=25` vs `indexMax=15`):** `ro.config.media_vol_steps` masih kosong pada `system.img` lama, sehingga `AvrcpVolumeManager` mengirim `avrcpVolume=5/127` di vol 1 (mati total) dan maks `76/127` (60%) di vol 15; rebuild `system.img` (`configs/props/system.prop`) menyelaraskannya ke 15 (`1→8`, `15→127`). **Speaker curve (`7f2ec40`):** `configs/audio/audio_policy_engine_{default_,}stream_volumes.xml` (`indexMax=15`, `20% = -22 dB`). **DTS Audio (`3c6e66c`):** `libdtsaudio.so` + `libdts-eagle-shared.so` + `libsqlite.vendor:64` + 22 file `vendor/etc/dts/*`. Properti `bluetooth.profile.a2dp.source.enabled=true` (plus AVRCP/HFP/HID/MAP/PBAP/OPP/GATT) wajib ada di `vendor.prop`; tanpa itu AdapterServiceConfig mematikan semua profil selain GATT/HEARING_AID dan `A2DP Source State: Disabled`. Volume media `[0..25]`, diset 7/25 (28%, jangan full volume; banyak orang di rumah) — bukti: AudioFlinger 48 kHz PCM32, AAudio 96000 frame, BT audio provider found, module bluetooth policy loaded, crash buffer kosong. Pairing + suara A2DP/SCO headset nyata belum diuji.
- **Power, Thermal, Display & Overlays (`09318a4`, `b5373a8`, `0b123dd`, `529c2f8`, `ff41e00`, `9dbfa03`, `eff6ed3`, `f6dc3a0`):** source AIDL `android.hardware.power-service.lineage-libperfmgr` (`1bba8c8`) + `android.hardware.thermal-service.mediatek` (`f94e5f4`) **wajib** menyertakan namespace `hardware/google/interfaces` dan `hardware/google/pixel` serta package `libperfmgr`, `pixel-power-ext-V1-ndk`, `pixelatoms-cpp` (`09318a4`; tanpa ini boot stuck saat overlay `/vendor` kosong). **Codec2 / `c2.mtk.*` HW (docs/026):** `link_v33_libstagefright_foundation=true` di `device.mk` (`hardware/mediatek/aidl/codec2/Android.bp:37`) + `.replace_needed("libstagefright_foundation.so", "libstagefright_foundation-v33.so")` pada 5 lib `libcodec2_mtk_*`/`libcodec2_vpp_*` (tanpa ini `AHandler::deliverMessage()` deadlock pada `mLock` karena ABI Android 13→15) + `vpud`/`vpud.rc` + 12 blob 32-bit + `libion.vendor:32`/`libmtkperf_client_vendor:32` + `/dev/vcu` `0660 media:system` + `ro.media.xml_variant.codecs=_c2` (UTF-8 BOM di `media_codecs_c2.xml` di-strip) + `debug.stagefright.c2inputsurface=-1` (`b5373a8`) + `media.c2.hal.selection=aidl` (`30eb0ce`). **Terverifikasi live pasca-flash `d5b5321` (slot A):** `android.hardware.media.c2-mtk-service` ter-link `libstagefright_foundation-v33.so`, `IComponentStore/default` (AIDL) terdaftar (`PID 833`), `vpud` auto-start (`PID 1022`), `screenrecord` `3.2M` (`REC_EXIT=0`), `TranssionCamera` `VIDEO` 4 detik → `VID_20261225_174247.mp4` (`1.08 MB`, crash=0). **Vibrator (`87bad3f`):** wajib `vendor/firmware/aw8622x_{haptic,osc_rtp_12K_10s,rtp}.bin` (tanpa ini `aw8622x_activate_store: ram init failed`); setelah di-push & `ram_update`: `ram_num = 5`, checksum `0x764c`, `enter ram loop mode`. Seluruh 62 file `vendor/firmware/` (`14 MB`) ikut masuk di `28a28a9`. **Recovery OTG (`28879a7`, `846214e`):** `init.recovery.usb.rc` (`events_dfl_poll_msecs 1000`), `fstab.mt6781` (`usbotg` `auto`), `BOARD_RAMDISK_USE_XZ := true` (`boot.img` `32M`). **`.rc` split (`eff6ed3`) & `vendorsetup.sh` (`f6dc3a0`):** `init.mt6781.{power,connectivity}.rc` (menggantikan `init.wifi.rc`), `vendorsetup.sh` idempoten auto-apply `patches/`. **SELinux (`3abba9f`, `c7ac411`, `2864f82`):** label `/dev/fpsensor` (`fpsensor_device`), `/proc/gesture_function` (`proc_dt2w`), `vpud` (`vpud_native_exec` dari `sepolicy_vndr`), rules `hal_power_default`/`hal_fingerprint_default`/`mtk_hal_camera`; `sepolicy_neverallows` & `vendor_file_contexts` lolos bersih. **Touch boost (`9dbfa03`):** A/B verified seimbang (`eas_boost=50`, `duration=100ms`, `time_to_last_touch=5000ms`, `deboost_when_render=1`) mengalahkan `500ms`/`deboost=0` (`1.07%` vs `1.44%`, legacy **`0.00%`** vs `0.72%`, `p99=21ms` vs `25ms`, `Slow UI=0`). **Catatan OverlayFS:** selalu `rm -f` sebelum `cp` saat menimpa file di `/vendor/lib64/` yang ukurannya membesar agar `bionic` `CheckFileRange` tidak membaca `st_size` stale dari `lowerdir`. **SurfaceFlinger (`0b123dd`, `eda3f76`):** properti durasi stock X670 (`use_phase_offsets_as_durations=1`, `sf=27.6ms`, `app=20ms`, `hwc.min=23ms`, `disable_backpressure=1`, `latch_unsignaled=1`, `predict_hwc_composition_strategy=0`, `max_frame_buffer_acquired_buffers=3`; **jangan** campur dengan `*_phase_offset_ns` karena `VsyncConfiguration.cpp:244` memanggil `LOG_ALWAYS_FATAL_IF`). **PowerHAL / Kernel / Affinity tuning (`90a6692` → `1ef8033` → `dcf0a5e` + `DRAMBoost` + `PerfservCpuFreq`):** `init.mt6781.rc` mengatur `system-background/cpus=0-7` (karena `surfaceflinger` ada di `/system-background`), `foreground=0-7`, `background=0-5`, `custom_boost_gpu_freq=56` (`300 MHz` idle; `48` salah = `430 MHz`), `sched_migration_cost_ns=200000`, per-policy `schedutil` `500/20000`, `dvfs_margin_value=130`, `usrtch=1`, dan izin node boost `system:system`. `configs/powerhint.json` mengaktifkan `AdpfConfig` (`uclamp` per-task), `TABoostPerf=50`, `PreferIdle="1 1"`, `DRAMBoost` (`ddr=0` → `4266 MHz`), dan `PerfservCpuFreq` selama `LAUNCH`/`INTERACTION`/`DISPLAY_UPDATE_IMMINENT`. Patch minimal `frameworks/base/core/jni/android_util_Process.cpp` (sedang di-bind-mount sementara) memperbaiki hardcode `4+4` AxionAOSP `BoostFrameworkService` menjadi deteksi dinamis `cpuinfo_max_freq` (`MT6781 6+2`: `big={6,7}`, `small={0..5}`). Hasil live: **Cold Launch+Close `Launcher3` `0.00%` (`0/192`, `p99=15 ms`)**, **Cold `SystemUI` `0.89%` (`1/112`, `p99=16 ms`)**, **5× Shade `SystemUI` `1.37%` (`4/291`, legacy `1.72%`, `p50=9 / p90=14 / p95=17 / p99=21 ms`, `Slow issue=0`, `GPU p50=3 ms`)**, idle `ddr=-1`, `gpu=56 300000`. **RRO Overlays (`529c2f8`, built via `aapt2` <1s tanpa Soong, dikelompokkan di `# Overlays (RRO)`):** `FrameworkResOverlay` (auto-brightness stock 17-level/18-value, AMOLED burn-in/doze/AOD, `config_is_powerbutton_fps=true`, `config_biometric_sensors=["0:2:15"]`), `SystemUIResOverlay` (`doze_display_state_supported=true`, `status_bar_padding_{start,end}=4dp`), `WifiResOverlay` (`SupportedFeatures=111`). Semua 3 RRO aktif `[x]` pasca-reboot, `crash=0`. **SELinux:** `hal_power_default.te` (`2118659`) + `mtk_hal_usb.te` (`39f2956`).
- **Overlay persistensi:** `adb_vendor_push` mode `replace` menimpa file vendor lama secara persisten setelah remount overlay; `overlay` untuk file baru. Hapus file uji sendiri. Source-built WiFi rc otomatis terpasang; rootdir `init.wifi.rc` diimpor lewat `init.mt6781.rc`. Jangan menambah VINTF fragment manual yang bentrok dengan source (hostapd/supplicant source menyediakan manifest sendiri).
- **Update 25 Des 2026 (IMS, PQ, Logcat, Kernel, Tree Cleanup):** **IMS (`67cab7c`):** `vendor/mediatek/ims/ims.mk` di server menyediakan `mtk-ims`, `mtk-ims-telephony`, dan `persist.dbg.{volte,vt,wfc}_avail_ovr=1` di `product.img` (belum ikut ter-flash pada `d5b5321`); daemon stock `volte_{imcb,imsm_93,md_status,stack,ua,clientapi_ua}`, `epdg_wod`, 6 `.rc`, 6 lib, dan 6 prop IMS sudah ditambahkan. **Picture Quality (`6428ff4`, `e3638dd`):** `pq@2.15-impl.so`, `libaalservice.so`, `mmagent@1.{0,1}.so` + `libutils-v32` fixup terverifikasi live `DM Y` (`@2.0..2.15`, `PID 16809`). **Kernel lokal (`Image.gz` `5f9825bc…`, `15M`):** `CONFIG_MTK_MDDP_SUPPORT=y` (untuk `/dev/mddp` `tetheroffloadservice`, `+ cc-disable-warning default-const-init-var-unsafe` di `mddp/Makefile`) + stub no-op ioctl `0x54` (`0xc00c6494`, `mtk_drm_ioctl_get_pq_caps`). **Logcat & Charger (`c220f40`, `00d58a3`, `c05932f`):** `shims/fpsensor/` (`libfp_log_shim`, turunkan `fpCoreHal [INFO]` `6→4` tanpa binary patch) + `vendor_logtag.mk` (244 tag unik konsensus ≥4/5 repo MTK, `eng=I`, lainnya `S`) + blok `on charger` di `init.mt6781.power.rc` untuk `kpoc_charger`. **Props & SELinux (`b9fbc58`, `579293b`):** `ro.audio.silent=0`, `ro.audio.usb.period_us=16000`; `androidboot.selinux=permissive` dihapus di `BoardConfig.mk`. **Cleanup (`c419d05`, `af8358c`, `40eb964`, `0992f3b`, `abdec79`, `5ae23d9`, `3557363`, `3ae165e`):** rapikan `vendor.prop`, `BoardConfig.mk`, `device.mk`, `proprietary-files.txt` (26 blok/1118 file, `mcRegistry` 28 file di `# TEE`, `vendor/firmware/` 62 file di `# Firmware`), dokumentasi & normalisasi komentar `overlay/`, `.prop`, `.mk`, `rootdir/`. **Server build `kitkat.serverhive.in` expired** — `bacon` final menunggu server baru (`Image.gz` `5f9825bc…` sudah di lokal `out/arch/arm64/boot/Image.gz`).

> **ATURAN KERAS — PREFER AIDL/SOURCE.** Jika ada alternatif AIDL atau modul source di tree crDroid (`hardware/mediatek/aidl/`, `hardware/interfaces/*/aidl/`), **utamakan itu** dibanding binary/HAL proprietary stock — selalu cek source dulu sebelum menambahkan blob ke `proprietary-files.txt`. Terkonfirmasi tersedia di `hardware/mediatek/aidl/`: `bluetooth`, `codec2` (`android.hardware.media.c2-mtk-service`, mendefinisikan `libcodec2_mtk_{c2store,vdec,venc}`), `gadget`, `health`, `memtrack`, `thermal` (`android.hardware.thermal-service.mediatek`), `usb`, `vibrator` (`android.hardware.vibrator-service.mediatek`).
>
> **ATURAN KERAS — JANGAN PERNAH RECALL DARI MEMORI.** Selalu verifikasi flag, property (`ro.debuggable`, `ro.adb.secure`, dll.), perilaku build variant (`eng`/`userdebug`/`user`), dan konfigurasi langsung dari source crDroid 15 / output `out/target/product/X670/` (mis. `system/build.prop`) sebelum menjawab atau mengubah file. Contoh nyata: crDroid 15 `userdebug` meng-set `ro.debuggable=0` & `ro.adb.secure=1` (berbeda dari asumsi AOSP standar).
>
> **ATURAN KERAS — VERIFIKASI ERROR/WARNING DI SOURCE AOSP/KERNEL.** Sebelum menyimpulkan arti kode error atau warning (mis. `-38`, `-EPIPE`, `Broken pipe`), selalu grep dan baca definisi/callsite aslinya di source AOSP (`~/crdroid`) atau kernel sebelum membuat asumsi atau mengubah file. Contoh nyata: `-38` = `INVALID_OPERATION` = `-ENOSYS` di `system/core/libutils/include/utils/Errors.h:48`, bukan sembarang kode MTK.
>
> **ATURAN KERAS — PERUBAHAN HANYA DI DEVICE TREE.** Jangan memodifikasi source AOSP/eksternal di luar `android_device_infinix_X670` (seperti `external/tinyalsa`, `system/`, `frameworks/`). Jika butuh perubahan, **fork** atau buat **wrapper/shim** di dalam device tree ini (mis. `tinyalsa/`, `shims/`, atau `aidl/`), lalu wire via `device.mk` / `extract-files.py`.
>
> **ATURAN KERAS — SELALU PERBARUI `docs/` DAN `AGENTS.md`.** Setiap kali fitur selesai, bug ditemukan/diperbaiki, atau hasil uji baru terverifikasi, **wajib langsung perbarui** dokumen terkait di `docs/` (minimal `docs/021-charter-validation.md` dan dokumen subsistemnya seperti `docs/023-wifi.md`, `docs/025-audio.md`) serta ringkasan status di `AGENTS.md` — jangan menunggu pengguna mengingatkan.
>
> **ATURAN KERAS — SELALU PAKAI `m -k 0` SAAT BUILD.** Jika terpaksa menjalankan full build Soong/Make (mis. `m vendorimage systemimage`), **wajib pakai flag `-k 0`** (`m -k 0 <target>`) agar seluruh error terkumpul dalam satu kali jalan dan tidak membuang waktu patch error satu per satu.

## Pelajaran & Kesalahan yang Jangan Diulang

1. **Jangan jalankan `m vendorimage` / `soong_ui` / `ckati` berulang-ulang.** Saat `out/combined-lineage_X670.ninja` sudah ada dan `.bp`/`.mk` tidak berubah, jalankan `prebuilts/build-tools/linux-x86/bin/ninja -f out/combined-lineage_X670.ninja <target>` langsung (**31 detik** vs 6 menit). Saat build penuh memang diperlukan (`.bp`/`.mk` berubah), **selalu pakai `m -k 0 <target>`** untuk mengumpulkan semua error sekaligus. Selalu cek apakah ada proses `soong_ui`/`soong_build`/`ckati` lain sebelum mulai — jangan bunuh build lain dan jangan mengulang `m` setelah pengguna meminta berhenti.
2. **Jangan push `.rc` atau VINTF XML ke overlay `/vendor` sebelum binary & seluruh `DT_NEEDED`-nya terbukti link bersih.** Uji dulu dengan `timeout 1 <binary>` di HP (tanpa reboot). Mem-push `android.hardware.gnss-service.mediatek.rc`, `mtk_agpsd_p.rc`, dan `gnss-default.xml` saat `android.hardware.gnss@2.1.so`, `libcurl.so`, dan `libexpat.so` belum ada menyebabkan crash-loop dan `system_server` hang di `bootanim`.
3. **OverlayFS overwrite gotcha:** Saat menimpa file di `/vendor/lib64/` yang berasal dari `lowerdir` EROFS dengan ukuran baru lebih besar, **selalu `rm -f` sebelum `cp`** agar `bionic` `CheckFileRange` tidak membaca `st_size` stale. Untuk patching ELF di host lokal, gunakan `prebuilts/extract-tools/linux-x86/bin/patchelf-0_18` (bukan `patchelf` bawaan distro).
3. **Cek nama modul & ABI sebelum build/push:**
   - `gnss-default.xml` bentrok dengan `hardware/interfaces/gnss/aidl/default` → rename ke `vendor/etc/vintf/manifest/gnss-mtk.xml` (pola Fleur).
   - `fingerprint.default.so` bentrok dengan stub `hardware/libhardware/modules/fingerprint` → pakai wrapper source `shims/fingerprint` (`fingerprint.fpsensor.so`, `id = "fingerprint"`) yang me-`dlopen("/vendor/lib64/hw/fpsensor_fingerprint.default.so")` + `ro.hardware.fingerprint=fpsensor` (tanpa `binary_regex_replace`).
   - Pastikan ABI binary & library cocok (`android.hardware.audio.service` dengan `run_64bit,true` adalah `ELF64` → seluruh blob audio & `bluetooth.audio` harus `:64` / `vendor/lib64/`).
4. **Jangan patch source AOSP/MTK jika ada solusi standar:**
   - Bluetooth `LinkToDeath`: cherry-pick upstream `LineageOS/android_hardware_mediatek` `011c4155` (tidak perlu patch lokal `pending_hci_packets`).
   - `libalsautils.so`: pakai `vendor/lib64/libalsautils.so:vendor/lib64/libalsautils-v31.so;FIX_SONAME` + `.replace_needed(...)` (jangan patch `system/media` atau `frameworks/av`).
   - `libsysenv.so` & `libnvram.so`: sama-sama butuh `libbase_shim.so` untuk `_ZN7android4base4Trim...`.

## Device & Target Baseline
- **Device:** Infinix X670 (Infinix NOTE 12), SoC **MT6781** (Helio G96), **UFS**, Virtual A/B, shipping API level **31**.
- **Target ROM / Android:** crDroid 15 / LineageOS 22.2 (**Android 15**, `TARGET_RELEASE=bp1a`).
- **Build flavor:** **Vanilla** (default di crDroid 15; `WITH_GMS` hanya dicek untuk `true`, sehingga `WITH_GMS`/`WITH_GAPPS`/`PRODUCT_BUILD_PROP_OVERRIDES` sudah dihapus dari `lineage_X670.mk`).
- **Filesystem:** Semua partisi dinamis (`system`, `system_ext`, `product`, `vendor`) saat ini memakai **`erofs`** di `BoardConfig.mk` (hemat ruang & flash cepat). `rootdir/etc/fstab.mt6781` mendukung keduanya (`erofs` dan `ext4`).
- **Tujuan branch:** Pulihkan satu fitur per iterasi dari baseline barebone. Cek `sys.boot_completed=1`, buffer crash dan `getenforce` setiap kali. Enforcing adalah target akhir; build investigasi memakai Permissive. Angka berikut berasal dari baseline lama:
  - Ukuran `vendor.img` (`erofs`, `userdebug`, Pure 64-bit, AIDL USB) berhasil dipangkas dari **551 MB → 47 MB** (~91.5% lebih kecil; `product` 353 MB, `system_ext` 454 MB, `system` 548 MB, `boot` 32 MB, OTA zip **1.1 GB**).
  - Detail lengkap hasil uji empiris: `docs/009-minimal-boot-results.md`–`docs/015-second-pass-trim.md`.
- **Arsitektur saat ini (docs/019):** aplikasi dan Zygote 64-bit, native arm64 + arm. `lineage_X670.mk` mewarisi `core_64_bit_only.mk` yang langsung memilih `zygote64`. Pertahankan `ZYGOTE_FORCE_64 := true` di `BoardConfig.mk` bersama `TARGET_2ND_ARCH := arm` (`armv8-2a`, `cortex-a55`) dan kedua `TARGET_DYNAMIC_64_32_{MEDIASERVER,DRMSERVER}`.
  - Pisahkan ABI aplikasi dari target native. Cek `build/make/core/{board_config,soong_config}.mk`, `build/soong/android/arch.go` (`DeviceSecondaryArch`) dan `build/soong/scripts/gen_build_prop.py` (`ZygoteForce64`). `abilist32` kosong tidak membuktikan linker ARM32 hilang. Referensi GitHub: `mt6781-devs/android_device_xiaomi_fleur`, `LineageOS/android_device_xiaomi_rosemary`.
  - Jangan beralih ke `core_64_bit.mk` tanpa mengecek urutan evaluasi: file itu membaca `ZYGOTE_FORCE_64` saat produk diproses, sebelum BoardConfig (`build/make/core/envsetup.mk`).

## Baterai — diagnosis dan kriteria uji (docs/020)
- **Bukti sebelum → sesudah:** `/sys/class/power_supply/battery/capacity`, `dumpsys android.hardware.health.IHealth/default`, `dumpsys battery` dan `dumpsys activity service com.android.systemui/.SystemUIService BatteryController` semuanya berubah `-1 → 100` setelah multilib + `fuelgauged`. `drivers/power/supply/mediatek/battery/mtk_battery_core.c` menginisialisasi `gm.ui_soc = -1` lalu memakai `daemon_ui_soc`. Status Charging → Full terlihat, discharge dan drain belum diuji.
- **Kalibrasi belum tuntas:** `fuelgauged_nvram` masih `running` >285 detik, `vendor.service.nvram_init` kosong. String `nvram_daemon` stock menunjukkan `Ready`, ketergantungan `vendor.connsys.driver.ready` dan fungsi restore. Verifikasi alur sebelum integrasi terpisah. Jangan menyetel properti siap secara manual atau menjalankan restore untuk menghilangkan gejala.
- **Sembilan file stock:** dua binary dan dua `*_init.rc`, `vendor/lib/{libfgauge_gm30,libmtk_drvb}.so`, `vendor/lib64/{libnvram,libnvram_sec,libcustom_nvram}.so`. `fuelgauged` ARM32 kelas core memuat `libfgauge_gm30.so` secara dinamis. `fuelgauged_nvram` ARM64 kelas main adalah oneshot; periksa exit status di log init sebelum menyimpulkan `stopped` itu gagal. `libbh_gm30.so` muncul sebagai string tetapi tidak ada di dump; cek log sebelum mencari pengganti.
- **Setelah boot:** cek `getprop ro.zygote`, kedua linker `/system/bin/linker{,64}`, `getprop init.svc.fuelgauged`, log `fuelgauge|CANNOT LINK|dlopen|avc: denied`, mount `nvdata`/`nvcfg` dan `ls -lZ /dev/MT_pmic_adc_cali /mnt/vendor/nvcfg/fg`. PMIC ditargetkan `0660 root:system`. Domain kedua daemon sudah disediakan `device/mediatek/sepolicy_vndr/basic/non_plat/`. Jangan reset data kalibrasi atau simulasi level baterai untuk memvalidasi fix.
- **Lulus uji perangkat:** level 0–100 konsisten dari kernel hingga UI, berubah seiring waktu, status charger mengikuti sambung/lepas, tanpa restart daemon. Catat hasil build dan hasil perangkat secara terpisah.

## Source of Truth & Proprietary Blobs
- **Firmware dump lokal:** `/home/rd/Projects/android/kernel/x670/Infinix-Note-12-X670-13-11`
- **Firmware dump server:** `/home/ikanbandengultra/Infinix-X670`
  - System: `Infinix/TSSI/FULL-64:13/TP1A.220624.014/240224V142:user/release-keys` (Android 13 / SDK 33)
  - Vendor: `Infinix/X670-GL/Infinix-X670:12/SP1A.210812.016/240224V150:user/release-keys` (Android 12 / SDK 31)
  - Preloader: `preloader_x670_h814.bin` (jangan pernah kembali ke `x6812`)
  - **Bootloader `lk.img`:** Stock `lk.img` (`sha256: afc5da73...`) sudah di-flash ke `lk_a` & `lk_b` perangkat dan di-update di server (backup lama: `/home/ikanbandengultra/Infinix-X670/lk.img.bak`). `fastbootd` sekarang asli **`unlocked: yes`** (tidak perlu lagi `bypass_lock_state` / spoof locked).
- **ATURAN KERAS:** **JANGAN pernah mengedit `vendor/infinix/X670` secara manual.** Selalu ubah `proprietary-files.txt` / `proprietary-firmware.txt` / `extract-files.py`, lalu regenerate dengan:
  ```bash
  ./extract-files.py /home/ikanbandengultra/Infinix-X670
  ```
- Setiap menambah/menghapus blob, cek `readelf -hld` rekursif per ABI (interpreter, `NEEDED`), juga `strings` untuk kandidat `dlopen`, path konfigurasi dan node. Bandingkan dengan dump stock serta init/ueventd. Sesudah regen periksa `compile_multilib`, `shared_libs`, `PRODUCT_PACKAGES`, salinan rc dan diff seluruh hasil terhadap backup. Verifikasi lagi di output build dan namespace linker perangkat.

## Temuan Teknis Penting (Hasil Uji Hardware & Audit Source)
- **Batas minimal 8 service `/vendor/bin/hw/` terbukti boot bersih:**
  1. `android.hardware.audio.service` — **WAJIB** (tanpa ini `audioserver` mati dan stuck di `bootanim`: `AS.AudioService: Audioserver died.`).
  2. `android.hardware.gatekeeper@1.0-service`
  3. `android.hardware.graphics.allocator@4.0-service-mediatek`
  4. `android.hardware.graphics.composer@2.3-service`
  5. `android.hardware.health-service.mediatek`
  6. `android.hardware.keymaster@4.1-service.trustonic`
  7. `android.hardware.memtrack-service.mediatek`
  8. `android.hardware.usb-service.mediatek-legacy` (source-built AIDL `IUsb` v3 di `aidl/usb/`, menggantikan prebuilt `usb@1.2-service-mediatekv2` + `libbase_shim`; memakai `extcon0/state` + `mt_usb/usb_role/mt_usb-role-switch/role`, bukan `/sys/class/typec/` yang tidak ada di MT6781).
- **USB Gadget (`init.mt6781.usb.rc`):** Dipangkas 922 → 102 baris. **Jangan** memakai syarat `vendor.usb.ffs.{mtp,ptp}.ready=1` di trigger `mtp`/`ptp` (property legacy MTK itu tidak diset di Android 15 sehingga `idProduct` nyangkut di mode sebelumnya). 4/4 mode terverifikasi end-to-end (`ptp 0e8d:200c`, `rndis 0e8d:2005`, `mtp 0e8d:201d`, `adb 0e8d:201c`). Untuk `dumpsys usb` / `UsbService`, `android.hardware.usb.{host,accessory}.xml` harus ada di `device.mk`.
- **Backlight / Panel AMOLED & Lights HAL:** `android.hardware.light-service.lineage` sudah masuk `PRODUCT_PACKAGES` (`device.mk`, docs/018). Tidak perlu entri `file_contexts`/`manifest.xml` tambahan: label `hal_light_default_exec` sudah ada di `device/lineage/sepolicy/common/vendor/file_contexts`, dan VINTF fragment AIDL `android.hardware.light` v2 (`ILights/default`) otomatis terpasang dari modul. Service rc Lineage melakukan `chown system system` `/sys/class/leds/lcd-backlight/{brightness,max_brightness}` saat `early-boot`; `lcd-backlight` sudah dikenali `kLedBacklightDevices` sehingga tidak butuh soong config `lineagelight`. Hardware note: menulis `/sys/class/leds/lcd-backlight/brightness` saat layar `OFF` tidak memicu `tianma_setbacklight_cmdq`; toggle `0 → 255` saat layar `ON` (`state ON`). `ro.hardware.egl=mali` (tanpa `libGLES_meow.so`/`libMEOW_*`/`egl.cfg`) terbukti merender lockscreen dengan `GLES: ARM, Mali-G57 MC2, OpenGL ES 3.2`.
- **Baseline grafis dan TEE:** Mali GPU, HWC/PQ/MMS dan Trustonic TEE masih memakai prebuilt. Penggantian `gralloc.default.so` berisiko karena ION/metadata MTK.
- **Shim:** `libprocessgroup_shim.so` untuk `hwcomposer.mt6781.so` dan `libbase_shim.so` untuk `libnvram.so` (`Trim` ABI lama, docs/020). Keduanya ditambahkan melalui `extract-files.py`.
- **Stock `vendor/etc/ueventd.rc`:** `rootdir/etc/ueventd.mt6781.rc` sudah dihapus; `vendor/etc/ueventd.rc` stock di-copy langsung lewat `proprietary-files.txt` tanpa `blob_fixup` (node hardware tak terpakai bersifat harmless). Stock Infinix X670 sendiri mengatur `/dev/mali0` via `chmod 666 /dev/mali0` di `init.mt6781.rc`, bukan di `ueventd.rc`.
- **MDP Overlay Permissions (`init.mt6781.rc`):** **WAJIB** mempertahankan `chmod 0640` + `chown system system` untuk `/dev/mtk_mdp` dan `/dev/mdp_sync` di `on post-fs`. Tanpa ini keduanya tetap `0600 root:root` → `hwcomposer` gagal `E MDP : DpSync: createFence error -1, 9, Bad file descriptor` → layer yang di-scale (seperti `Wallpaper BBQ wrapper`) tampil **blank** pada `Comp Type = DEVICE` walau ikon/status bar normal dan mode `CLIENT` normal. *(Sebelum menyalahkan kernel saat layer blank di HWC, cek `logcat -d | grep -E 'MDP|DpSync|hwcomposer'` dan uji `service call SurfaceFlinger 1008 i32 1`.)*
- **VINTF & `m bacon`:**
  - `configs/vintf/framework_compatibility_matrix.xml` **WAJIB** (mendeklarasikan `android.hardware.health` v3 & `android.hardware.usb` v3, `optional="true"`) selama `manifest.xml` memakai `target-level="6"` bersama HAL AIDL v3.
  - `AB_OTA_UPDATER := true` + `AB_OTA_PARTITIONS := boot product system system_ext vendor vbmeta vbmeta_system` (taruh **sebelum** `inherit-product vendor/infinix/X670/X670-vendor.mk`) **WAJIB** untuk `m bacon` (`delta_generator`).
  - `PRODUCT_OTA_ENFORCE_VINTF_KERNEL_REQUIREMENTS := false` diperlukan untuk custom kernel `4.19.325-cip121-st5+` (racing/Droidspaces: `DEBUG_LIST`/`PROFILING` off, `SYSVIPC`/`IP6_NF_NAT` on), walau `CONFIG_SONY_FF=y` & `CONFIG_TRACE_GPU_MEM=y` sudah aktif.
  - Setelah mengganti `device/infinix/X670-kernel/Image.gz`, hapus cache lama `out/target/product/X670/obj/PACKAGING/check_vintf_all_intermediates/kernel_configs.txt` dan `out/target/product/X670/kernel` agar `check_vintf_all` membaca config kernel baru.
- **Perilaku barebone yang diketahui:** App `Settings` langsung exit saat membuka dashboard (`ServiceNotFoundException: No service published for: wifi` di `DeviceNamePreferenceController`) karena Wi-Fi sengaja belum aktif.
- **`userdebug` ADB & `ro.debuggable` (crDroid 15):**
  - `build/soong/scripts/gen_build_prop.py:28-32` meng-hardcode `get_build_variant()` mengembalikan `"user"` untuk semua build non-`eng` (termasuk `userdebug`!). Akibatnya `ro.build.type=user`, `ro.adb.secure=1` (line 353), dan `ro.debuggable=0` (line 354 → 381) — bukan karena `PRODUCT_NOT_DEBUGGABLE_IN_USERDEBUG` (`False`).
  - `vendor/lineage/config/common.mk:33-38` mengevaluasi `WITH_ADB_INSECURE` langsung saat `inherit-product` (unset → `ro.adb.secure=1` kedua), tetapi meski diset `true`, `post_process_props` menolak konflik `ro.adb.secure=1` vs `0` (`error: found duplicate sysprop assignments`).
  - `PRODUCT_SYSTEM_DEFAULT_PROPERTIES` tidak dapat menimpa `ro.debuggable`/`ro.adb.secure` (`post_process_props` gagal), dan `PRODUCT_DEFAULT_PROPERTY_OVERRIDES` masuk ke `vendor/build.prop` (`gen_build_prop.py:572`, `sysprop.mk:253`) yang diload setelah `system`/`system_ext`.
  - `build/make/tools/post_process_props.py:35-42` otomatis menambahkan `adb` ke `persist.sys.usb.config` saat `ro.adb.secure=0`.
  - Di **runtime**, `system/core/init/property_service.cpp:1154-1190,1316-1320` (`SetSafetyNetProps()` saat `SPOOF_SAFETYNET` aktif dan bukan recovery) menimpa `ro.debuggable=0`, `ro.force.debuggable=0`, `ro.adb.secure=1`, `ro.secure=1`, dan `ro.build.type=user` — jadi edit offline `system/build.prop` hanya mengaktifkan auto-ADB (`persist.sys.usb.config=adb`), bukan `adb root`.
  - Opsi bersih di crDroid 15: patch `gen_build_prop.py` (+ `WITH_ADB_INSECURE=true`) dan matikan `SPOOF_SAFETYNET` bila butuh `adb root`, build `eng`, atau edit offline `system/build.prop` di `system.img` (+ root via KernelSU `CONFIG_KSU=y`).
- **Audio:** Blob audio MTK & seluruh `configs/audio/` **tidak dibutuhkan** untuk boot; AOSP `audio.primary.default` + `audio_policy_configuration_7_0.xml` + `primary_audio_policy_configuration_7_0.xml` + `audio_policy_volumes.xml` + `default_volume_tables.xml` sudah cukup. **`android.hardware.audio.effect@7.0-impl` (di `device.mk`) + `<hal>android.hardware.audio.effect` (di `manifest.xml`) WAJIB dipertahankan**, kalau tidak `audio.service` abort (`Could not register Audio Effect API`). Jika menyalin `.so` ini secara offline, sertakan juga `vendor/lib64/android.hardware.audio.effect@7.0-util.so`.
- **Trustonic Keymaster 4.1:** `BOOT_SECURITY_PATCH` & `VENDOR_SECURITY_PATCH` (`$(PLATFORM_SECURITY_PATCH)`) **WAJIB dipertahankan** di `BoardConfig.mk`. Jika dihapus, `ro.vendor.build.security_patch` menjadi kosong → Keymaster 4.1 gagal (`Invalid session handle`) → `keystore2` crash → decrypt FBE `/data` gagal → reboot ke recovery.
- **Display / PQ / MMS:** `hwcomposer.mt6781.so` memiliki `NEEDED` langsung ke `libpqparamparser.so` & `vendor.mediatek.hardware.pq@2.0..2.14.so` (serta closure transitif `libaal_mtk.so`, `pq@2.15.so`, `mms@1.0..1.5.so`). Interface `.hal` tidak tersedia di `hardware/mediatek/`/`vendor/mediatek/` crDroid 15 sehingga harus tetap prebuilt. **Daemon `vendor.mediatek.hardware.pq@2.2-service` tidak wajib** untuk boot (hanya menimbulkan spam log ringan `hwcomposer: [IPqDevice] Can't get PQ service`).
- **Recovery USB:** `rootdir/etc/init.recovery.usb.rc` (`setprop sys.usb.configfs 1`) **WAJIB dipertahankan** karena `bootable/recovery/etc/init.rc:13` menset default `sys.usb.configfs 0`.
- **Storage:** `emulated_storage.mk` **WAJIB dipertahankan** (mengatur `projid`, `casefold`, `sdcardfs=0` untuk F2FS `/data/media`).
- **Hapus service dari VINTF:** Jangan pernah menghapus entri `<hal>` dari `manifest.xml` tanpa menghapus binary + `.rc`-nya dari `vendor.img` — jika masih ada (contoh: `mtk_secure_element_hal_service`), proses akan gagal register 4× sebelum `boot_completed` dan menggagalkan boot.
- **SELinux contexts:** Setiap kali menghapus file `.te` di `sepolicy/vendor/`, bersihkan juga entri yang menggantung di `sepolicy/vendor/file_contexts` & `hwservice_contexts` (contoh sebelumnya: `trancamserver_exec`). **Sebelum menambah `file_contexts` untuk HAL Lineage**, cek dulu `device/lineage/sepolicy/common/vendor/file_contexts` — binary seperti `light-service.lineage`, camera provider, fingerprint, health, IR, LiveDisplay sudah dilabel di sana; entri duplikat (walau beda spasi) menggagalkan build dengan `Multiple same specifications for ...`.
- **GPU:** Pertahankan `chmod 0666 /dev/mali0` di `on post-fs`. Regen stock menghilangkan baris tambahan `/dev/mali0` dari ueventd lama. Cek `ls -lZ /dev/mali0` dan log `uku_open` saat validasi boot.
- **Struktur ramping saat ini:**
  - `configs/` hanya berisi: `props/vendor.prop`, `vintf/manifest.xml`, `vintf/framework_compatibility_matrix.xml` (`props/system.prop` sudah dihapus).
  - Dihapus permanen: `overlay/`, `vndk/`, `vendorsetup.sh`, `vendor_logtag.mk`, `Android.mk`, `upload-release.sh`, `configs/{audio,media,wifi,keylayout,kernel,hals.conf,powerhint.json,thermal_info_config.json,public.libraries.txt,props/system.prop}`, `rootdir/etc/ueventd.mt6781.rc`, `rootdir/etc/init/hw/init.{connectivity,modem,sensor_1_0,mt6781.power,project}.rc`, `libbase_shim`, `egl.cfg`, `libGLES_meow.so`/`libMEOW_*`, `vulkan.mali.so`, 13 file non-inti `mcRegistry/*`, dan sepolicy mati (`409a043`, `50ac0b9`).

## Kernel & Modules
- Prebuilt kernel & DTB berada di `device/infinix/X670-kernel/` (`Image.gz`, `dtb/`, `modules/`). Custom kernel `4.19.325-cip121-st5+` (`/home/rd/Projects/android/kernel/x670/out/arch/arm64/boot/Image.gz`) sudah terverifikasi boot bersih (`BOOT_OK=1`, `Enforcing`, 0 crash); gunakan `rsync -azP --inplace` (jangan `scp`) saat upload ke server.
- `TARGET_KERNEL_SOURCE := device/common/kernel-headers` (di-clone di server dari `ardiandideyashidiq/android_device_common_kernel-headers`).
- Modul runtime Android (`16 *.ko` + `modules.load`) dipasang via `BOARD_VENDOR_KERNEL_MODULES` dari `device/infinix/X670-kernel/modules/` (hanya masuk ke `vendor/lib/modules/`, bukan `boot.img`/recovery).
- `BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES` sudah dihapus — jangan ditambahkan kembali.

## Verifikasi Tanpa Build Soong (Checklist G1–G5, diadaptasi dari X6812B)

Sebelum meminta/menjalankan build setelah mengubah `proprietary-files.txt`, `extract-files.py`, `device.mk`, `configs/vintf/*`, atau `vendor/infinix/X670/Android.bp`, jalankan semua gate G1–G5 — bukan hanya gate yang terakhir gagal. Error Soong muncul berurutan (duplicate install → name collision → ELF → VINTF).

| # | Gate | Error yang ditangkap | Pesan build |
|:--|:--|:--|:--|
| G1 | Extract sudah jalan & idempoten | Manifest basi / tidak sinkron | `<lib>.so does not exist` |
| G2 | Kepemilikan artefak tunggal | Dua modul menulis ke path yang sama | `overriding commands for target` |
| G3 | Tidak ada tabrakan nama modul | Blob memakai nama modul AOSP/compat | `already defined by ...` |
| G4 | Dependensi ELF & SONAME | Simbol hilang / `DT_NEEDED` tidak dideklarasikan | `Unresolved symbol` / `not specified in shared_libs` |
| G5 | Paritas VINTF manifest & matrix | HAL hilang dari matrix atau ganda | `INCOMPATIBLE` / duplicate `FqInstance` |

Catatan alat host di `$ANDROID_ROOT` (`/home/ikanbandengultra/crdroid`):
- Tersedia di `out/host/linux-x86/bin/`: `checkpolicy`, `check_elf_file`, `checkfc`, `host_init_verifier`, `checkvintf`, `assemble_vintf`, `check_prop_prefix`, `xmllint`, `aapt2`.
- Tersedia di `prebuilts/build-tools/linux-x86/bin/`: `bpfmt`, `soong_zip`.
- Untuk membaca kegagalan terakhir dari `out/error.log` (selalu bandingkan mtime dulu), ekstrak baris `Command:` dengan Python:
  ```bash
  python3 - <<'PY'
  import re
  log = open('out/error.log').read()
  m = re.search(r'^Command: /bin/bash -c "(.*)"\s*$', log, re.M)
  print(' '.join(m.group(1).split()) if m else 'no bash-wrapped Command: line')
  PY
  ```
- Bedakan tahap gagal Soong:
  - `analyzing Android.bp files and generating ninja` → error Blueprint/modul/AIDL.
  - `writing legacy Make module rules` / `overriding commands for target` → dua modul menginstal ke path tujuan yang sama (cek `out/soong/installs-lineage_X670.mk`).
- **Trik `proprietary-files.txt`:**
  - Awalan `-` **bukan** exclude — `extract_utils` menganggapnya `is_package = True` (menambah ke `PRODUCT_PACKAGES`). Hapus baris untuk membuang blob.
  - `;MODULE=<nama>-mediatek` mengganti nama modul sambil mempertahankan `stem:` (path instalasi tetap).
  - `;FIX_SONAME` mengubah `DT_SONAME` agar cocok dengan nama file hasil rename (contoh: `vendor/lib64/libalsautils.so:vendor/lib64/libalsautils-v31.so;FIX_SONAME`).
  - `;DISABLE_CHECKELF` hanya per-blob untuk mismatch `DT_SONAME` yang tidak bisa diubah dari DT (jangan pernah mengembalikan `BUILD_BROKEN_PREBUILT_ELF_FILES`).
  - `;MAKE_COPY_RULE_ONLY` menyalin file tanpa membuat modul Soong.

### G1. Extract benar-benar jalan dan idempoten
```bash
cd /home/ikanbandengultra/crdroid
ls -la --time-style=+%T vendor/infinix/X670/Android.bp device/infinix/X670/proprietary-files.txt
md5sum vendor/infinix/X670/Android.bp vendor/infinix/X670/X670-vendor.mk > /tmp/x670_h
(cd device/infinix/X670 && ./extract-files.py ~/Infinix-X670 >/dev/null 2>&1)
md5sum -c /tmp/x670_h && rm -f /tmp/x670_h
```

### G2. Kepemilikan artefak tunggal (satu sumber per tujuan)
Cek `PRODUCT_COPY_FILES` di `X670-vendor.mk`/`device.mk`/`lineage_X670.mk`, plus `prebuilt_etc_xml`, `install_symlink`, `cc_prebuilt_binary` di `vendor/infinix/X670/Android.bp`. Harus **0 konflik**:
```bash
python3 - <<'PY'
import re, os
DEV='device/infinix/X670'; VND='vendor/infinix/X670'
t={}
def add(d,s): t.setdefault(d,[]).append(s)
for mk in [f'{VND}/X670-vendor.mk', f'{DEV}/device.mk', f'{DEV}/lineage_X670.mk']:
    if not os.path.exists(mk): continue
    txt=open(mk,errors='replace').read().replace('\\\n',' ')
    for src,dst in re.findall(r'([^\s:]+):\$\(TARGET_COPY_OUT_VENDOR\)(/[^\s]+)', txt):
        add('vendor'+dst, f'COPY:{os.path.basename(src)}')
bp=open(f'{VND}/Android.bp',errors='replace').read()
for kind,pat in [('prebuilt_etc_xml',r'prebuilt_etc_xml \{(.*?)\n\}'),
                 ('install_symlink',r'install_symlink \{(.*?)\n\}'),
                 ('cc_prebuilt_binary',r'cc_prebuilt_binary \{(.*?)\n\}')]:
    for m in re.finditer(pat, bp, re.S):
        b=m.group(1); nm=re.search(r'name:\s*"([^"]+)"',b); nm=nm.group(1) if nm else '?'
        if kind=='prebuilt_etc_xml':
            sub=re.search(r'sub_dir:\s*"([^"]+)"',b); fn=re.search(r'src:\s*"([^"]+)"',b)
            if sub and fn: add('vendor/'+sub.group(1)+'/'+os.path.basename(fn.group(1)), f'ETC_XML:{nm}')
        elif kind=='install_symlink':
            loc=re.search(r'installed_location:\s*"([^"]+)"',b)
            if loc: add('vendor/'+loc.group(1).lstrip('/'), f'SYMLINK:{nm}')
        else:
            st=re.search(r'stem:\s*"([^"]+)"',b)
            if st: add('vendor/bin/hw/'+st.group(1), f'PREBUILT:{nm}')
bad=[(d,s) for d,s in t.items() if len(s)>1]
print(f'conflicts: {len(bad)}')
for d,s in bad:
    print(' ',d); [print('    <-',x) for x in s]
PY
```

### G3. Tidak ada tabrakan nama modul dengan AOSP/compat
Cek nama modul `vendor/infinix/X670/Android.bp` dan `Android.bp` lokal terhadap `hardware/lineage/compat/Android.bp` serta definisi `name: "<mod>"` di `system/`, `frameworks/`, `hardware/`. Jika bentrok, rename dengan `;FIX_SONAME` (jika DT_SONAME perlu ikut berubah + `.replace_needed`) atau `;MODULE=<nama>-mediatek` (jika path file tetap).

### G4. Dependensi ELF & audit SONAME
- Bandingkan `DT_NEEDED` di `vendor/infinix/X670/proprietary/vendor/lib64/*.so` terhadap `shared_libs` di `vendor/infinix/X670/Android.bp` dan `out/soong/installs-lineage_X670.mk`.
- Audit `DT_SONAME != filename`:
  ```bash
  python3 - <<'PY'
  import os, glob, subprocess
  for f in glob.glob('vendor/infinix/X670/proprietary/vendor/**/*.so', recursive=True):
      out = subprocess.run(['readelf', '-d', f], capture_output=True, text=True).stdout
      for line in out.splitlines():
          if 'SONAME' in line:
              soname = line.split('[')[1].split(']')[0]
              if soname != os.path.basename(f):
                  print(f'SONAME mismatch: {os.path.basename(f)} (SONAME: {soname}) in {f}')
  PY
  ```
- Untuk `Unresolved symbol:`, bandingkan `llvm-nm -D --defined-only` vs `--undefined-only`.

### G5. Validasi VINTF, init `.rc`, dan XML
```bash
# Init scripts (skip ueventd*.rc)
PASSWD="system/core/libcutils/include/private/android_filesystem_config.h"
for rc in device/infinix/X670/rootdir/etc/init/hw/*.rc; do
  [ -f "$rc" ] && out/host/linux-x86/bin/host_init_verifier -p "$PASSWD" "$rc"
done

# XML well-formed
out/host/linux-x86/bin/xmllint --noout \
  device/infinix/X670/configs/vintf/manifest.xml \
  device/infinix/X670/configs/vintf/framework_compatibility_matrix.xml

# VINTF duplicate + compatibility check
out/host/linux-x86/bin/checkvintf --check-one \
  --dirmap /vendor:out/target/product/X670/vendor \
  --dirmap /apex:out/target/product/X670/obj/PACKAGING/check_vintf_all_intermediates/apex \
  --property ro.boot.product.vendor.sku=
out/host/linux-x86/bin/checkvintf --check-compat \
  --dirmap /system:out/target/product/X670/system \
  --dirmap /vendor:out/target/product/X670/vendor \
  --dirmap /odm:out/target/product/X670/vendor/odm \
  --dirmap /product:out/target/product/X670/product \
  --dirmap /system_ext:out/target/product/X670/system_ext \
  --dirmap /apex:out/target/product/X670/obj/PACKAGING/check_vintf_all_intermediates/apex \
  --property ro.product.first_api_level=31 \
  --property ro.boot.product.hardware.sku= --property ro.boot.product.vendor.sku=
```
*(Bila matriks diubah, re-stage `compatibility_matrix.device.xml` dengan `assemble_vintf` terlebih dahulu sebelum mempercayai hasil `checkvintf`.)*

## Remote Build Server Workflow
- **MCP lokal:** `/home/rd/Projects/ai/aosp/android-rom-mcp/.venv/bin/android-rom-mcp`. Jika sesi lama belum menampilkan tool baru, sambungkan ulang atau gunakan klien stdio pada entry point itu. `ROM_MCP_RELOAD=1` memuat perubahan implementasi sinkron tertentu; perubahan skema perlu reconnect. Jalankan sebagai `rd`, `ROM_MCP_ADB=1` memakai key pengguna. Jangan cetak key atau serial.
- **Hemat konteks dan bandwidth:** gunakan `adb_rom_probe` (`boot`, `battery`, `sensors`) dan `adb_logcat(subsystem=...)` lalu `logcat_close`. `elf_dependency_tree` memisahkan `wrong_abi`, `missing` dan `dlopen_candidates`; `patch_resolve_elf` hanya membuat draf bila bukti cocok. Untuk build gunakan `rom_sync_input`, `rom_build`, `rom_fetch` dengan profil tepercaya sesuai `docs/setup.md` di repo MCP. Simpan log penuh di server, tampilkan error pertama dan bukti verifikasi singkat.
- **Deploy:** hanya untuk sesi yang diizinkan, set `ROM_MCP_DEPLOY=X670`. Gunakan `adb_vendor_push` untuk file baru di overlay atau bind file lama jika linker, VINTF, init dan policy sudah cocok. Perubahan runtime APEX perlu image. Verifikasi `device_backup_logical` dan SHA-256 sebelum `device_fastbootd`; cocokkan produk, slot, userspace, unlocked dan snapshot. Tanpa sideload, wipe, atau pindah slot. Jangan reboot setelah flash parsial.
- **SSH:** `ssh ikanbandengultra@kitkat.serverhive.in -p 5156`
- **ROM root:** `/home/ikanbandengultra/crdroid/`
- **Aturan build:**
  - Server dapat memiliki perubahan lokal. Bandingkan checksum input lokal/server, simpan backup di luar ROM root dan sinkronkan hanya file yang diperlukan. Perubahan ABI memerlukan `m installclean` lalu `m bacon`. Periksa log pertama yang gagal, waktu pembuatan zip dan isi `out/target/product/X670/` sebelum menyatakan build berhasil.
  - Lunch combo yang valid di tree ini: `source build/envsetup.sh && lunch lineage_X670-bp1a-userdebug` (format 3 bagian `<product>-<release>-<variant>`; `lineage_X670-userdebug` ditolak). Jangan pipe `lunch` agar `TARGET_RELEASE=bp1a` tidak hilang.
  - **Iterasi kilat (12× lebih cepat dari `m`):** saat `out/combined-lineage_X670.ninja` sudah ada dan tidak ada perubahan `.bp`/`.mk`, build target individual langsung dengan `prebuilts/build-tools/linux-x86/bin/ninja -f out/combined-lineage_X670.ninja <path>` (contoh: 689 target GNSS + AIDL Codec2 + AIDL Vibrator + `radio@1.2.so` selesai dalam **31 detik** tanpa `soong_ui`/`ckati`).
  - Gunakan **`m installclean`** (JANGAN full clean build kecuali diminta eksplisit).
  - Selalu gunakan **`set -eo pipefail`** agar kegagalan `ninja` tidak tertutup oleh `tee`.
  - Jika build sebelumnya terputus/cancel dan muncul timeout `out/.lock`, cek proses `soong_ui`/`ninja` milik `ikanbandengultra` yang masih nyangkut sebelum rebuild.
  - Build hanya partisi yang berubah untuk iterasi cepat:
    - `vendor.prop`, `manifest.xml`, `init/*.rc`, `ueventd`, `sepolicy/vendor/`, `BOARD_VENDOR_KERNEL_MODULES` → `m vendorimage`
    - `system.prop`, `sepolicy/public/` → `m systemimage`
    - `sepolicy/private/` → `m systemextimage`
    - `fstab.mt6781`, `init.recovery.usb.rc`, kernel/DTB → `m bootimage` (`BOARD_USES_RECOVERY_AS_BOOT := true`)
    - Lintas partisi / rilis OTA zip → `m bacon`
  - Gunakan `git am --3way` hanya pada tree bersih dengan basis sesuai. Untuk tree dirty gunakan `rsync -azR -e 'ssh -p 5156' BoardConfig.mk rootdir/etc/init/hw/init.mt6781.rc ikanbandengultra@kitkat.serverhive.in:crdroid/device/infinix/X670/`. Hindari `--delete`.

## Eksperimen Minimization (Hemat Bandwidth)
- Cek format image aktual dahulu. Pada X670 dengan shell root KernelSU dan OverlayFS `/vendor` sudah terpasang, `mount -o remount,rw /vendor` pernah berhasil: overlay menjadi `rw`, EROFS tetap `ro`. Cek `/proc/mounts` dan `/mnt/scratch/overlay/vendor/upper` karena override dapat menutupi hasil flash. Persistensi belum diuji. Remount atau flash hanya dengan izin.
- Gunakan image baseline lokal di `/home/rd/Projects/android/custom-rom/x670/imgs/` (`vendor.img`, `system_ext.img`, `product.img`).
- **Utamakan edit offline** dibanding rebuild berulang di server bila hanya mengubah file/config/blob yang sudah ada.
- **Image ext4 lama:** edit salinan dengan `sudo mount -o loop,rw`, pertahankan label `security.selinux`, lalu `umount`. Jangan gunakan prosedur ext4 untuk EROFS.
- **Monitoring boot (fail-fast & anti-bloat):** Saat menunggu boot via ADB, langsung cek `logcat -d -b crash` dan hentikan loop segera jika ada crash (jangan menunggu timeout 2 menit). Selalu filter `logcat` (contoh: `grep -E "Cmdline:|Abort message:"` dan `grep -vE "IPqDevice|IVirtualHal"`).
- **`vendor.img` (`erofs`, image lama):** **JANGAN** extract/repack sebagai user non-root dengan `--all-root` (merusak `gid=2000` di `/vendor/bin/hw` dan menghilangkan xattr `security.selinux` pada direktori). Gunakan **`sudo mount -o loop,ro vendor.img /mnt/v && sudo cp -a /mnt/v <work>`**, hapus `.rc`/binary/XML manifest terkait, lalu repack quiet dengan **`sudo mkfs.erofs -zlz4 <img_baru> <work> >/dev/null 2>&1`** (verifikasi dengan `dump.erofs --path=/bin/hw`).
- Flash via `fastbootd` (`fastboot flash vendor <img_baru>`). Jika HP bootloop, pakai `/home/rd/.local/bin/force-fastboot` untuk kembali ke bootloader.
- **`system_ext.img` / `product.img` (`ext4`):** konversi `simg2img` bila sparse, `mount -o loop,rw`, edit/hapus, lalu `umount` dan flash.
- Jika perlu download ulang image dari server, gunakan `rsync -azP --inplace` (simpan image sebelumnya untuk delta transfer).

## Pencarian & Verifikasi di Source AOSP/crDroid
- **WAJIB cari referensi device tree lain via GitHub MCP dulu** sebelum membaca source AOSP/crDroid atau menulis implementasi/konfigurasi baru: `search_code` lalu `get_file_contents` (contoh: pola `android.hardware.light-service.lineage` dan `androidboot.selinux=permissive` di `BoardConfig.mk` device lain).
- **JANGAN mengintip history X670** (`git log -p`/`git show` commit lama) sebagai referensi implementasi awal rewrite — patokan adalah device tree lain + source AOSP/crDroid saat ini.
- Setelah dapat pola dari device tree lain, verifikasi di source tree server (`hardware/lineage`, `device/lineage/sepolicy`, `system/sepolicy`, `build/make`) sebelum menyalin; jangan salin mentah tanpa cek.
- **Hindari broad search** di root AOSP (jutaan file). Selalu lakukan **targeted search** ke direktori spesifik (`hardware/lineage/compat/`, `hardware/mediatek/`, `vendor/infinix/X670/`, `vendor/lineage/config/`, `build/make/core/`, `bootable/recovery/etc/init.rc`).
- **DILARANG mengandalkan memori/asumsi AOSP standar** — selalu verifikasi flag, property, dan default value langsung di source atau hasil build (`out/target/product/X670/system/build.prop`, `vendor/lineage/config/common.mk`, `build/soong/scripts/gen_build_prop.py`).
- **SELinux permissive (saat ini):** `BoardConfig.mk` menambahkan `androidboot.selinux=permissive` di `BOARD_KERNEL_CMDLINE` (sudah boot verified: `getenforce` = `Permissive`). Untuk `setenforce` runtime, kernel tetap butuh `CONFIG_SECURITY_SELINUX_DEVELOP=y` & `CONFIG_SECURITY_SELINUX_BOOTPARAM=y`.

## Konvensi Perubahan & Dokumentasi
- **Satu perubahan logis = satu commit.**
- Dokumentasikan setiap keputusan arsitektur/konfigurasi besar di `docs/` dengan format **5W+1H** dan perbarui tabel di `docs/README.md`.
- Catatan khusus: `0001-libfs_avb` (fenrir) masih ter-apply di `system/core` server walau `patches/` & `vendorsetup.sh` sudah dihapus dari DT. Jika `system/core` di-sync ulang dan masih memakai LK fenrir, terapkan ulang patch tersebut secara manual.
- Saat menjalankan `python3 -m py_compile extract-files.py`, pastikan `__pycache__/extract-files.cpython-314.pyc` yang ter-track tidak ikut berubah/kotor.
