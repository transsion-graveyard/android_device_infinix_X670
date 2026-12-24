# 019 — Runtime ARM32 dengan Zygote 64-bit

- **Apa:** Build native arm64 + arm dengan satu Zygote 64-bit.
- **Siapa:** Daemon vendor ELF32 seperti `fuelgauged` stock X670.
- **Kapan:** Saat memulihkan indikator baterai setelah tahap barebone.
- **Di mana:** `BoardConfig.mk` dan `lineage_X670.mk` untuk crDroid 15.
- **Mengapa:** Kernel melaporkan kapasitas `-1` dan perangkat hanya memiliki linker 64-bit.
- **Bagaimana:** Ikuti pola [Fleur](https://github.com/mt6781-devs/android_device_xiaomi_fleur).
  `core_64_bit_only.mk` memilih `zygote64` dan menonaktifkan aplikasi 32-bit.
  `BoardConfig.mk` menetapkan `ZYGOTE_FORCE_64 := true`, target ARM32
  (`armv8-2a`, `cortex-a55`) dan kedua varian mediaserver/drmserver.

Build `64f9352` menghasilkan `ro.zygote=zygote64`, ABI vendor `arm64-v8a`
dan symlink `system/bin/linker` ke `/apex/com.android.runtime/bin/linker`.
Uji runtime tetap perlu memastikan linker di dalam APEX dapat memuat ELF32.
