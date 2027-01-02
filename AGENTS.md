# AGENTS.md — Infinix X670 Device Tree

Panduan singkat dan terstruktur untuk agen AI maupun kontributor yang bekerja pada `android_device_infinix_X670`.

## 1. Alur Kerja (Satu Layanan per Iterasi)

**Mulai dari [docs/028-debug-workflow.md](docs/028-debug-workflow.md)** untuk melanjutkan debug X670. Panduan mencakup urutan baca, status build vs perangkat, protokol A/B, [SQL Perfetto](docs/028-frametimeline.sql), rollback dan checklist sebelum rilis. Baca [027](docs/027-performance-tuning.md) untuk hasil eksperimen.

1. **Identifikasi.** Cek `git status --short`, `docs/021-charter-validation.md`, dan dokumen subsistem terkait. Pastikan produk `X670`, slot aktif, dan build yang terpasang; jangan gunakan ulang transport ID lama. Bedakan checkout lokal, working tree ROM, staging `out/`, image, overlay, dan file yang dilihat proses.
2. **Buktikan gejala.** Telusuri dari lapisan terendah: node kernel & izin → ELF/linker → init `.rc` → VINTF & registrasi HAL → service framework → UI → fungsi nyata. Berhenti pada lapisan pertama yang gagal. `pm list features` dan status `running` saja tidak membuktikan fungsi.
3. **Uji satu hipotesis.** Tulis prediksi sebelum mengedit. Bandingkan dengan device tree referensi, source ROM aktual, dump stock, dan perilaku hardware. Laporkan error pertama, bukan error turunannya. Periksa AVC denial walau mode Permissive; jangan membuat aturan SELinux luas dari satu denial.
4. **Pilih eksperimen termurah.** Pisahkan build, transfer, deploy, dan reboot. Bandingkan hash binary/lib/rc/VINTF antara `out/target/product/X670/vendor/` dan perangkat. Untuk uji sementara `ro.*` (mis. `ro.lmk.*`), pakai `resetprop` (`/data/adb/ksu/bin/resetprop` bila KernelSU terpasang) + trigger reload layanan terkait (mis. `setprop lmkd.reinit 1`) sebelum memilih flash. Gunakan bind mount untuk uji sementara atau overlay persisten untuk file baru; flash hanya jika jalur file tidak memadai (APEX multilib, SELinux boot policy, atau overlay tidak cukup). Bersihkan override uji setelah selesai.
5. **Verifikasi.** Ulangi probe yang sama, cek `sys.boot_completed=1`, crash buffer, kestabilan PID, dan fungsi sebelumnya. Catat hasil negatif juga. Filter log berdasarkan subsystem dan jangan menyalin log penuh ke repo.
6. **Sebelum reboot/flash.** Pastikan backup sesuai build & slot dengan SHA-256 cocok serta akses pemulihan tersedia. Hanya flash partisi logis lewat `fastbootd`; hindari wipe, sideload, atau modifikasi partisi kalibrasi.
7. **Setelah selesai debug.** Sajikan **TL;DR** singkat ke pengguna (gejala, akar masalah, perubahan/status uji, dan langkah berikutnya).

---

## 2. Aturan Keras

- **Prefer AIDL/source HAL.** Selalu cek alternatif source/AIDL di `$ANDROID_BUILD_TOP/hardware/mediatek/aidl/` dan `hardware/interfaces/*/aidl/` sebelum menambahkan blob proprietary (`bluetooth`, `codec2`, `gadget`, `health`, `memtrack`, `thermal`, `usb`, `vibrator`).
- **Jangan recall dari memori.** Selalu verifikasi flag, property (`ro.debuggable`, `ro.adb.secure`, dll.), dan perilaku build variant langsung dari source ROM atau output `out/target/product/X670/`.
- **Verifikasi kode error dan node sysfs di source.** Sebelum menyimpulkan arti kode error, warning, nilai enum sysfs (mis. `quick_charge_type`, `charge_type`), atau transisi domain SELinux, baca definisi/callsite aslinya di source AOSP, kernel, dan catatan/repo referensi (`device_infinix_X6812B`, `docs/`), lalu cek node live di perangkat — jangan berasumsi.
- **Jangan asumsi tanpa bukti.** Jangan menyimpulkan akar masalah, ketidakadaan fitur firmware/HAL (mis. counter energi BT), atau kebutuhan perubahan sebelum memverifikasi langsung lewat source, binary/strings (`lshal`, `strings`, disassembly), atau uji live di perangkat.
- **Coba dulu sebelum bilang tidak bisa.** Jangan menolak permintaan atau menyimpulkan suatu uji/workaround mustahil (mis. uji userspace, bind mount, atau rebuild `ninja` tanpa Soong) sebelum benar-benar mencobanya dan menyertakan error konkret bila gagal.
- **Perubahan hanya di device tree.** Jangan memodifikasi repo AOSP/eksternal secara langsung. Jika butuh workaround, buat wrapper/shim di `shims/` atau `aidl/`, atau patch minimal di `patches/` yang dipasang `vendorsetup.sh`.
- **Jangan edit `vendor/infinix/X670` secara manual.** Ubah `proprietary-files.txt`, `proprietary-firmware.txt`, atau `extract-files.py`, lalu regenerate dengan `./extract-files.py <stock-dump>`.
- **Selalu pakai `m -k 0` untuk full build.** Saat build penuh Soong/Make diperlukan, gunakan `m -k 0 <target>` agar seluruh error terkumpul dalam satu kali jalan.
- **Selalu perbarui `docs/` dan `AGENTS.md`.** Setiap kali fitur selesai, bug diperbaiki, atau hasil uji berubah, langsung perbarui dokumen subsistem di `docs/` dan ringkasan status di file ini. Untuk setiap perbaikan issue di `docs/`, sertakan bukti **before vs after** (log terfilter, metrik kondisi perangkat, atau output uji nyata; tandai `pending` bila belum diuji).
- **Jangan tulis komentar acak/subjektif di file config/kode.** Pakai komentar singkat yang faktual saja (mis. label blok); penjelasan alasan, hasil uji, atau detail historis taruh di `docs/`.
- **Jangan simpan data sensitif di repo.** Hindari hardcoded path PC lokal, username, hostname/port SSH, serial perangkat, atau key.

---

## 3. Target Perangkat & Struktur Tree

- **Perangkat:** Infinix X670 (Infinix NOTE 12 G96), SoC **MT6781** (Helio G96), UFS, Virtual A/B, shipping API **31**.
- **Branch aktif:** `rewrite-lineage-23.2` (target Android 16 QPR2 / LineageOS 23.2, `BP4A.251205.006`). Riwayat bring-up utama sebelumnya berasal dari `rewrite-lineage-22.2` (Android 15 / crDroid 15).
- **Arsitektur (`docs/019`):** Aplikasi dan Zygote 64-bit (`core_64_bit_only.mk` + `ZYGOTE_FORCE_64 := true`), runtime native arm64 + arm32 untuk daemon vendor (`TARGET_2ND_ARCH := arm`, `TARGET_DYNAMIC_64_32_{MEDIASERVER,DRMSERVER}`).
- **Filesystem:** `erofs` untuk partisi dinamis di `BoardConfig.mk`; `rootdir/etc/fstab.mt6781` mendukung `erofs` dan `ext4`.
- **Build flavor:** Vanilla.

```text
android_device_infinix_X670/
├── configs/
│   ├── audio/                 # XML policy & SpeechVol_AudioParam
│   ├── keylayout/             # fts_gesture.kl
│   ├── media/                 # media_codecs_c2.xml & config
│   ├── permissions/           # default-permissions-transsion-camera.xml
│   ├── power/                 # powerhint.json & task_profiles.json
│   ├── props/                 # system.prop & vendor.prop
│   ├── thermal/               # thermal_info_config.json
│   ├── vintf/                 # manifest.xml & framework_compatibility_matrix.xml
│   └── public.libraries.txt
├── docs/                      # Decision log, panduan debug 028 & indeks README.md
├── overlay/                   # RRO: Framework, SettingsProvider, SystemUI, Tethering, Wifi
├── patches/frameworks_base/   # VSYNC animasi
├── rootdir/etc/init/hw/       # init.mt6781{,.connectivity,.power,.usb}.rc
├── sepolicy/                  # Vendor/private/public SELinux policy & contexts
├── vendor_logtag.mk           # 247 tag unik logcat (eng=I, lainnya=S)
└── vendorsetup.sh             # Auto-apply patches/ secara idempoten
```

### Repo Pendamping

| Path di `$ANDROID_BUILD_TOP` | Peran |
|---|---|
| `device/infinix/X670-kernel` | Prebuilt `Image.gz`, `dtb/`, `modules/` (`*.ko` + `modules.load`) |
| `device/common/kernel-headers` | `TARGET_KERNEL_SOURCE` (header stub terpisah) |
| `device/mediatek/sepolicy_vndr` | SELinux vendor MediaTek (`sixteen-qpr2`) |
| `vendor/mediatek/ims` | `ims.mk`, `mtk-ims`, `persist.dbg.*` (`sixteen-qpr2`) |
| `vendor/TranssionParts` | Modul bersama zero-new-lib: `aidl/usb/`, `dmf_disable/`, `dram_governor/`, `MtkBandLock/`, `shims/`, plus APK `TranssionCamera/` (LFS) |
| `hardware/mediatek` | AIDL HAL MediaTek & `libaedv` (`sixteen`) |
| `vendor/infinix/X670` | Hasil generasi `extract-files.py` (jangan edit manual) |

---

## 4. Status Subsistem

### Boot, Multilib, SELinux & Baterai
- **Multilib & boot (`docs/019`):** `boot_completed=1`, `zygote64` + linker ARM32 tersedia, crash buffer kosong.
- **SELinux:** `Enforcing` terverifikasi live (`boot_completed=1`, **0 denial vendor HAL**). Domain `hal_trancamserver_default` + `hal_trancamserver_hwservice` (`ff08c6a`), ADPF `hal_power_default` (`mlstrustedsubject`, `appdomain:process { getsched setsched }`, `hal_graphics_composer_default`/`surfaceflinger`/`system_server` `process setsched`, `e9ce751`), `hal_sensors_default` `r_dir_file(..., sysfs_batteryinfo)` (`6af0673`), serta `dontaudit` probe non-blocking sudah masuk.
- **Baterai (`docs/020`):** `fuelgauged` (ARM32) + `fuelgauged_nvram` (ARM64) mengembalikan kapasitas `0–100` dari kernel ke UI. `nvram_daemon` + rc stock wajib jalan lebih awal untuk mengeset `vendor.service.nvram_init=Ready`.
- **Offline charger (`docs/030`):** `kpoc_charger` C11 murni di `vendor/TranssionParts/kpoc_charger/` (DRM dumb buffer + `fb0` fallback dengan `RGB565`/`BGR565`/`RGBA8888`/`KD_GRAPHICS`, parser `logo_a`/`logo_b` A/B 61-slot `1080×2400` BGRA termasuk wave `224×12`, `epoll` + `NETLINK_KOBJECT_UEVENT` + `KEY_POWER` + `/metadata/kpoc.log` capped `256 KB`; hanya link `libc`/`liblog`/`libz`, `stop vendor.charger` saat `init.svc.vendor.charger=running`, `file_contexts` `u:object_r:hal_health_default_exec:s0`, `sysfs:lnk_file read`, `sysfs_leds`, `sepolicy_neverallows` lolos). Stock `kpoc_charger` + `libshowlogo.so` sudah dihapus dari `proprietary-files.txt`; `on charger` di `init.mt6781.power.rc` sudah dibersihkan dari `/metadata/mtk_charger`/`brightness 1000` dan diberi `write /sys/power/mem_sleep deep`. **Terverifikasi live (`t=4.297`–`94.812`, 0 error/0 denial):** `logo_b` 61 slot, `vbus=5222`, `mode=full slot=1` & `mode=normal slot=2 cap=95` (`docs/031`) stabil, auto-blank `10s`, tetap gelap `48s`, toggle Power ON/OFF responsif, long-press `1.5s` reboot bersih. Belum diuji: cabut kabel → power-off, fast charge HV/PD, dan runtime `fbdev` di X6812B.
- **PowerOffAlarm (`docs/031`):** `PowerOffAlarm` (`hardware/mediatek/packages/PowerOffAlarm`, `rtc` driver via `PowerOffAlarmResOverlay` → `RTC_POFF_ALM_SET` mode `3`/`4` di `rtc-mt6358.c`) + `PowerOffAlarmBridge` (`vendor/TranssionParts/PowerOffAlarmBridge/`, `ACTION_NEXT_ALARM_CLOCK_CHANGED` → `SET_ALARM`/`CANCEL_ALARM`) agar Google Clock ikut didukung tanpa patch framework. **Terverifikasi live (0 error/0 denial):** `SET`/`UPDATE`/`CANCEL`, `kpoc_charger` `cap=95` → wake otomatis `bootreason=rtc` (`19:54`, `sf_stop_bootanim: 22538 ms`), dan Google Clock membunyikan alarm (`19:57`). Belum diuji: tanpa kabel USB & BFU dengan PIN/pola; `config_preBootMillis` masih default `150000 ms`.
- **Deep sleep (`docs/029`):** `write /sys/power/mem_sleep deep` (`on boot`) + `clkgate_enable 1` + 5 prop Fast Dormancy (`7a272a6`), `persist.vendor.radio.mtk_ps2_rat=Lf/Lt/W/G` (`a604340`), patch kernel `port_proxy.c:1012` `50 ms` (`#142` di `boot_a`), dan service oneshot `x670_dmf_disable` (dipindah ke `vendor/TranssionParts/dmf_disable/`, `AT+EDMFAPP=21001,0,0` ke `/dev/socket/rild-atci` saat `sys.boot_completed=1`) sudah ter-flash di `vendor_a` (`lineage_X670-bp4a-user`, `Enforcing`, **0 denial**, `sent AT+EDMFAPP=21001,0,0 -> OK`). Dekompilasi `md1rom` menemukan byte enable global `0x22d3ca40` dan sintaks 3 argumen `(app_id, value_id, value)` sehingga `+EDMFAPP: 21001,7,0/1` turun dari `4.820 → 0` tanpa patch biner `md1img_a`. Progres deep sleep layar mati tanpa USB: `48,6%` (`s2idle`) → `65,2%` (`deep`) → `73,5%` (dual-LTE) → `79,3%` (`port_proxy` `50 ms`) → **`99,5%`** (`AT+EDMFAPP=21001,0,0`, tanpa Power Save: `15m 19,978s`, `uptime 5,017 s`, `0 mAh`, Doze `100%`, `ttyC0 127 ms`, `CCIF_AP_DATA +2` total, `+EDMFAPP 0`, crash `0`); verifikasi pasca-reboot service permanen `vendor_a`: **`98,2%`** (termasuk transisi masuk Doze, `0 mAh`, `ttyC0 192 ms`, `CCIF_AP_DATA +83`, `+EDMFAPP 0`, crash `0`).
- **Pending:** boot penuh `bacon` terintegrasi 26 Des sudah terverifikasi (hash, SELinux, Power/BT, kamera, Wi-Fi scan, soak 3 menit); VABC `lz4` (`vabc_features.mk`) terverifikasi OTA lokal (`ErrorCode::kSuccess`); sisa kalibrasi `fuelgauged_nvram` saat discharge, uji panggilan/SMS/data nyata pasca-`x670_dmf_disable`, soak semalaman, build penuh untuk `vendor/TranssionParts` (`MtkBandLock` rootless), `TARGET_PREBUILT_BCR := false` (`product.img`), `BOARD_KERNEL_CMDLINE` baru (`boot.img`), dan uji `kpoc_charger`.

### USB & Storage
- **Droidspaces Kali (`docs/032`):** shim `shims/droidspaces/x670-init.c` khusus Kali mengembalikan ENOSYS untuk clone3. Docker 28.5.2 aktif; tag lokal Juice Shop UID:GID 5000:0 HTTP 200 di loopback. Journald masih gagal.
- **AIDL `IUsb` v3 (`docs/014`):** source-built `android.hardware.usb-service.mediatek-legacy` (sekarang di `vendor/TranssionParts/aidl/usb/`) memakai `extcon0/state` + `mt_usb/usb_role/mt_usb-role-switch/role` (bukan `/sys/class/typec/`).
- **USB Gadget:** `init.mt6781.usb.rc` terverifikasi `ptp`, `rndis`, `mtp`, `adb`. Jangan gunakan syarat legacy `vendor.usb.ffs.{mtp,ptp}.ready=1`.
- **Recovery OTG:** `init.recovery.usb.rc` (`sys.usb.configfs=1`, `events_dfl_poll_msecs 1000`), `fstab.mt6781` (`usbotg` `auto`), `BOARD_RAMDISK_USE_XZ := true`.
- **Storage:** `emulated_storage.mk` wajib dipertahankan (`projid`, `casefold`, `sdcardfs=0`).
- **Pending:** uji ulang recovery USB OTG di build terbaru.

### Display, Power, Thermal & Performance
- **Diagnosis reclaim (`docs/032`):** ON/10, 241 sampel termasuk pemulihan, minimum non-CMA 44.536 halaman di atas low 40.834; satu kill `device is not responding` setelah stop. Dua kontrol pendek OFF/ON berhenti sebelum scan kswapd. Belum ada dasar mengganti default.
- **Beban pascapatch (`docs/032`):** ekstraksi F2FS + 6 Home/Overview ON/10, 0 reinit tetapi 10 kill low watermark (Droidspaces cached adj 995), stop 34,77 s. Import foreground belum diuji ulang.
- **AxMemoryManager (`docs/032`):** `patches/axion_sdk/0001` melewati reload LMKD saat persentase cache sama. Uji 64/64, build dan bind mount sementara `services.jar` (`6a41ff03…`) beserta ART/ODEX/VDEX lolos. 6 Home + 6 Overview: 0 reinit/kill pada tekanan rendah. A/B beban import pending. Default swappiness tetap 60.
- **Ekstraksi OFF/10 (`docs/032`):** terhenti 170,36 s saat Kali di-stop, tanpa kill selama sampel. Sembilan kill setelah reinit LMKD di luar sampel. ON/10 dipulihkan.
- **Ekstraksi F2FS (`docs/032`):** ON/10 dihentikan 4,59 s setelah mulai karena LMKD membunuh Calendar adj 905, tanpa swap-out. Direktori uji bersih; kedua init masih hidup.
- **Uji tar (`docs/032`):** ON/10 dan OFF/10 selesai 163,70 dan 165,71 s tanpa kill selama tes. ON/60 dihentikan setelah 12,83 s (12 kill, LMKD juga reinit). Kembali ON/10; anomali Active(anon) bertahan.
- **Droidspaces (`docs/032`, 28 Des):** LMKD membunuh proses TOP adj 0 dengan prop 700/100/10/10 aktif. Uji sementara swappiness 60 → 10 bertepatan dengan akhir ekstraksi; ulangi dari awal sebelum mengubah default. MGLRU tetap aktif.
- **Profiling setelah patch VSYNC (`docs/027`):** 80 siklus burst, 11/171 token App Deadline Missed beririsan dengan tunggu CPU >2 ms. ADPF Low tetap 0. Hint GPU tree mempercepat tercapainya ≥703 MHz pada sampel, tanpa perbaikan konsisten pada presentasi.
- **Snapshot (`docs/027`):** 139/139 animasi memakai ulang token VSYNC awal. `patches/frameworks_base/0002` lolos build final dan uji sementara: 191/191 token berbeda per kelompok, belum terbukti lebih mulus. Patch CPU `0001` dihapus; JNI menerima daftar CPU dan Launcher teramati memakai mask `6-7`.
- **Power HAL (`docs/027`):** burst lima aplikasi via JSON aktual, minimum interaksi 350 ms memperpanjang boost tanpa manfaat konsisten; tetap 100 ms. Files `verify→speed→verify` tidak menunjukkan keuntungan berulang.
- **Burst lima aplikasi (`docs/027`):** 30 siklus, 2 drop SF dari 1.508 token, 428 token dengan layer late Buffer Stuffing termasuk 257 terkait leash. GPU floor tinggi belum konsisten membantu.
- **Quickstep (`docs/027`):** 0/4.999 jank pada tiga kecepatan dan tiga GPU floor; uclamp manual SF 328 kembali 0 saat swipe, jangan anggap properti 165 sebagai nilai runtime tetap.
- **Timing Fleur (`docs/027`):** 14+27,6 ms menurunkan median tetapi menambah jeda presentasi; kembali ke 20+27,6 ms. Bluetooth OFF sebelum restart lalu ON sesudahnya, tanpa fatal signal baru pada dua restart ini.
- **Durasi SF (`docs/027`):** 16+16 dan 20+12 ms menambah jank drawer; pulihkan 20+27,6 ms. Tiga restart SF/Zygote masing-masing memicu abort Bluetooth AIDL lalu pulih ON, hindari pengulangan.
- **Perfetto drawer (`docs/027`):** 89/91 tepat waktu, 2 lebih awal. Jadwal 47,6 ms sesuai 20 ms app + 27,6 ms SF; belum menguji pengurangan durasi.
- **A/B drawer (`docs/027`, 26 Des):** floor manual OPP 56 → 0 menurunkan P95 render Quickstep 14,09 → 12,17 ms; P95 presentasi tetap ~47,63 ms. Build `bacon` terintegrasi 26 Des sudah memuat hint GPU ini di vendor (hash `c87c3445…` cocok staging); hasil A/B manual tetap baseline historis.
- **Lights (`docs/018`):** source `android.hardware.light-service.lineage`; tidak perlu entri `file_contexts`/`manifest.xml` manual.
- **Display & PQ:** `hwcomposer.mt6781.so` + `libprocessgroup_shim.so`; **wajib** `chmod 0640` + `chown system system` `/dev/mtk_mdp` & `/dev/mdp_sync` di `on post-fs` (tanpa ini layer scaling blank). `pq@2.2-service` + `pq@2.15-impl.so` + `libaalservice.so` memakai `replace_needed("libutils.so", "libutils-v32.so")`; `pq@2.15-impl.so` juga memakai `replace_needed("libtinyxml2.so", "libtinyxml2-v34.so")` (`6688261`). Properti Display/PQ stock (`ro.vendor.mtk_pq_support=2`, `ro.surface_flinger.has_HDR_display=false`, `ro.surface_flinger.force_hwc_copy_for_virtual_displays=true`, `77ab47e`) menghilangkan warning `SET_COLOR_TRANSFORM` (`0x2000000 err=8`: `164 → 0`) dan `m_PQSupport == 0` (`39 → 0`).
- **Backlight 10-bit (kernel `07e6782`):** `leds-mtk-disp.c` menskalakan `max_level` ke `trans_bits` (`0..1023`), `panel-edo-ili7835a-fhdp-dsi-cmd-x670.c` menerima `0..1023` langsung (hapus double-scaling/clamp `255`) + floor minimum aktif `8/1023` agar slider `0%` (`sysfs=1`) tidak blank.
- **GPU:** `ro.hardware.egl=mali`, `chmod 0666 /dev/mali0` di `on post-fs`.
- **Power/Thermal:** source AIDL `android.hardware.power-service.lineage-libperfmgr` + `android.hardware.thermal-service.mediatek` (wajib namespace `hardware/google/interfaces` dan `hardware/google/pixel`) + `configs/power/task_profiles.json` (`4acfb46`, `SCHED_QOS_SENSITIVE_*`, `PreferHighCapSet`, `SCHED_QOS_NONE`). Kebijakan thermal stock MT6781 (`ctm_on=1` datar `85°C/75°C`, `mtktscpu-sysrst` `117°C`) ditulis langsung di `init.mt6781.power.rc` (`f4c5259`, tanpa blob `thermal_manager`).
- **Tuning (`docs/027`):** properti durasi SurfaceFlinger stock (`use_phase_offsets_as_durations=1`; jangan campur dengan `*_phase_offset_ns`), `powerhint.json` (`AdpfConfig`, `INTERACTION` `120 ms` `1275/1169 MHz` tanpa `GPUMinFreqOPP`/`DRAMBoost`/`PerfservCpuFreq`, `LAUNCH` `1500 ms` tanpa `GPUMinFreqOPP`/`PerfservCpuFreq`, `EXPENSIVE_RENDERING` `GPUMinFreqOPP=30`/`703 MHz` tanpa `DRAMBoost`, `DISPLAY_UPDATE_IMMINENT` hanya `TABoostPerf=50` + `PreferIdle=1 1`, `DoubleTapToWake` `ResetOnInit: false`), `init.mt6781.power.rc` (`system-background 0-3`, `schedutil 1000/15000`, `loading_base_dvfs_step 4`, `usrtch` `9`/`9`/`10`), 3-tier `dram_governor` (`vendor/TranssionParts/dram_governor/dram_governor.c`: `POLL_ON_MS=300`, `ddr=-1`/`1`/`0`; terverifikasi live `-2.5 °C` `mtktsAP`, `-5.0 °C` `mtktswmt`, `-2.4 °C` `mtktspmic`, rebuild `vendor.img` pending), `pm.dexopt.first-boot=speed` (`80a2eaf`), `pm.dexopt.install=speed-profile`, `dalvik.vm.{boot,image}-dex2oat-{threads,cpu-set}` & `dalvik.vm.dex2oat-{threads,cpu-set}` = `8` / `0..7` + boot-time `scaling_min_freq` boost (`policy0=2000000`, `policy6=2050000`, `clkgate_enable 0`, di-reset di `on charger` / `sys.boot_completed=1`), kernel `SCHED_FLAG_KEEP_PARAMS` (`1a450689a`, `sched_setattr err=22: 1,200+ → 0`), `debug.sf.enable_adpf_cpu_hint=true`, dan `debug.hwui.use_hint_manager=true`.
- **`lmkd`, MGLRU & Droidspaces (`docs/032`):** blok `# LMK` redundan dihapus dari `vendor.prop` (`3ff4212`, pakai default high-end AOSP `700/100/10/10`); `dirty_background_bytes=67108864` / `dirty_bytes=268435456` di `init.mt6781.power.rc`. Kernel `#144` (`e641931a4` di `boot_a`, `Enforcing`): MGLRU dimatikan (`# CONFIG_LRU_GEN is not set`, fix leak `nr_active_anon` `2.2M → 242k` vs `nr_anon_pages 243k`) + bypass `!net_eq(sock_net(sk), &init_net)` pada `__cgroup_bpf_run_filter_{sk,sock_addr,skb}` (Juice Shop default `User=65532` **`HTTP 200`** di `127.0.0.1`/`172.17.0.1`/`172.17.0.2`). Import `kaliw` `4.1 GB` sukses (`0` foreground kill, `allocstall_normal=0`, `PSI mem full=2.41 s`).
- **RRO Overlays:** `FrameworkResOverlay` (termasuk Doze tuning `d5d9ea7` & kurva auto-brightness `8506384`; `config_screenBrightnessSettingMinimumFloat` tetap stock `0.00392157`), `SystemUIResOverlay`, `WifiResOverlay`, `SettingsProviderResOverlay`, `TetheringResOverlay` (`android:targetName="TetheringConfig"` & escape `\\d`, `466d49e`).

### Wi-Fi & Bluetooth
- **Wi-Fi (`docs/023`):** source `android.hardware.wifi-service`, `wpa_supplicant`, `hostapd`, `libwifi-hal-wrapper:64`; stock `libwifi-hal.so` di-rename `libwifi-hal-mtk.so` (`FIX_SONAME`). Membutuhkan `fm_cust.cfg`, `mt6631_fm_v1_{coeff,patch}.bin`, firmware BT, dan `remoteproc_scp` untuk WMT power-on. STA dan Hotspot SoftAP WPA2/WPA3 (`ap0`, `ro.vendor.wifi.sap.interface=ap0`, `WifiResOverlay`) terverifikasi.
- **Bluetooth (`docs/024`):** source `android.hardware.bluetooth-service.mediatek` + stock `libbt-vendor.so`/`libbluetooth_mtk.so`. Perubahan `LinkToDeath` upstream `011c4155` dikelola langsung di fork `hardware/mediatek` (`sixteen`) dengan izin pengguna. Uji restart SF/Zygote dengan BT ON dan OFF/ON lolos, PID HAL tetap. Proses uji aktif, vendor image masih lama. Pairing & A2DP/SCO belum diuji.

### Audio & Codec2 / Media
- **Audio (`docs/025`):** `audio.primary.mt6781.so` + `run_64bit=true` + `libalsautils-v31.so` (`FIX_SONAME` + `replace_needed`) + **`libtinyxml2-v34.so`** (`replace_needed`, fix crash loop `SIGSEGV pc=0x0` `XMLDocument` `0x308` vs `0x370` di Android 16 QPR2, `6688261`) + `libMtkSpeechEnh.so`/`lib_speech_enh.so`/`lib_iir.so` + `vendor/firmware/fs1599.fsm` + `/dev/usip` (`0660 media:media`).
- **Fix `-EPIPE` `Hostless_Speech` (`pcm22p`) di 64-bit:** `shims/tinyalsa/` (`libtinyalsa_mtk_shim.so`, via `add_needed` di `extract-files.py`) mengisi `stop_threshold = ~0UL`.
- **Volume & DTS:** `configs/audio/SpeechVol_AudioParam.xml` me-rescale indeks `0..6` ke rentang stock; `ro.config.media_vol_steps=15`, `ro.tran_dts.support=1` di `system.prop`; `ro.vendor.tran_dts.support=1` di `vendor.prop`; `ro.audio.silent=0`, `ro.audio.usb.period_us=16000`; `vendor/lib64/libdtsdsec.so` + `configs/audio/audio_effects.xml` (`libaudiopreprocessing.so` + 3 UUID AOSP + `<postprocess><stream type="music"><apply effect="dtsaudio"/></stream></postprocess>`) + `audio_vendor_data_file` (`/data/vendor/audio/dts`) di `sepolicy/vendor/`. **Terverifikasi pasca-flash (`Enforcing`, tanpa bind mount/`overlayfs`):** `dts_audio_settings` (`1604` byte) + `current_*` otomatis terbuat dengan label `audio_vendor_data_file`, `0` error `EffectsFactoryConfigLoader`/`dtsaudio`/`libdtsdsec`, `0` denial `/data/vendor/audio/dts`.
- **Pending:** volume panggilan **earpiece** (`scene:8000`) masih mati/terlalu pelan (loudspeaker OK); uji BT headset vol `1/15` setelah `system.img` baru.
- **Codec2 (`docs/026`):** `link_v33_libstagefright_foundation=true` + `replace_needed` pada 5 lib `libcodec2_mtk_*`/`libcodec2_vpp_*` + `vpud`/`vpud.rc` + `/dev/vcu` (`0660 media:system`) + `ro.media.xml_variant.codecs=_c2` + `media.c2.hal.selection=aidl` + `debug.stagefright.c2inputsurface=-1`. HW `h264` encode (`screenrecord` & `TranssionCamera` `VIDEO`) terverifikasi.

### Camera
- **HAL (`docs/021`):** `camerahalserver` + `libmtkcam_streaminfo_plugin-p1stt.so` (fix `Lost p1 done` / `WAIT_IRQ`) + `libaaa_ltm{,x}.so` + `libmtkperf_client_vendor` + tuning libs + stub `mtkpower@1.2` + `trancamserver@1.0` + `atms@1.0`/`bgservice@1.1`/`isphal@1.0`/`postproc@1.0` + `replace_needed("libutils.so", "libutils-v32.so")` di `camerahalserver` dan 4 lib `mtkcam`.
- **Stock `TranssionCamera`:** APK modul `TranssionCamera` di `vendor/TranssionParts/TranssionCamera/` (LFS); wajib terpasang di `/system_ext/app/TranssionCamera/` (bukan `/data/app/` karena filtering `public.libraries.txt` di `libnativeloader`) beserta lib `/system_ext/lib64/`, model AI `/vendor/data/camera/model/`, dan `configs/permissions/default-permissions-transsion-camera.xml` (`80f173f`). `vendor.trancamserver` berjalan di domain `hal_trancamserver_default` (`ff08c6a`, cold launch `10s` timeout → `~174–447 ms`).
- **Camera2API RAW:** 2 lib yang di-pin di `proprietary-files.txt` (`libmtkcam_hwutils.so`, `libmtkcam_metastore.so`).

### Telephony / RIL / IMS
- **RIL (`docs/021`):** `ccci_mdinit` + `vendor.ccci_rpcd` + `gsm0710muxd` (ELF32) + `muxreport` + `mtkfusionrild` (`libutils-v32.so`). Dual SIM `LOADED` / `IN_SERVICE` terverifikasi; panggilan/data/112 nyata belum diuji.
- **IMS:** `vendor/mediatek/ims/ims.mk` (menyediakan `mtk-ims`, `mtk-ims-telephony`, `persist.dbg.{volte,vt,wfc}_avail_ovr=1` di **`product.img`**) + daemon stock `volte_*`/`epdg_wod` + 6 prop IMS di `vendor.prop`. Wajib flash **`product.img`** agar IMS aktif.

### Sensors, Fingerprint & Vibrator
- **Sensors (`docs/022`):** Multi-HAL source + sub-HAL stock + `libaedv` namespace di `PRODUCT_SOONG_NAMESPACES` + `ro.vendor.mtk.sensor.support=yes` + `libmmc5603_x670.so;FIX_SONAME` (di-`dlopen` oleh `sensors.mt6781.so` dari `maglibinfo`). `ACCELEROMETER`, `MAGNETOMETER`, `ORIENTATION`, `GYROSCOPE` (`VGyroscope` virtual MEMSIC), sensor fusion (`Game Rotation Vector`, `Rotation Vector`, `Linear Acceleration`, `Gravity`), `PROXIMITY`, `LIGHT`, dan `WAKE_GESTURE` terverifikasi live (`STEP_COUNTER`/`STEP_DETECTOR` butuh `ACTIVITY_RECOGNITION` & langkah fisik).
- **Fingerprint (`docs/021`):** source `fingerprint@2.1-service` + wrapper `shims/fingerprint/` (`fingerprint.fpsensor.so`) + `fpsensor_fingerprint.default.so` + `shims/fpsensor/` (`libfp_log_shim`, menurunkan log `fpCoreHal [INFO]` `6→4` tanpa binary patch) + 28 file `vendor/app/mcRegistry/*` di `# TEE`. Enroll/unlock fisik perlu diuji.
- **Vibrator:** source AIDL `android.hardware.vibrator-service.mediatek` + firmware `vendor/firmware/aw8622x_*.bin` (semua 62 file `vendor/firmware/` masuk di `# Firmware`).

---

## 5. Ekstraksi Vendor & Pinned Blobs

- Regenerate vendor tree dari dump firmware stock:
  ```bash
  cd "$ANDROID_BUILD_TOP/device/infinix/X670"
  ./extract-files.py <stock-dump>
  ```
- **2 pinned libs Camera2API RAW** di `proprietary-files.txt` (wajib tersedia di `vendor/infinix/X670/proprietary/vendor/lib64/` sebelum ekstrak jika dump stock belum berisi versi patched):
  - `vendor/lib64/libmtkcam_hwutils.so|2d037800af0903fd167cb26f21fd6aecf86fd678`
  - `vendor/lib64/libmtkcam_metastore.so|24a7abae12fcf648691b4e118b5f7dab9eda780f`
- **Trik `proprietary-files.txt`:**
  - Awalan `-` **bukan** exclude (menambahkan `is_package = True`). Hapus baris untuk membuang blob.
  - `;MODULE=<nama>-mediatek`: ganti nama modul sambil mempertahankan `stem:` (path instalasi tetap).
  - `;FIX_SONAME`: sinkronkan `DT_SONAME` dengan nama file hasil rename.
  - `;DISABLE_CHECKELF`: hanya per-blob untuk mismatch `DT_SONAME` yang tidak bisa diubah dari DT (jangan kembalikan `BUILD_BROKEN_PREBUILT_ELF_FILES`).
  - `;MAKE_COPY_RULE_ONLY`: salin file tanpa modul Soong.

---

## 6. Kernel & Modules

- Prebuilt kernel & DTB ada di `device/infinix/X670-kernel/` (`Image.gz`, `dtb/`, `modules/`).
- Pembaruan lokal terakhir pada kernel `4.19.325-cip121-st5+`:
  - `CONFIG_MTK_MDDP_SUPPORT=y` (untuk `/dev/mddp` / `tetheroffloadservice`)
  - Stub no-op ioctl `0x54` (`0xc00c6494`, `mtk_drm_ioctl_get_pq_caps`) untuk menghilangkan error `PQ: getDispPqCaps`
  - Backport `CLOSE_RANGE_CLOEXEC` (Linux 5.11, `9d20108`) untuk `posix_spawn` Android 16 (`dnsmasq` hotspot fix)
  - Fix 10-bit backlight scaling clamp (`leds-mtk-disp.c`) & floor minimum aktif `8/1023` (`panel-edo-ili7835a-fhdp-dsi-cmd-x670.c`, `07e6782`)
  - `kernel/sched/core.c` (`1a450689a`): lewati validasi prioritas saat `SCHED_FLAG_KEEP_PARAMS` aktif (`sched_setattr err=22` untuk ADPF `uclamp` pada thread RT/`SCHED_FIFO`)
- `TARGET_KERNEL_SOURCE := device/common/kernel-headers` (`device/infinix/X670-kernel/kernel-headers` sudah dihapus).
- 16 modul runtime `*.ko` + `modules.load` dipasang via `BOARD_VENDOR_KERNEL_MODULES` (masuk ke `vendor/lib/modules/`, bukan `boot.img`/recovery). Jangan `insmod` modul `4.19.191` ke kernel `4.19.325` untuk WLAN/WMT (built-in).
- Setelah mengganti `Image.gz`, hapus cache `out/target/product/X670/obj/PACKAGING/check_vintf_all_intermediates/kernel_configs.txt` dan `out/target/product/X670/kernel` agar `check_vintf_all` membaca config baru.
- `PRODUCT_OTA_ENFORCE_VINTF_KERNEL_REQUIREMENTS := false` diperlukan untuk kernel custom. `BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES` tidak boleh dikembalikan.

---

## 7. Checklist Verifikasi Pra-Build (G1–G5)

Jalankan setelah mengubah `proprietary-files.txt`, `extract-files.py`, `device.mk`, `configs/vintf/*`, atau `vendor/infinix/X670/Android.bp`:

| # | Gate | Yang Dicek | Error yang Ditangkap |
|---|---|---|---|
| G1 | Extract idempoten | `extract-files.py` sukses & hash `Android.bp`/`X670-vendor.mk` stabil | `<lib>.so does not exist` |
| G2 | Kepemilikan tunggal | Tidak ada dua modul/copy-rule menulis ke path tujuan yang sama | `overriding commands for target` |
| G3 | Nama modul unik | Tidak bentrok dengan modul AOSP/`hardware/lineage/compat` | `already defined by ...` |
| G4 | ELF & SONAME | `DT_NEEDED` ↔ `shared_libs` cocok, audit `DT_SONAME != filename`, cek simbol `llvm-nm -D` | `Unresolved symbol` / `not specified in shared_libs` |
| G5 | VINTF, `.rc`, XML | `host_init_verifier`, `xmllint --noout`, `checkvintf --check-one` & `--check-compat` | `INCOMPATIBLE` / duplicate `FqInstance` |

Alat host tersedia di `$ANDROID_BUILD_TOP/out/host/linux-x86/bin/` (`checkpolicy`, `check_elf_file`, `checkfc`, `host_init_verifier`, `checkvintf`, `assemble_vintf`, `xmllint`, `aapt2`).

---

## 8. Catatan Build & Deploy

- **Lunch combo:** format 3 bagian `<product>-<release>-<variant>` — **selalu cek varian aktif terlebih dahulu** (`adb shell getprop ro.build.type` dan/atau `out/soong/soong.lineage_X670.variables` / `out/target/product/X670/vendor/build.prop`) sebelum memanggil `lunch`! Perangkat saat ini memakai **`user`** (`lunch lineage_X670-bp4a-user`), **bukan** `userdebug`; salah varian (`user ↔ userdebug`) otomatis memicu `installclean` dan menghapus hasil build inkremental. Jangan pipe perintah `lunch` agar `TARGET_RELEASE` tidak hilang.
- **Iterasi cepat:** bila `out/combined-lineage_X670.ninja` sudah ada dan `.bp`/`.mk` tidak berubah, jalankan `prebuilts/build-tools/linux-x86/bin/ninja -f out/combined-lineage_X670.ninja <target>` langsung. Untuk cek SELinux/neverallow tanpa bootstrap Soong, jalankan target `sepolicy_neverallows` via `ninja`, atau pakai `checkpolicy`/`secilc`/`checkfc` di `out/host/linux-x86/bin/`. Di Axion (`build/envsetup.sh`), `skipGlobs 1` (`SOONG_SKIP_GLOBS=1`) dapat dipakai untuk melewati *running globs* saat tidak ada file yang ditambah/dihapus; kembalikan ke `skipGlobs 0` bila menambah/menghapus file sumber (mis. modul baru).
- **Build penuh:** selalu gunakan `set -eo pipefail` dan `m -k 0 <target>`. Gunakan `m installclean` (hindari full clean kecuali diminta).
- **Partisi per perubahan:**
  - `vendor.prop`, `manifest.xml`, `init/*.rc`, `sepolicy/vendor/`, `BOARD_VENDOR_KERNEL_MODULES` → `m vendorimage`
  - `system.prop`, `sepolicy/public/` → `m systemimage`
  - `sepolicy/private/` → `m systemextimage`
  - `fstab.mt6781`, `init.recovery.usb.rc`, kernel/DTB → `m bootimage` (`BOARD_USES_RECOVERY_AS_BOOT := true`)
  - Lintas partisi / rilis OTA (termasuk `product.img` untuk IMS) → `m bacon`
- **Trustonic Keymaster 4.1:** `BOOT_SECURITY_PATCH` dan `VENDOR_SECURITY_PATCH` wajib dipertahankan di `BoardConfig.mk` (jika kosong, `keystore2` crash & decrypt FBE `/data` gagal).
- **OverlayFS & EROFS gotcha:** saat menimpa file di `/vendor/lib64/` yang berasal dari `lowerdir` EROFS dengan ukuran lebih besar, selalu `rm -f` sebelum `cp`. Saat repack offline `vendor.img` EROFS, gunakan `sudo mount -o loop,ro` + `sudo cp -a` + `sudo mkfs.erofs -zlz4` (jangan pakai `--all-root`).
- **Patching ELF lokal:** gunakan `prebuilts/extract-tools/linux-x86/bin/patchelf-0_18`.
- **Android 16 / Axion `envsetup.sh`:** jika `vendor/lineage-priv/keys` belum ada, `setup_keys()` memanggil `gk -s` (bisa bentrok dengan alias zsh `gk='gitk'`) sebelum `ANDROID_KEY_PATH` di-export. Clone/sediakan `vendor/lineage-priv/keys` terlebih dahulu atau export `ANDROID_KEY_PATH` dari `bash`.

---

## 9. Gotchas & Referensi Source

- **VINTF:** jangan hapus entri `<hal>` di `manifest.xml` tanpa menghapus binary + `.rc`-nya dari `vendor.img`.
- **SELinux:** sebelum menambah label di `sepolicy/vendor/file_contexts`, cek `device/lineage/sepolicy/common/vendor/file_contexts` untuk menghindari `Multiple same specifications`. Saat menghapus `.te`, bersihkan juga entri menggantung di `file_contexts` / `hwservice_contexts`.
- **Audio & `libutils`:** `incStrongRequireStrong()` abort pada prebuilt MTK diselesaikan dengan `replace_needed("libutils.so", "libutils-v32.so")` pada binary **dan** semua library utama yang memuatnya.
- **Soong `undefined module`:** cek namespace di pesan error dan tambahkan via `patch_resolve_namespace` / `namespace_imports` di `extract-files.py` (lalu jalankan `./setup-makefiles.py`) serta `PRODUCT_SOONG_NAMESPACES` di `device.mk` (contoh: `libaedv`, dan `vendor/TranssionParts` untuk `libfp_log_shim` / `libtinyalsa_mtk_shim`).
- **Referensi GitHub:** selalu cari pola di device tree pembanding (`search_code` / `get_file_contents`) lalu verifikasi terhadap source ROM aktual sebelum menyalin. Hindari broad search di root AOSP.

---

## 10. Konvensi Commit & Dokumentasi

- **Satu perubahan logis = satu commit.**
- Dokumentasikan keputusan arsitektur/konfigurasi besar di `docs/` dengan format **5W+1H** dan perbarui indeks di `docs/README.md`.
- Setiap dokumen baru **wajib** menyertakan snippet yang relevan: perbandingan **error vs working**, **kesalahan (mistakes) & apa yang benar**, dan bukti output verifikasi live/build.
- Pastikan `__pycache__/` tidak ikut ter-commit.
