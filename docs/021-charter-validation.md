# 021 — Validasi fitur X670

**Apa dan mengapa:** ukur pemulihan fungsi X670 terhadap
[LineageOS Device Support Requirements](https://github.com/LineageOS/charter/blob/main/device-support-requirements.md).
**Siapa dan di mana:** pengelola X670, perangkat fisik crDroid 15 slot A.
**Kapan:** baseline 25 Desember 2026 sebelum flash multilib; ulangi sesudah
setiap perubahan. **Bagaimana:** simpan bukti per lapisan, uji fungsi dan
regresi, lalu perbarui status. Deklarasi `pm list features` saja tidak cukup.

| Area | Bukti awal | Uji berikutnya |
|---|---|---|
| Baterai | `adb_rom_probe`: kernel, HAL, framework, UI = -1 | Bandingkan level dan perubahan arus, lalu ukur drain idle |
| Sensor | `dumpsys sensorservice`: `No Sensors on the device`, `devInitCheck : -19`; `m_acc_misc`, `m_gyro_misc`, `m_als_misc`, `m_ps_misc` ada dengan mode `0600 root:root` | Verifikasi daftar dan sampel aktual akselerometer, gyro, proximity, cahaya, kompas serta sensor stock lain |
| Kamera/video | `dumpsys media.camera`: 0 kamera, meski PM mendeklarasikan kamera | Buka tiap kamera, foto dan rekam beserta audio |
| Wi-Fi, telepon, sidik jari | `service check`: `wifi`, `phone`, `fingerprint` tidak ditemukan | Cek HAL, sambungan dan operasi fisik masing-masing |
| Bluetooth, GNSS | Bluetooth OFF; service `location` ada | Pairing, audio, transfer, fix GNSS luar ruangan |
| Layar, USB | GLES Mali-G57 MC2; ADB dan transfer dua arah berhasil | Ulangi uji panel, komposisi, kecerahan, MTP, host dan aksesori |
| Audio, codec | Konfigurasi audio default untuk boot | Playback, rekam, rute, panggilan, codec perangkat keras |
| Enkripsi dan keamanan | `ro.crypto.state=encrypted`, `ro.crypto.type=file`, `getenforce=Permissive` | Cek hardware-backed keys, unlock dan reboot, selesaikan AVC sebelum Enforcing |
| NFC, IR, SD, aksesori | `nfc` dan `consumer_ir` tidak ditemukan | Tentukan keberadaan dari SKU dan stock, lalu uji fitur yang berlaku termasuk exFAT |
| Software dan rilis | `ro.build.type=user` pada build investigasi; masih ada KernelSU | Audit persyaratan kernel, build type, root, Binder, verity, FRP, integritas, CVE, firmware, vendor, recovery, OTA, lisensi, dokumentasi dan stabilitas secara terpisah |

Untuk sensor, audit awal `elf_dependency_tree` menemukan `sensors.mt6781.so`
beserta `libhwm`, `libfile_op`, `libksensor`, `libaedv`, interface NVRAM
dan kandidat dinamis `libsensor_custom.so` yang memang ada di dump. Cek
`vendor/etc/init/hw/init.sensor_1_0.rc` stock sebelum memberi izin. Hindari
mengaktifkan seluruh layanan vendor sekaligus.
