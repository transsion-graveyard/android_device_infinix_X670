# 027 — Performance Tuning (SurfaceFlinger, PowerHAL, Kernel, Affinity 6+2)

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
   - Patch minimal di `android_util_Process.cpp` (sedang di-bind-mount sementara ke `/system/lib64/libandroid_runtime.so`) mendeteksi cluster secara dinamis sekali per proses dari `cpuinfo_max_freq` (`small={0..5}`, `big={6,7}`).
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
- Patch minimal `frameworks/base/core/jni/android_util_Process.cpp` disimpan di [patches/frameworks_base/0001-Process-detect-big-little-clusters-dynamically.patch](../patches/frameworks_base/0001-Process-detect-big-little-clusters-dynamically.patch) dan saat ini di-bind-mount sementara di `/system/lib64/libandroid_runtime.so` (masuk permanen saat rebuild `system.img`).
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
