# 020 — Fuel gauge MTK

- **Apa:** Pulihkan persentase baterai dari fuel gauge stock X670.
- **Siapa:** `fuelgauged` (ARM32, kelas core) dan `fuelgauged_nvram`
  (ARM64, kelas main, oneshot) berjalan sebagai `system`.
- **Kapan:** Init menjalankan kedua kelas setelah `post-fs-data` pada boot normal.
- **Di mana:** Daftar blob di `proprietary-files.txt`; akses PMIC dan data
  kalibrasi di `rootdir/etc/init/hw/init.mt6781.rc`.
- **Mengapa:** ADB menunjukkan kapasitas `-1` dari kernel sampai SystemUI.
- **Bagaimana:** Sertakan kedua binary dan berkas init stock. `fuelgauged`
  memuat `libfgauge_gm30.so` yang membutuhkan `libmtk_drvb.so`. Helper memakai
  `libnvram.so`, `libnvram_sec.so` dan `libcustom_nvram.so`. Referensi
  `libbh_gm30.so` ada di library gauge, tetapi file tidak ada di dump stock.
  Batasi `/dev/MT_pmic_adc_cali` ke `root:system` mode `0660`.

Build pertama gagal di `check_elf_files` karena `libnvram.so` mengimpor
`android::base::Trim(const std::string&)`. Tambahkan `libbase_shim.so` lewat
extract-utils. `hardware/lineage/compat/libbase/strings.cpp` menyediakan
overload itu dan meneruskan ke `Trim(std::string_view)`. Pertahankan cek ELF.

Build `64f9352`: `m systemimage vendorimage systemextimage productimage`
berhasil setelah regen. Sembilan file stock dan shim ada di staging vendor.
`readelf` membuktikan `DT_NEEDED` baru dan ekspor `Trim` pada shim ARM64.

Uji slot A, 25 Desember 2026: fastbootd `is-userspace=yes`, `unlocked=yes`,
snapshot `none`. Flash `system`, `vendor`, `system_ext`, `product` setelah
SHA-256 cocok. `sys.boot_completed=1`, `zygote64`, linker ARM32 tersedia,
`fuelgauged` berjalan. Kernel, HAL, framework dan UI sama-sama 100% (sebelum:
-1), charge counter 5.000.000 µAh, status Charging lalu Full. `fuelgauged_nvram`
masih berjalan setelah 152 detik; `vendor.service.nvram_init` kosong. Binary
mereferensikan properti ini. Belum terbukti kalibrasi selesai. Jangan memalsukan
status siap atau mereset NVRAM.

USB awalnya MTP saja (`0e8d:2008`). Hash ketiga rc USB/init system dan rc USB
vendor identik dengan backup. Image baru tidak membawa `persist.sys.usb.config=adb`
yang ada pada image edit lama. Setelah ADB kembali, nilai `adb` ditemukan di
`/data/property/persistent_properties`, dengan `ro.adb.secure=1`, `ro.debuggable=0`.
Tidak perlu menonaktifkan autentikasi. Uji persistensi pada reboot berikutnya.

Sisa pengujian:
Bandingkan `/sys/class/power_supply/battery/capacity` dengan `dumpsys battery`
saat charger terpasang dan dilepas. Pastikan keduanya berubah konsisten di
rentang 0–100. Helper oneshot boleh berhenti setelah sukses.
