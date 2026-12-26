# 028 — Alur debug dan serah terima X670

Mulai di sini saat melanjutkan investigasi pada Infinix X670 (MT6781).
Panduan ini mencatat cara mengulang pengujian 26 Desember 2026. Periksa lagi
keadaan perangkat setiap sesi. Restart HAL, Zygote, atau perangkat bisa
menghilangkan perubahan sementara walaupun checkout tidak berubah.

## 1. Baca sebelum mengubah apa pun

1. [AGENTS.md](../AGENTS.md): batas repo, aturan build, backup, SELinux dan G1–G5.
2. [021 — charter](021-charter-validation.md): fungsi yang harus tetap bekerja.
   Sebagian hasil berasal dari crDroid 15. Cocokkan build sebelum membandingkan.
3. [027 — eksperimen performa](027-performance-tuning.md): mulai dari bagian
   **A/B drawer QuickstepLauncher** untuk Axion Android 16. Bagian awal berisi
   riwayat lama, termasuk patch CPU 4+4 yang sudah dihapus.
4. [024 — Bluetooth](024-bluetooth.md) sebelum restart framework,
   [020 — baterai](020-fuel-gauge.md) untuk suspend, dan
   [indeks subsistem](README.md) untuk regresi lain.

**Prioritas sesi berikutnya:** pastikan perubahan di dua repo ikut build
terintegrasi. Verifikasi setelah cold boot, baru ulangi burst, beban 15–30
menit, dan uji layar mati. Jangan anggap hasil uji sementara sebagai hasil rilis.

| Bagian | Yang harus dicocokkan | Bukti terakhir dan batasnya |
|---|---|---|
| WindowManager | [Patch 0002](../patches/frameworks_base/0002-wm-use-current-vsync-for-surface-animations.patch), `frameworks/base/services/core/java/com/android/server/wm/SurfaceAnimationRunner.java` | JAR dan ART diuji via bind mount lalu mount dilepas. ID VSYNC snapshot terkoreksi; manfaat visual belum terbukti. |
| Bluetooth | Fork `hardware/mediatek`, `aidl/bluetooth/BluetoothHci.cpp`, panggilan `mDeathRecipient->LinkToDeath(mCb)` | Perubahan langsung di fork, tidak dibawa oleh patch device tree. Restart SF dengan BT ON lolos sekali. Uji pairing, A2DP dan SCO masih perlu perangkat pasangan. |
| Power HAL | [powerhint.json](../configs/power/powerhint.json), [vendor.prop](../configs/props/vendor.prop), [system.prop](../configs/props/system.prop) | JSON di HP dipulihkan ke versi lama setelah tes. Minimum interaksi 100 ms, ADPF Low 0. Periksa node GPU pada build baru. |
| BCR | `com.chiller3.bcr`, `RecorderApplication` | NPE saat startup terlihat sebelum dan sesudah patch WM. Ambil `Caused by` dan frame aplikasi pertama pada cold boot; tangani sebagai kasus terpisah. |

## 2. Tetapkan baseline dan sumber bukti

Jalankan dari root ROM memakai Bash. Pilih serial dari `adb devices -l`
untuk sesi ini dan set `ANDROID_SERIAL` secara lokal. Hentikan pengujian
jika target ambigu, offline, atau bukan X670. Simpan keluaran di luar repo.

```bash
DT=device/infinix/X670
OUT=out/target/product/X670
RUN=$(mktemp -d)
git -C "$DT" status --short --branch
git -C hardware/mediatek status --short --branch
git -C frameworks/base status --short --branch
adb devices -l
: "${ANDROID_SERIAL:?Pilih serial X670 dari daftar di atas}"
adb shell 'getprop ro.product.device; getprop ro.boot.slot_suffix; getprop ro.build.display.id; getprop ro.build.version.incremental; getprop sys.boot_completed; getenforce'
adb shell 'pidof surfaceflinger system_server; dumpsys window | grep mCurrentFocus; dumpsys thermalservice | grep "Thermal Status"'
adb shell 'dumpsys SurfaceFlinger | grep -E "app phase|app duration|missed frame count|buffer_stuffing_fix"'
adb shell 'dumpsys android.hardware.power.IPower/default | grep -E "GPUMinFreqOPP|INTERACTION|LAUNCH|UclampMin|SURFACEFLINGER"'
adb shell 'cat /sys/kernel/ged/hal/custom_boost_gpu_freq /sys/kernel/ged/hal/current_freqency; cat /proc/pressure/memory /proc/pressure/io'
adb shell 'logcat -b crash -d -t 80' > "$RUN/crash-before.txt"
```

Catat commit setiap repo (`git -C <repo> rev-parse HEAD`), perubahan lokal,
jam perangkat, refresh rate, skala animasi, suhu, baterai, pengisian daya
dan kondisi aplikasi. Bila akses ditolak, catat probe yang hilang. Jangan
menurunkan SELinux. Hindari menyalin serial, identitas, log mentah atau trace
ke Git. Jangan bergantung pada `session-*.md` atau skrip temporer sesi lalu.

**Enam lapisan yang sering tertukar:** file di checkout → output Soong →
staging produk → isi image → file yang terlihat di HP → kode yang dipakai
proses. Periksa hash per lapisan yang tersedia. Contoh:

```bash
sha256sum "$DT/configs/power/powerhint.json" "$OUT/vendor/etc/powerhint.json"
adb shell sha256sum /vendor/etc/powerhint.json
sha256sum "$OUT"/system/framework/{services.jar,oat/arm64/services.{art,odex,vdex}}
adb shell 'sha256sum /system/framework/services.jar /system/framework/oat/arm64/services.*'
adb shell 'grep -E "services.jar|powerhint.json|bluetooth-service.mediatek" /proc/1/mountinfo'
adb shell 'p=$(getprop init.svc_debug_pid.vendor.bluetooth-default.mediatek); test -n "$p" && sha256sum /proc/$p/exe'
adb shell 'p=$(pidof system_server); grep -E "services\.(jar|odex|vdex)" /proc/$p/maps | head'
```

Jika staging kosong, cek `out/soong/.intermediates/frameworks/base/services/services/android_common/`
(`aligned/services.jar`, `dexpreopt/services/oat/arm64/javalib.*`). Sesudah
unmount, `/proc/PID/root/...` dapat menunjuk file lama sementara inode yang
dipetakan masih baru. Catat PID, inode dan hash **sebelum** unmount.

## 3. Pilih satu hipotesis

Tuliskan gejala, prediksi, satu variabel, metrik utama, biaya yang dipantau
dan cara kembali ke baseline. Contoh: “Jika boost terlambat, GPU mencapai
703 MHz lebih awal dan jumlah presentasi terlambat turun pada burst yang sama.”
Jika hanya frekuensi yang membaik, jangan klaim layar lebih mulus.

| Gejala | Mulai dari | Cara membedakan penyebab |
|---|---|---|
| HAL tidak berfungsi | Node dan izin → ELF/linker → init rc → VINTF → registrasi → framework → fungsi fisik | Cek crash pertama dan AVC sejak awal tes. Ikuti kode error ke callsite. Berhenti pada lapisan pertama yang gagal. |
| Drawer tersendat | `gfxinfo` per window, FrameTimeline, refresh rate | Pisahkan `QuickstepLauncher` dari `Taskbar`, lalu periksa frame layar yang sesuai. |
| Transisi aplikasi | Token layer dan display, pemilik PID, `SurfaceAnimationRunner` | Periksa token berulang sebelum menyalahkan GPU. Layer `leash` dapat dimiliki `system_server`. |
| CPU/ADPF | `thread_state`, `sched`, `uclampset -p PID`, `PowerHintSession.cpp` dan `PowerSessionManager.cpp` di `hardware/google/pixel/power-libperfmgr/aidl/` | Bedakan runnable dari running; `Cpus_allowed_list` hanya izin. Vote 512 bisa kedaluwarsa. Periksa sesi dan nilai aktual sesudah restart HAL. |
| GPU/thermal | GED, `InteractionHandler.cpp` di `disp-power/`, thermal HAL, frekuensi CPU | OPP 56/30/0 adalah floor 300/703/1004 MHz pada tabel ini. Baca frekuensi aktual; jangan menonaktifkan proteksi thermal. |
| Multitasking | `/proc/meminfo`, `/proc/vmstat`, `/proc/pressure/{memory,io}` | Ambil delta `pgmajfault`, `pswpin/out`, PSI `total` (µs) dan minimum MemAvailable. Hubungkan dengan waktu stutter. |

## 4. Reproduksi yang sebanding

Mulai pasif. Input otomatis, reset statistik, perubahan konfigurasi dan
restart memerlukan izin sesuai cakupan sesi. Jangan menyentuh layar kunci,
dialog izin atau aplikasi tak terduga. Hentikan input jika fokus berubah.
Jangan reset statistik atau log; ambil selisih awal–akhir. Jika PID atau
`Stats since` berubah, mulai jendela pengukuran baru.

**Drawer** (1080×2400, portrait, Launcher3, animasi 1×). Cek
`adb shell dumpsys activity com.android.launcher3 | grep mCurrentStableState`.
Mulai `Normal`. Swipe `540 1900 540 500 220` via `adb shell input swipe`,
tunggu 600 ms, pastikan `AllApps`, lalu swipe `540 600 540 1900 220`,
tunggu 700 ms dan pastikan `Normal`. Dua siklus per blok, delapan blok
ABBA ABBA untuk dua profil. Ulangi 110 ms dan 600 ms secara terpisah;
pada 600 ms swipe turun dari `(540,330)` ke `(540,2200)`.

```bash
adb shell dumpsys gfxinfo com.android.launcher3 framestats > "$RUN/drawer-before.txt"
# Jalankan satu blok, simpan hasil dengan nama unik per blok.
adb shell dumpsys gfxinfo com.android.launcher3 framestats > "$RUN/drawer-after.txt"
```

Parsing: pilih `Window:` Quickstep, baca nama kolom dari `Flags,...`, ambil
baris `Flags=0` baru berdasarkan `FrameTimelineVsyncId` per window. Buffer
di sesi ini hanya menyimpan 120 frame per window. Gunakan delta counter
untuk total jank; laporkan jumlah sampel valid persentil secara terpisah.
Selisih timestamp ns dibagi 1.000.000 untuk ms:

- Render: `FrameCompleted − IntendedVsync`. Cek juga `FrameDeadline`.
- Estimasi GPU HWUI: `GpuCompleted − SwapBuffers` (`libs/hwui/FrameInfo.h`
  di `frameworks/base`). Buang timestamp hilang dan durasi negatif.
- Presentasi: `DisplayPresentTime − IntendedVsync` untuk timestamp valid.
  Ini bukan latensi sentuh. Pada profil 20 + 27,6 ms, 47,6 ms bisa tepat waktu.
- Pacing: urutkan waktu presentasi unik dalam satu gerakan. Untuk pembanding
  lama, hitung gap >25 dan <100 ms dari pasangan valid dengan gap positif
  <100 ms. Laporkan stall ≥100 ms terpisah dari jeda sengaja antar-input.

**Burst lima aplikasi.** Pastikan komponen terpasang dan cek fokus setelah
setiap peluncuran. Gunakan `am start` tanpa `-W` untuk menjaga ritme:

```bash
adb shell am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER \
  -f 0x10200000 -n com.android.calculator2/.Calculator
```

| Kode | Komponen |
|---|---|
| K | `com.android.calculator2/.Calculator` |
| J | `com.android.deskclock/.DeskClock` |
| F | `com.android.documentsui/.LauncherActivity` |
| E | `org.lineageos.etar/com.android.calendar.AllInOneActivity` |
| M | `org.lineageos.twelve/.MainActivity` |

Pemanasan K J F E M di luar hasil. Rekam empat burst **A B B A** per
profil: A = K M J E F, B = M K E F J. Tunggu 480 ms setelah `am start`,
cek `mCurrentFocus`, kirim `adb shell input keyevent HOME`, tunggu 320 ms.
Pastikan Home setelah blok. Catat waktu aktual karena probe juga memakan
waktu. Batalkan blok bila ada dialog atau trace terpotong. Ini menguji task
yang sudah hidup. Ukur cold launch terpisah; jangan gabungkan dengan HOT/WARM.

## 5. Rekam dan baca Perfetto

Contoh satu blok di host Bash. Mulai input sekitar 400 ms setelah capture
dimulai. Gunakan nama file berbeda untuk tiap blok. Simpan trace lokal.

```bash
cat > "$RUN/burst.pbtxt" <<'EOF'
buffers { size_kb: 49152 }
duration_ms: 8500
data_sources { config { name: "android.surfaceflinger.frametimeline" } }
data_sources { config { name: "linux.process_stats"
  process_stats_config { scan_all_processes_on_start: true } } }
data_sources { config { name: "linux.ftrace" ftrace_config {
  ftrace_events: "sched/sched_switch"
  ftrace_events: "sched/sched_waking"
  ftrace_events: "power/cpu_frequency"
  ftrace_events: "power/gpu_frequency"
  atrace_categories: "power"
  atrace_categories: "gfx"
  atrace_categories: "wm"
} } }
EOF
adb exec-out "echo '$(cat "$RUN/burst.pbtxt")' | perfetto --txt -c - -o - 2>/dev/null" > "$RUN/A1.pf" &
capture=$!
# Jalankan burst A di terminal kedua selama perekaman.
wait "$capture"
test -s "$RUN/A1.pf"
```

Jika kosong, periksa konfigurasi dengan stderr terlihat. Periksa cakupan
gerakan, event yang hilang dan PID sebelum menghitung. Trace lama tanpa process stats
dapat memiliki nama kosong; cocokkan PID dari sesi yang sama.
Jalankan [kueri pendamping](028-frametimeline.sql) satu trace per kali:

```bash
trace_processor_shell -Q "$(cat "$DT/docs/028-frametimeline.sql")" "$RUN/A1.pf"
```

`sf_total` mencakup token display dengan durasi positif, termasuk drop.
Kolom layer menghitung token display unik per kategori yang cocok dengan SF;
kategori bisa tumpang tindih. `snapshot_reused` menghitung layer multi-frame
yang hanya memiliki satu token surface. Periksa `Scheduler/FrameTimeline.cpp`
di `frameworks/native/services/surfaceflinger` sebelum menafsirkan Buffer
Stuffing. Di 139 animasi lama, ID awal dipakai ulang; label turun setelah
patch meski drop layar tidak ikut membaik.

Untuk CPU, gabungkan `thread_state → thread → process` melalui `utid` dan
`upid`. Pilih main thread dan `RenderThread`, keadaan `R`/`R+`. Hitung
irisan `min(end1,end2) − max(start1,start2)` dengan slice late aplikasi
yang sama. Hitung sekali per token bila irisan >2 ms. Laporkan P99 waktu
tunggu dan jumlah frame terdampak; jangan menyimpulkan sebab dari maksimum.
Jika counter GPU kosong, sampel `current_freqency` GED dan `/proc/uptime`
tiap ~10 ms dari perintah peluncuran. Waktu pertama ≥703 MHz mencakup dispatch.

## 6. Build, deploy, rollback

1. Simpan nilai awal, hash, label, PID dan perintah rollback sebelum menulis.
   Pastikan perubahan terbatas pada repo yang diizinkan. Jalankan
   `git diff --check` di setiap repo. Cek juga file baru yang belum terlacak.
2. Dari root ROM jalankan `source build/envsetup.sh` dan lunch X670 sesuai
   [AGENTS.md](../AGENTS.md). Periksa keluaran `vendorsetup.sh` dan
   `git -C frameworks/base apply --reverse --check "$ANDROID_BUILD_TOP/device/infinix/X670/patches/frameworks_base/0002-wm-use-current-vsync-for-surface-animations.patch"`.
   Pastikan fork Bluetooth membawa perbaikannya sendiri.
3. Untuk iterasi gunakan target Ninja yang sudah tersedia sesuai §8 AGENTS.
   Untuk build penuh gunakan `set -eo pipefail` lalu `m -k 0 bacon`.
   WM membutuhkan `services.jar` dan pasangan ART/ODEX/VDEX yang cocok.
   JSON Power HAL dan HAL BT masuk vendor, prop sistem masuk system.
   Jangan menyatakan image berubah hanya karena modul berhasil dibangun.
4. Pisahkan transfer dari aktivasi. Untuk uji sementara gunakan bind mount
   hanya dengan label benar, backup cocok dan jalur pemulihan siap. Cek
   namespace init dan proses. Jika `execute_no_trans`, cek `nosuid` serta
   label. Jangan longgarkan policy. Hentikan bila tidak ada rollback aman.
5. Restart Power HAL setelah mengganti konfigurasi; verifikasi `dumpsys`
   memuat node dan sesi ADPF kembali. Restart SF juga merestart Zygote dan
   menutup aplikasi. Pastikan tidak ada panggilan atau pekerjaan belum
   disimpan. Untuk pengujian selain BT, catat status BT dan pulihkan setelah
   restart. Jangan ulangi crash loop. Untuk reboot/flash ikuti syarat backup
   SHA-256, slot dan recovery di AGENTS; panduan ini tidak mengotorisasi flash.
6. Ulangi probe awal, bandingkan AVC dan crash **baru**, fungsi nyata,
   PID stabil, `sys.boot_completed=1`, fokus, suhu dan frekuensi idle.
   Lepas mount uji, pulihkan properti dan filter ART, bersihkan hanya file
   sesi sendiri. Catat jika proses masih menjalankan kode sementara.

## 7. Keputusan dan serah terima

Bandingkan baseline → satu perubahan → baseline ulang pada kondisi setara.
Tolak perubahan bila manfaat hilang saat pengulangan atau dibayar dengan
regresi pacing, crash, panas atau baterai. Laporkan jank sebagai `n/N` dan
delta poin persentase. Simpan juga hasil negatif di [027](027-performance-tuning.md).

Sebelum rilis, ulangi cold boot tanpa override; uji Home, drawer, burst,
Recents, Quick Settings, scrolling, Bluetooth dan regresi [021](021-charter-validation.md).
Jalankan beban 15–30 menit dengan suhu awal serupa; bandingkan awal dan akhir.
Untuk standby, samakan radio, sinyal dan pengisian, lepas USB, catat jendela
layar mati dan delta `dumpsys batterystats --charged` tanpa reset. Hitung
`100 × (screen-off − awake saat screen-off) / screen-off` bila interval valid.
Pisahkan dari persentase total. Hasil 99,16% di 027 berasal dari build lama.

```text
Tanggal / produk / slot / build / commit tiap repo:
Gejala, hipotesis, prediksi dan variabel tunggal:
Hash aktif, override, restart, suhu dan kondisi awal:
Skenario, urutan, durasi, sampel valid dan blok yang dibuang:
Hasil A/B/A, P50/P95/P99, jank, SF late/drop, biaya:
Crash/AVC baru, regresi, rollback dan verifikasi:
Keputusan, status staging/image/live, tes berikutnya:
```
