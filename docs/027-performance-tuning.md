# 027 — Performance Tuning (SurfaceFlinger, PowerHAL, Kernel, Affinity 6+2)

Untuk mengulang pengujian, ikuti [028 — Alur debug dan serah terima](028-debug-workflow.md). Pisahkan hasil crDroid 15 dari pengukuran Axion Android 16.

**Apa dan mengapa:** Menurunkan jank dan stutter animasi UI (swipe notification
shade `SystemUI` serta cold launch + close 5 app setelah clear recents) pada
**Infinix X670 (MT6781 / Helio G96, 6+2 core)** di crDroid 15 / Android 15
berdasarkan **pengukuran A/B terkontrol** dan verifikasi consumer source.

**Siapa dan di mana:** `android_device_infinix_X670`, perangkat fisik slot A,
commit `90a6692` → `fc2df3b` → `b5e9ca8` → `1ef8033` → `dcf0a5e` → `140cb6f`.

**Kapan:** 25 Desember 2026.

## Temuan Utama dari Consumer Source & Kernel

1. **SurfaceFlinger (`frameworks/native/services/surfaceflinger/Scheduler/VsyncConfiguration.cpp:240-270`):**
   - Saat `debug.sf.use_phase_offsets_as_durations=1`, `validateSysprops()` memanggil `LOG_ALWAYS_FATAL_IF` jika *ada satu pun* properti `*_phase_offset_ns` yang diset.
   - Uji A/B 5 app: konfigurasi durasi stock X670 jauh lebih mulus dibanding `fleur` (`phase_offsets`): `SystemUI` **`3.54%` vs `14.11%`** (`p99: 28 vs 200 ms`), `Launcher3` **`1.34%` vs `28.57%`**.
2. **`custom_boost_gpu_freq` di `init.mt6781.rc`:**
   - Pada kernel X670, `total_gpu_freq_level_count=57` (`0..56`, min OPP **`56` = `300 MHz`**).
   - Nilai `48` (dari referensi `infinity-17`) menahan GPU di **`430 MHz`** saat idle. Diubah ke **`56`** → GPU langsung turun ke **`300 MHz`** saat idle.
3. **`cpuset` `system-background` menjebak `surfaceflinger`:**
   - `surfaceflinger` berjalan di `/dev/cpuset/system-background`. Saat `system-background/cpus=0-5` (atau `0-3`), `surfaceflinger` tidak bisa memakai BIG core `6-7`. Diubah ke **`0-7`** (`dcf0a5e`).
   - Uji A/B cpuset menunjukkan `foreground=0-7`, `background=0-5` mengalahkan pembatasan `0-5`/`0-3` (`Launcher3` jank `1.13% → 0.40%`, `SystemUI` `p95: 25 → 20 ms`).
4. **Hardcode `4+4` di crDroid 15 `AxionAOSP` `BoostFrameworkService`:**
   - `frameworks/base/core/jni/android_util_Process.cpp:237-263` meng-hardcode `small_cores={0,1,2,3}` dan `big_cores={4,5,6,7}`.
   - Di MT6781 (6+2: `cpu0..5 = 2000000`, `cpu6..7 = 2050000`), `SystemUIBoostFramework` mengunci `ndroid.systemui` ke `4-7` (di mana `cpu4`/`cpu5` masih LITTLE Cortex-A55).
   - `atrace` `40 MB` membuktikan **100% frame > `16.6 ms`** di `SystemUI` jatuh ke LITTLE core `cpu0`/`cpu1` (`22.86`, `19.66`, `17.45 ms`), sedangkan frame terlama di BIG core `cpu6` hanya **`15.08 ms`**.
   - Patch lama di `android_util_Process.cpp` mendeteksi cluster secara dinamis sekali per proses dari `cpuinfo_max_freq` (`small={0..5}`, `big={6,7}`).
5. **Bottleneck bandwidth memori & latency ramp CPU:**
   - `DVFSRC` X670: OPP0 = **`4266 MHz`**, OPP12 = `819 MHz` (5.2× lebih lambat).
   - Menambahkan **`DRAMBoost`** (`/proc/perfmgr/boost_ctrl/dram_ctrl/ddr=0`, idle `-1`) langsung memangkas jank `SystemUI` shade **`4.81% → 2.03%`** dan legacy jank **`9.97% → 3.39%`**.
   - Menambahkan **`PerfservCpuFreq`** (`/proc/perfmgr/boost_ctrl/cpu_ctrl/perfserv_freq`) menghindari lag rate-limit `schedutil` saat `LAUNCH`/`INTERACTION`/`DISPLAY_UPDATE_IMMINENT`.
6. **Eksperimen yang ditolak (lebih lambat / no-op):**
   - `debug.hwui.renderer=skiavk` (Skia Vulkan di Mali-G57): `p50=17 ms`, `p90=32 ms`, `gpu p50=7 ms`, `jank=2.85%` → dikembalikan ke `skiagl`.
   - `cmd package compile -m speed -f com.android.systemui`: no-op (`SystemUI` & `Launcher3` sudah `[status=speed] [reason=prebuilt]`).
   - `sched_migration_cost_ns=1500000`, `dvfs_margin_value=10`, `schedutil up=1000`, `usrtch=0`: semua lebih buruk pada uji A/B terkontrol.

## Hasil Akhir (`140cb6f`, dengan `AdpfConfig` + `DRAMBoost` + `PerfservCpuFreq` + `sysbg=0-7` + patch `6-7`)

| Benchmark | Sebelum optimasi | **Sesudah (`140cb6f`)** |
|---|---:|---:|
| **Cold Launch+Close `Launcher3`** (5 app force-stop) | `1.43%` (`3/210`, `p99=20 ms`) | **`0.00%` (`0/192`), legacy `0.00%`, `p50=9 / p90=12 / p95=13 / p99=15 ms`** |
| **Cold Launch+Close `SystemUI`** (5 app force-stop) | `6.19%` (`7/113`, `p95=20 / p99=29 ms`) | **`0.89%` (`1/112`), legacy `0.89%`, `p50=5 / p90=7 / p95=11 / p99=16 ms`** |
| **5× Shade Swipe `SystemUI`** | `4.81%` (`14/291`, legacy `9.97%`, `p95=28 / p99=32 ms`) | **`1.37%` (`4/291`), legacy `1.72%`, `p50=9 / p90=14 / p95=17 / p99=21 ms`, `GPU p50=3 ms`** |
| **`Slow issue draw commands`** | `4–7` | **`0` di semua 3 benchmark** |
| **`Slow bitmap uploads`** | `0–1` | **`0` di semua 3 benchmark** |
| **Idle (`1.5s` pasca beban)** | `gpu=48 430000` | **`ddr=-1`, `gpu=56 300000`** |

*(Sisa `4/291` frame di 5× shade swipe berasal dari `in = HandleInputStart - IntendedVsync` `5.4–12.3 ms` pada event `input swipe` asinkron.)*

## Tindak Lanjut Persistensi
- `init.mt6781.rc` dan `configs/powerhint.json` sudah di-commit di device tree (masuk otomatis pada rebuild `vendor.img` berikutnya).
- Patch CPU `0001` untuk crDroid 15 dihapus. Pada Axion Android 16, `Process.java:1391` mengubah mask menjadi daftar CPU dan `android_util_Process.cpp:559` meneruskan daftar tersebut ke `sched_setaffinity`. Tidak ada pembagian 4+4 di jalur ini. Pada 26 Des, tiga siklus Home ↔ Kalkulator memberi 108 sampel per main thread: Launcher 87× `0-7`, 21× `6-7`; SystemUI dan SF masing-masing 108× `0-7`. Ini izin penjadwalan, bukan bukti core tempat thread berjalan.
- Uji A/B ulang **unpatched (`4-7`) + DT tuning** vs **patched (`6-7`) + DT tuning**:
  - Cold `Launcher3`: `1.71%` (`p99=73 ms`, `Slow issue=3`) → **`0.00%` (`p99=15 ms`, `Slow issue=0`)**.
  - Cold `SystemUI`: `4.19%` (`p95=21 / p99=34 ms`) → **`0.89%` (`p95=11 / p99=16 ms`)**.
  - 5× Shade `SystemUI`: `2.05%` (`p90=16 / p95=19 / p99=22 ms`) → **`1.37%` (`p90=14 / p95=17 / p99=21 ms`)**.

## Update 2026-12-25 — Fix Osilasi CPU/DRAM saat Beban Berat (`DISPLAY_UPDATE_IMMINENT`)
Saat pengujian `skynet.cputhrottlingtest` (`774% CPU`, `NI=-10`, `mtktscpu = 74.5–75.9°C`),
`dumpsys android.hardware.power.IPower/default` membuktikan setiap redraw frame grafik
memicu `DISPLAY_UPDATE_IMMINENT` (`120 ms`) yang menulis `PerfservCpuFreq=1800000 -1 1923000 -1`,
`DRAMBoost=0`, dan `CPULittle/BigClusterMinFreq` secara terus-menerus sehingga berbenturan
dengan `PPM_POLICY_THERMAL`.

Empat node berat tersebut dihapus dari `DISPLAY_UPDATE_IMMINENT` di `configs/power/powerhint.json`
(`c75a7e3`, menyisakan `TABoostPerf=50` dan `PreferIdle=1 1`). Hasil uji A/B live 30 detik
(15 sampel × 2 detik):

| Parameter | Sebelum | Sesudah (`c75a7e3`) |
|---|---|---|
| `policy0 min` | Osilasi `500000` ↔ `1800000` | Stabil **`500000`** (15/15) |
| `policy6 min` | Osilasi `774000` ↔ `1923000` | Stabil **`774000`** (15/15) |
| `DRAMBoost ddr` | Bolak-balik `-1` ↔ `0` | Stabil **`-1`** (15/15) |
| `policy6 max` | Lompat `1923000` ↔ `1986000` ↔ `2050000` | Stabil **`1923000–1986000`** (~`74.8°C`) |
| `mtktsAP` | `40.0°C` → `40.7°C` | Stabil **`41.8–41.9°C`** |

*(Kernel `PPM_POLICY_THERMAL` sudah menangani capping ~`75°C`; daemon thermal stock
belum diperlukan untuk mengatasi osilasi ini.)*

## Update 2026-12-26 — Deep Sleep & Doze Overlay Tuning (`d5d9ea7`)
Baseline `dumpsys batterystats --charged` pada build `BP1A.250505.005` (3h 10m 50s):
- Screen-on: `2m 28s` (`1.3%`). Screen-off: `3h 08m 22s` (`98.7%`) dengan awake `1m 34.8s` (**`99.16%`** deep sleep screen-off; **`97.88%`** terhadap total waktu).
- `63.1%` awake screen-off berasal dari `deviceidle_maint` (`59.8s`, 2× `30s` penuh meski 6 job sistem selesai dalam `60 ms`).
- Wakeup periodik `330 mt6358-rtc:332 bat_temp_h` (17× tiap 10 menit) berasal dari `fuelgauged` (`FG_DAEMON_CMD_SET_FG_TIME` / `gm.tracking_timer`) dan hysteresis `±1°C` di `mtk_battery_core.c` (`fg_bat_new_ht`/`lt`), namun durasi riilnya hanya `~4.8s` / 3 jam (`0.04%`) sehingga kernel tidak diubah.
- Diterapkan di `overlay/FrameworkResOverlay/res/values/config.xml` (`d5d9ea7`):
  - `device_idle_min_deep_maintenance_time_ms`: `30000` → **`5000`**
  - `device_idle_idle_to_ms`: `3600000` → **`7200000`**
- Diuji live via `adb shell settings put global device_idle_constants min_deep_maintenance_time=5000,idle_to=7200000` (`dumpsys deviceidle` terkonfirmasi `+5s0ms` dan `+2h0m0s0ms`).

## Update 2026-12-26 — ADPF `uclamp` (`SCHED_FLAG_KEEP_PARAMS`), `task_profiles.json`, SELinux Enforcing & Display/PQ
- **SELinux Enforcing (`ff08c6a`, `6af0673`, `e9ce751`):**
  - `hal_power_default`: `mlstrustedsubject`, `appdomain:process { getsched setsched }`, serta `hal_graphics_composer_default`, `surfaceflinger`, `system_server` `process setsched` (`power_avc`: `939 → 0`).
  - `hal_trancamserver_default` + `hal_trancamserver_hwservice` + `get_prop(..., hwservicemanager_prop)` (`TranssionCamera` cold launch `10,040 ms` timeout → `174–447 ms`, `0` denial).
  - `hal_sensors_default`: `r_dir_file(..., sysfs_batteryinfo)` (`memsic_log`: `480 → 0`).
- **ADPF `task_profiles.json` (`4acfb46`):** memetakan `SCHED_QOS_SENSITIVE_STANDARD`, `SCHED_QOS_SENSITIVE_EXTREME`, `PreferHighCapSet`, dan `SCHED_QOS_NONE` ke `JoinCgroup` (`cpu`/`cpuset` `top-app`/`foreground`) → `Failed to set/remove task profiles`: **`100+ → 0`**.
- **Kernel `SCHED_FLAG_KEEP_PARAMS` (`1a450689a`):** `kernel/sched/core.c` melewati validasi `rt_policy(policy) != (attr->sched_priority != 0)` saat `SCHED_FLAG_KEEP_PARAMS` diset → `sched_setattr err=22`: **`1,200+ → 0`** (ADPF `uclamp` aktif penuh termasuk pada `RenderEngine`/`SCHED_FIFO`).
- **Display/PQ props (`77ab47e`):** mengembalikan `ro.vendor.mtk_pq_support=2`, `ro.surface_flinger.has_HDR_display=false`, dan `ro.surface_flinger.force_hwc_copy_for_virtual_displays=true` → `SET_COLOR_TRANSFORM 0x2000000 err=8` (`164 → 0`) dan `m_PQSupport == 0` (`39 → 0`).
- **Hasil Benchmark (Android 16 QPR2, `Enforcing`, `60Hz`):**
  - Warm steady-state scroll: `Settings` **`0/100 (0.00%, p50=5 / p95=10 ms)`**, `DeskClock` **`0/103 (0.00%, p50=5 / p99=10 ms)`**, `Twelve` **`1/89 (1.12%, p50=6 / p95=11 ms)`**, `TranssionCamera` **`2/62 (3.23%, p50=11 / p90=15 ms)`**.
  - Sustained 8-core load (`skynet.cputhrottlingtest`, `75.6°C`): LITTLE **`2000/2000 MHz` (100%)**, BIG **`1986/1986 MHz` (96.9%)**, `crash_lines = 0`, `power_avc = 0`, `memsic_sysfs_err = 0`.

## Update 2026-12-26 — Kebijakan Thermal Kernel (`init.mt6781.power.rc` vs Stock `thermal_manager`)
- **Gejala:** pada uji `skynet.cputhrottlingtest` 15 menit sambil charging, skor stabilitas tercatat `89%` (`Max 162,120 / Avg 153,365 / Min 141,692 GIPS`).
- **Akar masalah:** `/vendor/etc/.tp/` kosong sehingga kernel tetap memakai default unconfigured (`tzcpu trip_3=65000 cpu_adaptive_0`, `clctm=0` dengan `Target Tj=75°C`, `theta_rise=2/fall=8`, `interval=40ms`).
- **Solusi tanpa blob proprietary:** seluruh pengaturan stock dari `vendor/etc/.tp/thermal.conf` (`clatm_setting`, `clatm_cpu_min_opp`, `clctm`, `sspm_thermal_throttle`, `cpu_adaptive_{0,1}`, `tzcpu`) diterapkan langsung lewat `init.mt6781.power.rc` pada `sys.boot_completed=1` + izin `vendor_init` ke `proc_thermal` dan `proc_mtkcooler` (tanpa menambah binary `thermal_manager` / `thermalloadalgod`, sesuai prinsip source/AIDL di `AGENTS.md` §2).
- **Struktur `vendor/etc/.tp/thermal.conf` stock:** di-encode dengan cipher geser sederhana MediaTek `±(index % 10)` dan berisi pasangan `path procfs` + `nilai` dalam tiga bagian: `Sec_Chip_Name` (identitas `MT6781`), `Sec_CD_TM` (hysteresis cooler di `/proc/mtkcooler/` termasuk `cpu_adaptive_{0,1}`, `abcct`, `mtk-cl-cam00`, `mtk-cl-mdoff`/`noIMS`/`adp-mutt`, dan shutdown cooler), serta `Sec_ITP` (trip point & ATM/CTM di `/proc/driver/thermal/` untuk `cpu`, `pmic`, `battery`, `pa`, `charger`, `bts`, dan `btsmdpa`).
- **Detail kurva `clctm`:** memakai `ctm_on=1` (in-kernel `cATMv1`) dengan target datar **`TARGET_TJ = 85.0°C`** / **`EXIT_TJ = 75.0°C`** (10°C hysteresis, selaras dengan `MAX_TARGET_TJ` stock dan `HotThreshold[3]=85.0°C` di `thermal_info_config.json`). Kurva linear stock `cATM+` (`STEADY_TARGET_TJ=68°C`, `TRIP_TPCB=41°C`) **sengaja tidak dipakai** di `ctm_on=1` karena saat `mtktsAP` mencapai `43–44°C` ketika charging, `cATMv1` menurunkan `Target Tj` ke `73.7–68°C` (lebih agresif dari default `75°C`).
- **Keamanan hardware:** shutdown darurat `mtktscpu-sysrst` tetap aktif di `117000 mC` (`117°C`) dan `cpu_adaptive_1` tetap aktif di `mtktsAP >= 74°C`.
- **Verifikasi live:** readback `/proc/driver/thermal/{tzcpu,clctm,clatm_setting}` dan `dmesg` bersih tanpa error (`interval=200`, `Target Tj 0/2 = 85000`, `Exit Tj 0/2 = 75000`, `Enter_b=0`, `Exit_b=0`).
- **Hasil uji ulang `skynet.cputhrottlingtest` (`15:00`, sambil charging):** **`No CPU thermal throttling detected`** — `Max 174,977 GIPS` (`+7.9%`), `Avg 171,477 GIPS` (`98.0%`, `+11.8%`), `Min 161,678 GIPS` (`+14.1%`), grafik hijau rata 15 menit tanpa dip biru/kuning/merah.

## Update 2026-12-26 — First-Boot AOT Compilation (`pm.dexopt.first-boot=speed`)
- **Temuan:** `Dialer`, `Twelve`, `DeskClock`, `TranssionCamera`, `Contacts`, `Messaging`, `DocumentsUI`, `Aperture`, `Glimpse`, dan `Jelly` berada di `[status=verify]` (hanya `Settings`, `SystemUI`, `Launcher3` yang `[status=speed]`), menyebabkan spike `Slow issue draw commands` saat startup dan pindah tab.
- **Uji live (`cmd package compile -m speed -f`):**
  - `com.android.dialer`: cold launch `327 → 248 ms` (`-24%`); tab switch jank **`17 (8.42%) → 1 (0.64%)`**, `p90: 38 → 15 ms`, `p95: 46 → 15 ms`, `p99: 65 → 30 ms`, `Slow issue draw commands: 17 → 0`, `Missed Vsync: 1 → 0`.
  - `com.transsion.camera`: cold launch **`427 → 166 ms` (2.6×)**, `p95: 46 → 23 ms`, `p99: 200 → 65 ms`, jank `6.19% → 3.92%`.
  - `org.lineageos.twelve`: cold launch `401 → 353 ms`, `p95: 89 → 34 ms`.
  - `com.android.deskclock`: cold launch `344 → 320 ms`, `p95: 16 → 10 ms`.
- **Implementasi:** menambahkan `pm.dexopt.first-boot=speed` di `configs/props/system.prop` agar seluruh app langsung ter-compile AOT `speed` saat first boot (tanpa membengkakkan ukuran partisi `super`).

## Update 2026-12-26 — Boost GPU Floor Saat `INTERACTION` / `LAUNCH` (`GPUMinFreqOPP`, `af7f85e`)
- **Gejala:** pada grafik HWUI `visual_bars` (`debug.hwui.profile=visual_bars`) di `Launcher3`, batang oranye (`SwapBuffers → FrameCompleted` di `FrameInfoVisualizer.cpp:62-63`) dan merah (`IssueDrawCommandsStart → SwapBuffers`) tampak tebal/bergerigi meski `dumpsys gfxinfo` mencatat `0/336` jank.
- **Akar masalah:** `init.mt6781.power.rc` menyetel `/sys/kernel/ged/hal/custom_boost_gpu_freq` ke `56` (`300 MHz`, OPP terendah) dan `powerhint.json` tidak menaikkan floor GPU saat sentuh/swipe/launch, sehingga GPU bolak-balik di `300 MHz ↔ 986 MHz`.
- **Uji A/B live (`Launcher3`, 120 frame swipe):**
  - `OPP 56` (`300 MHz`): `AVG red=1.51 ms`, `AVG orange=2.24 ms`, `AVG tot=4.52 ms`, `MAX tot=6.79 ms`.
  - `OPP 40` (`560 MHz`): `AVG red=1.48 ms`, `AVG orange=1.34 ms`, `AVG tot=3.57 ms`, `MAX tot=4.96 ms`.
  - `OPP 30` (`703 MHz`, dipilih): `AVG red=1.52 ms`, `AVG orange=1.13 ms` (**`-50%`**), `AVG tot=3.40 ms` (**`-25%`**), `MAX tot=6.13 ms`.
  - `OPP 15` (`880 MHz`): `AVG red=1.53 ms`, `AVG orange=1.00 ms`, `AVG tot=3.28 ms`, `MAX tot=5.67 ms`.
- **Implementasi (`af7f85e`):** menambahkan node `GPUMinFreqOPP` (`/sys/kernel/ged/hal/custom_boost_gpu_freq`, label `u:object_r:sysfs_ged:s0`, sudah diizinkan di `hal_power_default.te`, `DefaultIndex=1` / `56` saat idle) pada `INTERACTION` (`1000 ms`) dan `LAUNCH` (`3000 ms`) dengan nilai `30` (`703 MHz`). Idle tetap turun ke `300 MHz`.

## Update 2026-12-26 — `GPUMinFreqOPP` `OPP 0` (`1004 MHz`) & `pm.dexopt.install=speed`
- **Temuan live (`ASALE37681000041`):** `/vendor/etc/powerhint.json` yang terpasang belum berisi `GPUMinFreqOPP` (`custom_boost_gpu_freq=56` / `300 MHz`) dan `pm.dexopt.install` masih `speed-profile`.
- **A/B `Launcher3` app drawer open/close (`3×` swipe up/down, `240` frame, `60Hz`):**
  - `OPP 56` (`300 MHz`): `p50/p90/p95/p99 = 6/9/10/14 ms`, `AVG swap(org)=3.08 ms`, `MAX swap(org)=10.71 ms`, `AVG gpu=4.91 ms`, `AVG tot=7.72 ms`.
  - `OPP 30` (`703 MHz`): `p50/p90/p95/p99 = 5/8/9/11 ms`, `AVG swap(org)=2.46 ms`, `MAX swap(org)=5.32 ms`, `AVG gpu=4.28 ms`, `AVG tot=7.11 ms`.
  - **`OPP 0` (`1004 MHz`):** `p50/p90/p95/p99 = 5/7/7/10 ms`, `AVG swap(org)=1.72 ms` (**`-44%`**), `MAX swap(org)=4.13 ms` (**`-61%`**), `AVG gpu=3.50 ms` (**`-29%`**), `AVG tot=6.26 ms` (**`-19%`**).
  - Menambah `DRAMBoost=0` dan CPU max (`E_MAX_ALL`) tidak menghapus sisa spike `pre_draw ~10–12 ms` / `draw ~6–8 ms` saat warm app open/close di `Launcher3` (kerja main-thread/layout animasi `QuickstepLauncher`).
- **A/B `KernelSU-Next` (Jetpack Compose, cold launch + swipe, `kqvdie.zeykvw.hpbcyd`):**
  - Before (`[status=verify]` + GPU `300 MHz`): `3.51% (4/114)`, `p50/p90/p95/p99 = 7/15/29/150 ms`, `Slow UI=4`, `Slow bitmap=1`, `Slow issue=3`.
  - `cmd package compile -m speed -f` + GPU `300 MHz`: `1.46% (2/137)`, `p50/p90/p95/p99 = 5/9/11/65 ms`, `Slow UI=2`, `Slow bitmap=0`, `Slow issue=0`, GPU `p90/p95/p99 = 7/7/8 ms`.
  - `cmd package compile -m speed -f` + GPU `1004 MHz` (`OPP 0`): `1.46% (2/137)`, **`p50/p90/p95/p99 = 5/7/9/65 ms`**, `Slow UI=2`, `Slow bitmap=0`, `Slow issue=0`, GPU **`p50/p90/p95/p99 = 2/3/4/5 ms`**.
- **Implementasi:**
  - `configs/power/powerhint.json`: `GPUMinFreqOPP` `Values=["0","30","56"]` (`DefaultIndex=2` / `300 MHz` idle); `LAUNCH` (`3000 ms`) & `INTERACTION` (`1000 ms`) → `"0"` (`1004 MHz`); `EXPENSIVE_RENDERING` → `"30"` (`703 MHz`, tanpa mengunci tegangan puncak pada sesi panjang).
  - `configs/props/system.prop`: menambahkan `pm.dexopt.install=speed` agar app user yang baru di-install tidak jatuh ke `verify`.

## 2026-12-26 — A/B drawer QuickstepLauncher

### Burst lima aplikasi

**CPU, ADPF, DVFS dan tekanan memori (26 Des, setelah patch VSYNC).**
Empat trace Perfetto 8,5 s per profil, masing-masing lima siklus aplikasi,
urutan ABBA, thermal 0. Kolom tunggu menghitung token late App Deadline
Missed dengan irisan >2 ms pada satu interval runnable (`R`/`R+`) main
thread atau RenderThread proses yang sama. Ini korelasi, bukan atribusi.

| Profil | SF late/drop/total | Token stuffing | Miss | Tunggu >2 ms |
|---|---|---:|---:|---:|
| Vendor | 0/0/956 | 168 | 40 | 3 |
| Vendor + UclampMin_Low 100 | 1/0/952 | 187 | 45 | 3 |
| Vendor dipulihkan | 0/0/970 | 187 | 43 | 5 |
| JSON tree dengan hint GPU | 0/2/958 | 156 | 43 | 0 |

P99 interval runnable SF main 0,083–0,095 ms pada tiga profil pertama;
main lima aplikasi 1,60/2,08/2,28 ms, RenderThread 0,79/0,88/0,88 ms.
Outlier 73,65 ms RenderThread Jam tidak beririsan dengan frame proses.
Trace ADPF menunjukkan vote LOAD_UP/RESET sampai 512; `PowerHintSession.cpp`
membatasi durasi vote, LOAD_DOWN memakai batas bawah. Tidak membuktikan
penulis setiap perubahan clamp. Pertahankan Low 0.

Selama 12 burst pertama, MemAvailable minimum 4.531.280 KiB dari sampel
awal/akhir, tanpa major fault atau swap masuk/keluar baru. Delta PSI some
memori 1 µs, I/O 28.922 µs. Belum mencakup kondisi RAM hampir habis.

Counter frekuensi GPU tidak muncul di trace. Sampling GED ~10 ms untuk
20 transisi per konfigurasi (vendor → tree → tree → vendor): sejak perintah
ADB di perangkat sampai pertama terbaca ≥703 MHz, median/P95 110/210 ms
→ 85/110 ms. Termasuk waktu dispatch, bukan latensi hardware atau layar.
Tidak menambah boost. Mount dilepas, hash vendor awal dan Low 0 terverifikasi.

**Koreksi interpretasi FrameTimeline (26 Des).** Di 28 trace (7 profil ×
4 burst), kelompokkan `actual_frame_timeline_slice` per trace dan `layer_name`
seperti `%SnapshotStartingWindow%leash%`. Semua 139 kelompok memiliki satu
`surface_frame_token` untuk beberapa `display_frame_token`. Dari 1.470 token
display yang dihitung per kelompok, 1.317 slice berlabel Buffer Stuffing.
Contoh di `system_server`: satu token surface untuk sepuluh presentasi
berjarak ~16,6 ms. Label ini tidak cukup untuk menyimpulkan antrean GPU.

`SurfaceAnimationRunner.startAnimationLocked` menangkap ID awal untuk seluruh
update. Patch `frameworks_base/0002` membaca VSYNC Choreographer saat transaksi
diterapkan. `vendorsetup.sh`, reverse check, build `services.core.unboosted`
dan pemeriksaan bytecode lolos. SHA-256 JAR/ART/ODEX/VDEX lama di Soong
cocok dengan HP. Build final 58/58, bind sementara keempat file, restart
Zygote, verifikasi `services.jar` di namespace system_server (`c0c3ce74`).
Empat burst, 20 siklus, thermal 0: 18 animasi snapshot, 191 token surface
untuk 191 token display per kelompok, 0 label Buffer Stuffing pada snapshot.
Pembanding `afterhal`: 20 animasi, 188 label dari 210 frame. Semua layer
digabung: 273 → 204 token stuffing, App Deadline Missed 41 → 44, drop SF
0/956 → 1/1002. Atribusi terkoreksi; peningkatan visual belum terbukti.
Mount dilepas, proses tetap memetakan build uji hingga restart. BCR mengalami
NPE saat startup seperti sebelum patch; Bluetooth ON, boot selesai.

**Power HAL dan ART, 26 Des.** Empat burst per profil setelah pemanasan,
urutan ABBA, thermal 0. Tanpa override manual GPU. Token unik per trace,
kolom layer hanya `Late Present`, dapat tumpang tindih.

| Konfigurasi | Drop SF / token | Buffer Stuffing | App Deadline Missed |
|---|---:|---:|---:|
| Vendor awal | 1/976 | 291 | 44 |
| JSON tree, minimum interaksi 100 ms | 1/957 | 295 | 40 |
| JSON tree, minimum 350 ms | 1/961 | 297 | 43 |
| Minimum 100 ms, INTERACTION OPP 30 | 1/963 | 308 | 44 |
| Vendor dipulihkan | 0/956 | 273 | 41 |

Bind JSON sementara + restart Power HAL. Floor aktual berubah 0→30→56.
`INTERACTION` tercatat 75 kali untuk kedua minimum; durasi agregat
4.950→16.505 ms tanpa perbaikan konsisten. Pertahankan 100 ms. Hash vendor
awal dipulihkan, PID SF/system_server stabil. Uji Files saja, token layer
`App Deadline Missed` / token Files: verify 15/78, speed 12/77, verify
12/83. Efek speed tidak terisolasi. Filter kembali verify (reason cmdline).

Uji lanjutan OPP 56, empat burst per profil setelah pemanasan, thermal 0.
`debug.sf.disable_backpressure=1` → `0`: SF drop 2/1007 → 1/970,
late SF 0 → 0, token SF dengan layer Buffer Stuffing 291 → 281,
App Deadline Missed 39 → 39. Tidak ada perbaikan konsisten; pulihkan `1`.

Enam trace Perfetto 8,5 s, dua urutan acak berpasangan per floor (56/30/0 lalu 0/30/56). Kalkulator, Jam, Files, Etar, Twelve via MAIN/LAUNCHER, tunggu 480 ms, cek fokus, HOME, tunggu 320 ms. Pemanasan dengan dialog izin dikeluarkan. Thermal 0. Ini mencakup task yang sudah hidup.

| OPP | Token SF selesai | Late SF | Drop SF | Token layer late dengan Buffer Stuffing | Dengan App Deadline Missed |
|---|---:|---:|---:|---:|---:|
| 56 | 503 | 0 | 0 | 131 | 22 |
| 30 | 507 | 0 | 2 | 154 | 23 |
| 0 | 498 | 0 | 0 | 143 | 26 |

Hitung `distinct display_frame_token` per trace dan kategori (dapat tumpang tindih), pisahkan SF dari layer. 257 dari 428 token Buffer Stuffing melibatkan nama layer `leash`. Belum terlihat manfaat konsisten dari floor tinggi; tidak menyamakan keterlambatan layer dengan drop display.

### Uclamp dan tiga GPU floor

`ro.surface_flinger.uclamp.min=165`, tetapi main thread SF idle terbaca 0, saat swipe pernah 512 lalu 0. Set manual 328 terbaca sebelum swipe dan kembali 0 pada sampel ~50 ms. Sesi ADPF SF aktif, rentang 0–512; penulis terakhir belum ditelusuri. Ini tidak menguji properti boot 328.

Timing 20+27,6 ms, 12 blok per kecepatan, dua siklus per blok, empat blok per OPP, thermal 0. Delta jank Quickstep OPP 56/30/0: 0/1663, 0/1670, 0/1666. P95 IntendedVsync → FrameCompleted (ms, buffer maksimum 120 frame/blok):

| Swipe | 56 | 30 | 0 |
|---|---:|---:|---:|
| 110 ms | 11,14 | 9,89 | 8,99 |
| 220 ms | 10,98 | 9,58 | 8,65 |
| 600 ms | 11,12 | 8,44 | 7,91 |

Median presentasi ~47,60 ms di semua kombinasi. Floor bukan frekuensi konstan. Uji awal 600 ms dibuang karena drawer tetap terbuka; ulangi swipe turun y=330→2200 dan cek Normal tiap siklus. GPU kembali 56. Tidak ada bukti pengurangan jank lewat kenaikan floor di sini.

### Uji lanjutan durasi SF (26 Des)

Setel late/early/earlyGl sementara, HWC minimum tetap 23 ms. Setiap profil memakai protokol drawer di bawah. Per kolom urutan OPP 56 / 0, jank dari delta counter window Quickstep, presentasi dari 456 sampel valid per OPP.

| App + SF (ms) | Jank baru | Median presentasi (ms) | P95 presentasi (ms) |
|---|---|---|---|
| 16 + 16 | 1 / 18 | 32,00 / 32,00 | 48,59 / 48,60 |
| 20 + 12 | 9 / 1 | 48,59 / 48,59 | 48,63 / 48,62 |
| 20 + 27,6 dipulihkan | 1 / 0 | 47,60 / 47,60 | 64,18 / 47,63 |

Kedua kandidat ditolak. Variasi baseline setelah restart membatasi atribusi. Tiga restart SF memicu restart Zygote dan masing-masing satu abort inisialisasi Bluetooth AIDL, termasuk saat rollback; Bluetooth kembali ON. Hindari restart berulang. [Fleur 45289f6](https://github.com/mt6781-devs/android_device_xiaomi_fleur/blob/45289f6f6e94fc90870d27477d42a89c735fcff5/vendor.prop#L215) memakai offset app +8,4 / SF −10,933333 ms, ekuivalen nominal 14 + 27,6 ms menurut konversi `VsyncConfiguration.cpp` pada 60 Hz. Jangan campur offset dan durasi.

### Uji timing Fleur

Dua putaran protokol yang sama, hanya app 14 ms, SF 27,6 ms; fase live +8,400001/−10,933333 ms. Uclamp dan HWC tetap X670. Thermal 0 di 16 blok. Median presentasi 41,59–41,60 ms; P95 OPP 56/0 masing-masing 58,16/41,63 lalu 41,62/58,17 ms. Delta jank Quickstep 4/990 lalu 1/989. Selang presentasi 25–100 ms: 51/1.760 vs 22/1.759 pada dua pengukuran 20+27,6 ms (jank 1/1.996); jeda antar-frame saja tidak membuktikan deadline miss. Tolak untuk default. Rollback terverifikasi. Bluetooth tanpa koneksi dimatikan sebelum kedua restart dan diaktifkan lagi sesudahnya; tidak ada fatal signal baru.

### Baseline awal

X670 slot A, BP4A.251205.006, OpenGL. Vendor sama dengan staging, belum memuat `GPUMinFreqOPP`. Uji floor manual 56/0/0/56 dua putaran, dua siklus buka/tutup per blok (swipe 220 ms), status thermal 0. Floor kembali ke 56. Ini tidak menguji durasi hint HAL.

| OPP | Frame Quickstep tersimpan | P95 IntendedVsync → FrameCompleted | P95 SwapBuffers → GpuCompleted | P95 IntendedVsync → DisplayPresentTime |
|---|---:|---:|---:|---:|
| 56 | 480 | 14,09 ms | 8,53 ms | 47,64 ms |
| 0 | 480 | 12,17 ms | 6,51 ms | 47,63 ms |

Pisahkan Taskbar; buffer menyimpan 120 frame per blok, 114 dengan waktu presentasi valid. Jank Quickstep bertambah 0 dari 1.002 frame. Selang presentasi 25–100 ms: 4/440 vs 4/439 pasangan valid dengan selang positif <100 ms. Belum ada bukti perbaikan pacing. Kolom `AVG gpu` lama mulai dari `IssueDrawCommandsStart`, berbeda dari estimasi HWUI di `FrameInfo.h:186–190`.

Perfetto 6 detik, floor 56: nama proses kosong, cocokkan PID live dan layer Quickstep, hubungkan token surface ke awal jadwal aplikasi dan token display ke akhir frame SF. Dari 91 frame, 89 tepat waktu (rata-rata aplikasi selesai 8,23 ms, target tampil 47,58 ms, aktual 47,51 ms), dua lebih awal (`Prediction Error`, `SurfaceFlinger Scheduling`), nol terlambat. `dumpsys SurfaceFlinger` menunjukkan anggaran 20 ms aplikasi + 27,6 ms SF sesuai `configs/props/system.prop:35–42`. Ini jadwal pipeline, bukan ukuran latensi sentuh. Belum menguji anggaran lebih pendek.

### Validasi build bacon terintegrasi (26 Des)

X670 slot `_a`, `BP4A.251205.006`, incremental `1798289107`, setelah flash
`bacon` penuh dan format data. `sys.boot_completed=1`, SELinux `Enforcing`,
`ro.boot.verifiedbootstate=green`, tanpa override mount (`/proc/1/mountinfo`
cocok 0). SHA-256 live cocok dengan staging `out/target/product/X670`:
`services.jar` `c0c3ce74…`, ART/ODEX/VDEX `a80f8600…`/`08642b6a…`/`c564ad7a…`,
Bluetooth HAL `d446ff8c…`, `powerhint.json` `c87c3445…`; tiga file framework
memakai hash pasangannya. `ro.zygote=zygote64`, linker ARM32 tersedia,
`ro.build.version.security_patch=2026-12-01`. Bluetooth HAL PID 938 bertahan
saat enable/disable dan mencetak `Bluetooth remote service has died` tanpa
abort; crash buffer 0. `debug.sf.enable_adpf_cpu_hint=true`,
`debug.hwui.use_hint_manager=true`, `vendor.powerhal.interaction.min=100`,
`debug.sf.disable_backpressure=1`, durasi SF 20+27,6 ms; sesi ADPF HWUI aktif
dengan `UclampMin_Low=0`, `GPUMinFreqOPP` idle 56, saat interaksi 0 lalu
kembali 56; `EXPENSIVE_RENDERING`/`INTERACTION`/`LAUNCH` terhitung di Power
HAL. `pm.dexopt.first-boot=install=speed`; lima aplikasi uji terkompilasi
`status=speed reason=first-boot`. Satu kegagalan non-fungsional background
dexopt: `MtkGbaService.apk` ditolak `dex2oat` (`header size 112 vs 120`), tanpa
crash dan paket tetap terpasang.

- Drawer 8 siklus buka/tutup: 0 jank dari 980 frame delta Quickstep, thermal 0,
  floor kembali 56.
- Burst lima aplikasi pasca-format (warm-up + 4 blok Perfetto 8,5 dtk):
  blok warm-up `b0` sempat mencatat 42 SF `Late Present` (`Display HAL`/
  `Unknown Jank`, counter missed +51). Pengulangan segera setelahnya (4 blok,
  950 frame) dan seluruh blok `b0`–`b4` putaran kedua memberi SF late/drop 0,
  layer Buffer Stuffing 0, App Deadline Missed 6–13/blok. Counter kumulatif
  SF tetap 132 pada putaran kedua.
- Trace drawer+Recents/Quick Settings 2 siklus: 302 frame SF, 0 late/drop,
  layer stuffing/app miss 0; Settings scroll 8 swipe: 281 frame SF, 0 late/drop,
  gfxinfo 1/299 jank kumulatif (0,33%). Snapshot layer di burst memakai satu
  token VSYNC per layer (`snapshot_reused=0`).
- Soak multitasking 3 menit (54 siklus drawer, lima aplikasi, Settings,
  Recents, QS, kamera TranssionCamera): SF missed tetap 134, thermal 0, suhu
  baterai 29–30 °C, MemAvailable 4,85–5,23 GB, crash 0, floor 0/56 berulang.
  Kamera stock membuka Device 0 tanpa crash; Wi-Fi scan menemukan 2 AP; RIL
  `LOADED,LOADED` dengan SIM1 LTE home dan SIM2 GSM home; fuel gauge 100%;
  `fuelgauged_nvram` berhenti normal sebagai oneshot. Aperture meminta izin
  kamera pertama (normal pasca-format).

Belum diuji: soak 15–30 menit dengan suhu awal setara, discharge/deep sleep
tanpa USB (baterai masih full charging), kalibrasi fuel gauge saat discharge,
pairing/A2DP/SCO Bluetooth, volume earpiece panggilan, dan tes `kpoc_charger`.

## Update 2026-12-27 — First-Boot Dex2oat All-Core & CPU Boost (`pm.dexopt.first-boot=speed` dipertahankan)
- **Gejala:** first boot setelah sideload `user` build + format `/data` sangat lama.
- **Temuan:**
  - `configs/props/system.prop` mengunci `dalvik.vm.{boot,image}-dex2oat-threads=6` dan `dalvik.vm.{boot,image}-dex2oat-cpu-set=0,1,2,3,4,5` sehingga 2 big core Cortex-A76 (CPU 6–7) tidak ikut dipakai saat boot, sambil tetap menjalankan `pm.dexopt.first-boot=speed` (dengan `WITH_GMS=true`).
  - `rootdir/etc/init/hw/init.mt6781.power.rc` belum memberi boot-time CPU boost (`scaling_min_freq`) sebelum `sys.boot_completed=1`.
  - Source AOSP: `art/artd/artd.cc:2111-2124` dan `frameworks/native/cmds/installd/run_dex2oat.cpp:295,314` meneruskan `dalvik.vm.boot-dex2oat-{cpu-set,threads}` saat `PriorityClass::BOOT`; `frameworks/base/core/jni/AndroidRuntime.cpp:1074-1076` membaca `dalvik.vm.image-dex2oat-{threads,cpu-set}`; default AOSP `runtime_libart.mk:114` adalah `pm.dexopt.first-boot?=verify`.
- **Perubahan (keputusan: tetap `pm.dexopt.first-boot=speed`):**
  - `configs/props/system.prop`: naikkan `dalvik.vm.{boot,image}-dex2oat-threads=8` dan `dalvik.vm.{boot,image}-dex2oat-cpu-set=0,1,2,3,4,5,6,7` (runtime `dalvik.vm.dex2oat-*` tetap `6` / `0..5`).
  - `rootdir/etc/init/hw/init.mt6781.power.rc`: tambah boost sementara `policy0/scaling_min_freq 2000000` dan `policy6/scaling_min_freq 2050000` di `on early-init`, `clkgate_enable 0` di `on init`, lalu reset `scaling_min_freq 0` di `on charger` dan `on property:sys.boot_completed=1` (`clkgate_enable 1` sudah ada di `sys.boot_completed=1`).
- **Belum diuji:** waktu first boot nyata pasca-format `/data` dengan build baru yang memuat perubahan ini.

## Update 2026-12-31 — Install Dexopt (`pm.dexopt.install=speed-profile` + 8 core)
- **Gejala:** install `com.google.android.youtube` (APK `217 MB` + `base.dm`) memakan **~68,5 detik** antara `PackageManager: No required verifiers` (`15:49:07.053`) dan `installation completed` (`15:50:15.528`), menghasilkan `base.odex` `217 MB` + `base.vdex` `71 MB` (`reason=install-dm`, `status=speed`).
- **Akar masalah:** `pm.dexopt.install=speed` memicu full AOT saat install dan `dalvik.vm.dex2oat-cpu-set=0,1,2,3,4,5` mengunci `dex2oat` hanya di 6 core LITTLE (`policy0`). Di perangkat, `dalvik.vm.dex2oat-threads` juga teramati `8` (berebut 6 core).
- **Benchmark live (`cmd package compile -f -m <filter> com.google.android.youtube`):**
  | Filter | `cpu-set` | `threads` | Waktu | `base.odex` | `base.art` | `base.vdex` |
  |---|---|---|---:|---:|---:|---:|
  | `speed` (baseline install logcat) | `0..5` | `8` | ~68,5 s | 217 MB | — | 71 MB |
  | `speed` | `0..7` | `8` | 36,68 s | 217 MB | — | 71 MB |
  | `speed-profile` | `0..5` | `8` | 14,17 s | 26 MB | 4,2 MB | 71 MB |
  | `speed-profile` | `0..7` | `8` | **7,55 s** | 26 MB | 4,2 MB | 71 MB |
  | `verify` | `0..5` | `8` | 2,08 s | 545 KB | — | 71 MB |
- **Perubahan:** `configs/props/system.prop` mengubah `pm.dexopt.install=speed-profile`, `dalvik.vm.dex2oat-threads=8`, dan `dalvik.vm.dex2oat-cpu-set=0,1,2,3,4,5,6,7`. `pm.dexopt.first-boot=speed` tetap dipertahankan.
- **Status:** diuji live lewat `resetprop` (`speed-profile` + `0..7` memangkas compile YouTube **~68,5 s → 7,55 s**, hemat ~187 MB OAT); menunggu rebuild/flash `system.img` agar persisten.

## Update 2027-01-02 — Dynamic DRAM DVFSRC Governor (`dram_governor`)
- **Gejala:** benchmark DevCheck (`flar2.devcheck`) hanya **+6–7%** di atas median Infinix NOTE 12 (`1.337`) meski CPU (`2000/2050 MHz`) dan GPU (`1004 MHz`, OPP 0) sudah mencapai clock maksimum tanpa throttle `scaling_max_freq`.
- **Akar masalah:**
  - Selama beban CPU/campuran (`487–724%`), DVFSRC hanya di `819–1534 MHz` (`Vcore 650 mV`) dan `dram_ctrl/ddr` tetap `-1`.
  - In-kernel `/proc/cm_mgr/dbg_cm_mgr` tidak aktif (`diff/cnt/max/avg = 0/0/0/0`, `cm_mgr_loop_count = 0`, bahkan dengan `cm_mgr_loading_enable=1` & `cm_mgr_perf_force_enable=1`).
  - `DRAMBoost` di `configs/power/powerhint.json` sebelumnya hanya di `LAUNCH` (3s) dan `INTERACTION` (1s), dan `EXPENSIVE_RENDERING`/`GAME_LOADING`/`FIXED_PERFORMANCE` tidak dikirim oleh aplikasi/benchmark biasa.
  - Selain itu, saat `LAUNCH`/`INTERACTION` berakhir, `libperfmgr` menulis `-1` ke `/proc/perfmgr/boost_ctrl/dram_ctrl/ddr` sehingga governor yang hanya menulis `"0"` saat transisi akan kehilangan boost (terbukti di Run G vs Run H dengan `REASSERT`).
- **A/B Benchmark DevCheck (vs median stock `1.337`):**
  | Run | Konfigurasi | Overall | CPU | MEMORY | DISK | GPU | Idle DDR / Vcore |
  |---|---|---:|---:|---:|---:|---:|---|
  | B | `dvfsrc_force_vcore_dvfs_opp=0` (pin) | 1.531 (+14,5%) | 2.234 | 1.461 | 4.238 | 398 | 4266 MHz / 800 mV |
  | C | `powerhint.json` (`DRAMBoost` +3 hint) | 1.432 (+7,1%) | 2.154 | 1.279 | 4.013 | 380 | 819 MHz / 650 mV |
  | D | `cpuset` `system-background`/`restricted` = `0-3` | 1.410 (+5,5%) | 2.127 | 1.260 | 3.933 | 375 | 819 MHz / 650 mV |
  | E | `sda/queue/scheduler` = `none` | 1.438 (+7,6%) | 2.176 | 1.299 | 3.976 | 381 | 819 MHz / 650 mV |
  | F | `dram_governor` v1 (`200 ms`, `cpu>=25%`, `hold=1500 ms`) | 1.494 (+11,7%) | 2.219 | 1.405 | 4.022 | 398 | 819 MHz / 650 mV |
  | G | `dram_governor` v2 (`100 ms`, `cpu>=12%`, `hold=2500 ms`, tanpa reassert) | 1.459 (+9,1%) | 2.171 | 1.301 | 4.053 | 396 | 819 MHz / 650 mV |
  | **H** | **`dram_governor` v3 (`200 ms`, `cpu>=12%`, `gpu>=20%`, `hold=2000 ms`, + `REASSERT`)** | **1.541 (+15,3%)** | **2.277** | **1.494** | **4.240** | **391** | **819 MHz / 650 mV** |
- **Implementasi permanen:**
  - `configs/power/powerhint.json`: tambah `DRAMBoost` (`"0"`, `Duration: 0`) di `FIXED_PERFORMANCE`, `EXPENSIVE_RENDERING`, dan `GAME_LOADING`.
  - `vendor/TranssionParts/dram_governor/` (`Android.bp`, `dram_governor.c`, `dram_governor.rc`): C11 murni (hanya link `libc`), dijalankan sebagai `user system` / `group system` saat `sys.boot_completed=1`, membaca `/sys/module/ged/parameters/gpu_loading` (`0644 sysfs_ged`), `/proc/stat`, `/proc/diskstats`, `/sys/class/leds/lcd-backlight/brightness`, serta menulis & me-reassert `/proc/perfmgr/boost_ctrl/dram_ctrl/ddr`.
  - `vendor/TranssionParts/sepolicy/vendor/dram_governor.te` + `file_contexts`, dan `device.mk` (`dram_governor`).
- **Status:** ter-flash di `vendor.img` dan terverifikasi live (`boot_completed=1`, `Enforcing`, `vendor.dram_governor` `running` PID `3064`, `user system`, domain `u:r:dram_governor:s0`, binary `14.456 B`, hash `/vendor/etc/powerhint.json` `f1d17bd3…` cocok, **0 AVC denial**, crash buffer kosong). Skor DevCheck pasca-flash: **`1.529` (`+14,4%` vs median stock `1.337`)** — CPU `2.257`, MEMORY `1.471`, DISK `4.213`, GPU `391`; saat idle kembali `DDR 819 MHz / Vcore 650 mV / dram_ctrl=-1`. Uji deep sleep/discharge semalaman `pending`.

## Update 2027-01-02 — Thermal & Gaming Tuning (`powerhint.json`, `init.mt6781.power.rc`, 3-tier `dram_governor`, DT2W `ResetOnInit`)
- **Gejala:** perangkat cepat panas saat memutar video dan bermain game ringan (`mtktscpu 50–61 °C`, `mtktsAP 44.6 °C`, `mtktswmt 48.0 °C`, `mtktspmic 46.4 °C`, `battery 39.0 °C`), dan kedua cluster CPU menghabiskan ~28–31% total uptime (60.7% / 62.6% selama match) terkunci di `2.00 / 2.05 GHz`. Selain itu DT2W mati setelah restart `vendor.power-hal-aidl` karena `DoubleTapToWake` memakai `"ResetOnInit": true, "DefaultIndex": 0` (`"cc2"` = OFF).
- **Akar masalah:**
  - `powerhint.json`: `INTERACTION` (`1000 ms`) & `LAUNCH` (`3000 ms`) mengunci `GPUMinFreqOPP=0` (`1004 MHz / 1.35 W`), `PerfservCpuFreq` (`1.80/1.923` & `2.00/2.05 GHz`, menyebabkan `PPM_POLICY_USER_LIMIT` priority 64 menimpa `PPM_POLICY_THERMAL` priority 1), dan `DRAMBoost=0`. Sebagai pembanding referensi GitHub (`mt6781-devs/android_device_xiaomi_fleur`, `realme-mt6781-dev/android_device_realme_spaced`), keduanya tidak mengunci `GPUMinFreqOPP=0` ataupun `PerfservCpuFreq` pada `INTERACTION` (`58 ms` / `120 ms`).
  - `dram_governor.c` lama bersifat biner dengan `CPU_THRESH_PCT=12%`, sehingga mengunci `dram_ctrl/ddr=0` (`4266 MHz @ 800 mV`) hampir terus-menerus selama video/game.
  - `init.mt6781.power.rc`: `system-background` masih `0-7`, `schedutil` `500/20000`, `loading_base_dvfs_step` belum diset (`0`), dan `usrtch` memaksa `touch_opp 0` / `cluster_opp 0/1 0`.
- **Eksperimen otomatis (full `2.00/2.05 GHz` unlocked, beban stabil 30 s):**
  | Config | Score | CPU Avg | CPU Peak | Δ Skin/AP | PMIC Peak |
  |---|---:|---:|---:|---:|---:|
  | A: baseline (`dram_gov` lama, `500/20000`, GED `step=0`) | `953` | `64.7 °C` | `68.6 °C` | `+2.5 °C` | `49.4 °C` |
  | G2: `ddr=0` + `schedutil 1000/15000` + GED `step=4` | **`978`** | `63.1 °C` | `67.0 °C` | `+2.1 °C` | **`47.6 °C`** |
  | G1: `ddr=1` (`3094 MHz @ 700 mV`) + `schedutil 1000/15000` + GED `step=4` | `921` | **`62.2 °C`** | **`65.1 °C`** | `+2.1 °C` | **`47.6 °C`** |
- **Hasil match nyata (before vs after):**
  | Sensor | Match 1 (Baseline) | Match 3 (Full + 3-tier `dram_gov` v2) | Selisih |
  |---|---:|---:|---:|
  | `mtktsAP` (skin/PCB) | `44.6 °C` | **`42.1 °C`** | **`-2.5 °C`** |
  | `mtktsbtsmdpa` | `44.5 °C` | **`42.0 °C`** | **`-2.5 °C`** |
  | `mtktswmt` | `48.0 °C` | **`43.0 °C`** | **`-5.0 °C`** |
  | `mtktspmic` | `46.4 °C` | **`44.0 °C`** | **`-2.4 °C`** |
  | `mtktscpu` | `49.7–50.8 °C` | **`47.4 °C`** | **`-2.3 s/d -3.4 °C`** |
  | `battery` | `39.0 °C` | **`38.0 °C`** | **`-1.0 °C`** |
- **Perubahan persisten:**
  - `configs/power/powerhint.json`: `INTERACTION` `120 ms` (`1275000`/`1169000`, tanpa `GPUMinFreqOPP`/`DRAMBoost`/`PerfservCpuFreq`), `LAUNCH` `1500 ms` (tanpa `GPUMinFreqOPP`/`PerfservCpuFreq`), `EXPENSIVE_RENDERING` tanpa `DRAMBoost` (`GPUMinFreqOPP=30` tetap), dan `DoubleTapToWake` `"ResetOnInit": false`.
  - `rootdir/etc/init/hw/init.mt6781.power.rc`: `system-background/cpus 0-3`, `schedutil` `1000/15000`, `loading_base_dvfs_step 4`, `usrtch` `touch_opp 9` / `cluster_opp 0 9` / `cluster_opp 1 10`. `clctm` dan `tzcpu` tetap stock (uji H3 `clctm 65/55` + `tzcpu 58/50` tidak mengungguli Match 3 pada match nyata).
  - `vendor/TranssionParts/dram_governor/dram_governor.c`: 3-tier dinamis (`POLL_ON_MS=300`, `HOLD_MS=2000`; Tier 1 `ddr=1` `3094 MHz @ 700 mV` saat `CPU>=25%`/`GPU>=30%`/`IO>=256 sec`/`IOPS>=32`; Tier 2 `ddr=0` `4266 MHz @ 800 mV` saat `CPU>=45%`/`GPU>=60%`/`IO>=2048 sec`/`IOPS>=128`).
- **Status:** terverifikasi live via bind mount (`dram_governor` dari `/tmp` `5e11f3ac…`, `u:r:dram_governor:s0`, 3 tier terverifikasi; `powerhint.json` tervalidasi JSON; DT2W terverifikasi `fts_gesture_suspend:Enter into gesture(suspend) successfully`). Rebuild/flash `vendor.img` `pending`.
