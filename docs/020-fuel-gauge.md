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

Setelah flash, cek linker dan library ARM32, status daemon, log linker dan AVC.
Bandingkan `/sys/class/power_supply/battery/capacity` dengan `dumpsys battery`
saat charger terpasang dan dilepas. Pastikan keduanya berubah konsisten di
rentang 0–100. Helper oneshot boleh berhenti setelah sukses.
