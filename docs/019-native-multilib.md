# 019 — Runtime ARM32 dengan Zygote 64-bit

- **Apa:** Build native arm64 + arm dengan satu Zygote 64-bit.
- **Siapa:** Daemon vendor ELF32 seperti `fuelgauged` stock X670.
- **Kapan:** Saat memulihkan indikator baterai setelah tahap barebone.
- **Di mana:** `BoardConfig.mk` dan `lineage_X670.mk` untuk crDroid 15.
- **Mengapa:** Kernel melaporkan kapasitas `-1` dan perangkat hanya memiliki linker 64-bit.
- **Bagaimana:** Aktifkan arsitektur kedua dan kedua varian mediaserver/drmserver.
  Set `ZYGOTE_FORCE_64` sebelum mewarisi `core_64_bit.mk` karena file tersebut
  langsung memilih `ro.zygote` saat dibaca.

Belum diuji. Setelah build, cek `ro.zygote=zygote64`, `/system/bin/linker`
dan dependensi ELF32 dari namespace vendor. Integrasi `fuelgauged` terpisah;
validasi kapasitas kernel dan `dumpsys battery` setelah daemon berjalan.
