# 021 — Validasi fitur X670

**Apa dan mengapa:** ukur pemulihan fungsi X670 terhadap
[LineageOS Device Support Requirements](https://github.com/LineageOS/charter/blob/main/device-support-requirements.md).
**Siapa dan di mana:** pengelola X670, perangkat fisik crDroid 15 slot A.
**Kapan:** diperbarui 25 Desember 2026. **Bagaimana:** simpan bukti per lapisan,
uji fungsi dan regresi, satu commit per subsistem. Deklarasi `pm list features`
saja tidak cukup.

| Area | Status saat ini | Bukti & tindak lanjut |
|---|---|---|
| Boot, Display, Lights | OK | `boot_completed=1`, Mali-G57 MC2, `android.hardware.light-service.lineage`, MDP overlay permissions |
| USB | OK | Source AIDL `IUsb` v3 (`android.hardware.usb-service.mediatek-legacy`), 4/4 mode (PTP/RNDIS/MTP/ADB) |
| Baterai | OK (discharge belum diuji) | Multilib + `fuelgauged`, kernel/HAL/framework/UI = `100`, `vendor.service.nvram_init=Ready` |
| Sensor | Parsial | 13 sensor terdaftar; `ACCELEROMETER` (`mxc4005xc`) valid live (`0.34, 1.11, 9.77`), `MAGNETOMETER` (`mmc5603_x670`) valid, `LIGHT` (`stk33562_l`) valid. `GYROSCOPE` (`MTK`) `ts=0` (kernel hanya mengaktifkan `CONFIG_MTK_GYROHUB=y`, tanpa driver chip gyro fisik; `mxc4005xc` adalah 3-axis accel). Proximity (`stk33562_p`) perlu stimulus fisik |
| Wi-Fi | Parsial (scan OK) | Source `android.hardware.wifi-service`/`wpa_supplicant`/`hostapd` + `libwifi-hal-mtk.so`; scan menemukan jaringan. WPA/hotspot belum diuji |
| Bluetooth | OK (toggle OK) | Source AIDL `android.hardware.bluetooth-service.mediatek` + upstream `011c4155` (`LinkToDeath`); `ON -> OFF -> ON` tanpa crash. Scan/pairing/audio BT nyata belum diuji |
| Audio | OK (64-bit, speaker nyata belum) | `run_64bit=true`, `audio.primary.mt6781.so` + `libalsautils-v31.so;FIX_SONAME` (tanpa patch source), `IBluetoothAudioProviderFactory/default` `found`, volume `[0..25]` (7/25), `audio.bluetooth.default`/`audio.r_submix.default` termuat |
| Fingerprint | OK (register `DM,FC Y`, CHIP `0x7312`; enroll/unlock fisik belum diuji) | Source `android.hardware.biometrics.fingerprint@2.1-service` + `fpsensor_fingerprint.default.so` + TA `85fbf4cc`; setelah restart pasca-boot: `TCI_FP_CMD_INIT` OK, `CHIP HARDWARE_ID : 0x7312`, `CAL_DATA_INIT_DONE : 1`, `uinput-fpsensor` (`/dev/input/event6`), `IBiometricsFingerprint/default` `DM,FC Y` (`4628`) |
| GNSS/GPS | Service OK (fix luar ruangan belum) | `vendor.gnss-default`, `mnld`, `agpsd` running; `android.hardware.gnss.IGnss/default` `found` + `android.hardware.gnss@2.1::IGnss/default` `DM,FC Y` (`gnss-mtk.xml` + `gnss@2.1-service.xml`, `libDR`, `libmnl`) |
| Codec2 (video HW) | Service OK (uji decode/encode nyata belum) | Source `android.hardware.media.c2-mtk-service` running (setelah 2 seccomp policy); `android.hardware.media.c2@{1.0,1.1,1.2}::IComponentStore/default` `DM,FC Y` |
| Vibrator | OK (getar fisik belum dikonfirmasi) | Source AIDL `android.hardware.vibrator-service.mediatek` running; `android.hardware.vibrator.IVibrator/default` `found`; `VibratorManagerService` aktif |
| RIL/Telephony | OK (dual SIM `IN_SERVICE` LTE+GSM; call/data/112 nyata belum diuji) | `vendor.gsm0710muxd` & `vendor.ril-daemon-mtk` auto-start bersih; `/dev/radio/ptty*` + `atci{1,2}` aktif; `radio@1.6::IRadio/slot{1,2}` & `radio.config@1.3` `DM,FC Y`; `Service phone: found`; baseband `MOLY.LR13.R2.MP.V97.6.P21`; `gsm.sim.state=[LOADED,LOADED]`; SIM1 `by.U` `IN_SERVICE` LTE (`level=3`), SIM2 `Telkomsel` `IN_SERVICE` GSM (`level=4`); crash buffer kosong |
| Camera | Parsial (commit `d56eca7`, `e6db9dc`) | Aperture dibuka tanpa crash (`logcat -b crash` kosong), 2 sensor probe OK (`s5kjn1` `0x38e1` Back, `hi1631q` `0x1631` Front), `mtkpower@1.2-service.stub` `DM Y`, `vendor.trancamserver@1.0` `DM Y` (`TranStream_Plugin` termuat), 14 props `bufnum`, `libutils-v32.so` pada 5 file camera, `libaaa_ltm{,x}.so` + 40 tuning libs. Sisa: kedua kamera terima `P1_SOF` (14–16 fps) tapi `CAMA Lost p1 done` / `ISP_WaitIrq` timeout menunggu `P1_DONE` (`0x10000`) |
| SD card & exFAT | Kernel OK | `/dev/block/mmcblk0p1` dan `exfat` ada di `/proc/filesystems`; mount fisik belum diuji |
| NFC / IR | Tidak ada di SKU | Tidak ditemukan binary/manifest/HAL di dump stock X670 |
| SELinux & rilis | Belum | `getenforce=Permissive` (AVC saat ini: `10 file`, `4 dir`, `1 binder`). KernelSU/prebuilt kernel/Verity/OTA/dokumentasi masih harus diaudit sebelum rilis |
