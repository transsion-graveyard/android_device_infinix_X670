# 032 — Tuning `lmkd` & Dirty Writeback untuk Beban Copy microSD + Droidspaces

**Status:** **Resolved** di kernel `#144` (`boot_a`, commit `e641931a4`: Classic LRU + bypass BPF cgroup non-init netns). Import `kaliw` (`4.1 GB`) dan Docker `bkimminich/juice-shop` (default `User=65532`) terverifikasi live. Device tree commit `3ff4212` menghapus blok `# LMK` redundan di `vendor.prop` (rebuild/flash `vendor.img` opsional).

## Gejala

Saat menjalankan workload Droidspaces sambil menyalin file besar dari microSD ke penyimpanan internal, aplikasi terlihat "crash" dan tertutup berulang kali (`com.android.documentsui`, `com.android.launcher3`, `com.android.inputmethod.latin`, `com.android.externalstorage`, dan `com.droidspaces.app/.service.TerminalSessionService`).

- **Bukan kernel panic / native crash:** `logcat -b crash`, `/data/tombstones/`, dan `/data/anr/` kosong (`uptime 28 min` pada kernel `4.19.325-cip121-st5+ #142`).
- **Catatan `pstore`:** `/sys/fs/pstore/console-ramoops-0` dan 3 entri `SYSTEM_LAST_KMSG` di dropbox merupakan sisa **stale** dari boot lama `4.19.191-gb61ab931186d-dirty #1` (`mtk_drm_disp_id:317 blocked for more than 120 seconds` → `do_handle_panic+0x28` NULL deref).

## Akar Masalah

Perbandingan `configs/props/vendor.prop` terhadap default AOSP di `system/memory/lmkd/README.md` menunjukkan konfigurasi `lmkd` X670 **lebih agresif daripada default perangkat low-RAM**, padahal X670 memiliki **8 GB RAM**:

| Properti | X670 (lama) | Default AOSP (high-end) | Default AOSP (low-RAM) |
|---|---:|---:|---:|
| `ro.lmk.psi_complete_stall_ms` | `150` | `700` | `700` |
| `ro.lmk.thrashing_limit` | `25` | `100` | `30` |
| `ro.lmk.thrashing_limit_decay` | `50` | `10` | `50` |
| `ro.lmk.swap_free_low_percentage` | `20` | `10` | `10` |
| `ro.lmk.kill_heaviest_task` | `true` | `false` | `false` |
| `ro.lmk.kill_timeout_ms` | `100` | `100` | `100` |

Di sisi kernel VM, default `dirty_ratio=25` / `dirty_background_ratio=10` (dengan `dirty_bytes=0`) mengizinkan hingga **~2 GB** dirty page cache sebelum writeback dipaksa throttle pada 8 GB RAM.

## Perubahan

1. **`configs/props/vendor.prop`** — selaraskan `ro.lmk.*` ke default high-end AOSP:
   - `ro.lmk.psi_complete_stall_ms`: `150` → `700`
   - `ro.lmk.swap_free_low_percentage`: `20` → `10`
   - `ro.lmk.thrashing_limit`: `25` → `100`
   - `ro.lmk.thrashing_limit_decay`: `50` → `10`
2. **`rootdir/etc/init/hw/init.mt6781.power.rc`** (`on fs`) — batasi dirty writeback dalam byte:
   - `write /proc/sys/vm/dirty_background_bytes 67108864` (64 MB)
   - `write /proc/sys/vm/dirty_bytes 268435456` (256 MB)
   - `watermark_scale_factor` tetap default `100`.

## Bukti Pengukuran (Live Device)

| Metrik | Baseline (`dirty_ratio=25`, `ro.lmk.* = 150/25/50/20`) | Uji parsial (`dirty_bytes=64/256 MB` live, masih `ro.lmk.* = 150/25/50/20`) | Sesudah (`vendor.img` baru: `dirty_bytes=64/256 MB` + `ro.lmk.* = 700/100/10/10`) |
|---|---|---|---|
| Window log | `10:10:16–10:11:34` | `10:16:37–10:19:13` | *Pending flash & uji ulang* |
| `MemTotal` / `MemAvailable` | `7.9 GB` / `6.0 GB` | `7.9 GB` / `6.2 GB` | — |
| `Cached` / `Inactive(file)` | `5.7 GB` / `5.4 GB` | `5.9 GB` / `5.2 GB` | — |
| `Active(anon)` | `1.3 GB` | `3.3 GB` | — |
| `Dirty` / `Writeback` | `16 kB` / `0 kB` | `128 kB` / `0 kB` | — |
| `PSI mem full` (total) | `14.77 s` (`avg10=0.01`) | `24.53 s` (`avg10=5.49`) | — |
| `PSI io full` (total) | `20.49 s` (`avg10=0.00`) | `26.33 s` (`avg10=0.18`) | — |
| Jumlah kill `lowmemorykiller` | **27** (`documentsui` `adj 0`, `documentsui.services`, `launcher3`, `latinime`, `externalstorage`, `droidspaces` service di-reschedule) | **25** (`launcher3` **×7**, `latinime` **×4**, `documentsui`, `externalstorage`) | — |
| Alasan utama kill | `device is not responding`, `min watermark is breached even after kill` | `device is not responding`, `low watermark is breached` | — |

Uji parsial membuktikan bahwa membatasi `dirty_*_bytes` saja **tidak cukup** selama `ro.lmk.psi_complete_stall_ms=150` dan `thrashing_limit=25` masih aktif di `vendor_a`: `lmkd` tetap membunuh proses meski `Dirty=128 kB` dan `MemAvailable=6.2 GB`.

## Build & Verifikasi Staging

- Build `vendor.img` langsung via `prebuilts/build-tools/linux-x86/bin/ninja -f out/combined-lineage_X670.ninja out/target/product/X670/vendor.img` (6 aksi, `1m22s`, tanpa regenerasi Soong/glob).
- SHA-256 `vendor.img`: `98b3b37ef94490c769d83593c3b16378e7ffecd381c6d397152196debac7e8e6` (`414.4 MB`).
- Nilai baru terverifikasi di `out/target/product/X670/vendor/build.prop` dan `out/target/product/X670/vendor/etc/init/hw/init.mt6781.power.rc`.

## Uji import Kali, 28 Desember 2026

Slot `_a`, kernel `#142`, prop LMK `700/100/10/10` terbaca live. Pukul
10:39:18 LMKD membunuh Droidspaces (`fg TOP`, adj 0, `min watermark is
breached even after kill`). Worker tar root tetap berjalan dengan nice 15.
Stack `kswapd0` menunjukkan `swap_writepage` → `zram_bvec_rw`.

| Swappiness | Durasi (uptime) | Δ pswpin/out (halaman) | Δ allocstall_normal | PSI full (Δ total/durasi) | Δ CPU kswapd0 (tick) | Kill LMKD |
|---|---:|---:|---:|---:|---:|---:|
| 60 | 6,92 s | 50612 / 34684 | 160 | 11,33% | 433 | 2 |
| 10 | 5,91 s | 20227 / 1037 | 0 | 2,17% | 50 | 0 |

`include/linux/swap.h:626` memakai nilai global pada cgroup v2.
`mm/vmscan.c:get_type_to_scan` memprioritaskan file pada swappiness ≤10
jika priority >3, file ≥40960 halaman dan tidak terdeteksi thrashing.
Saat perubahan, `cat` sudah membaca 4445962592 dari 4458554990 byte.
Worker sumber hilang pada akhir sampel kedua; satu kill Calendar menyusul
10:40:22. Efek perubahan belum bisa dipisahkan dari akhir beban.
`nr_active_anon` masih 4733340 halaman pada 10:40:36. Rootfs masih
ter-mount, status instalasi belum terverifikasi. Ulangi import penuh
dengan 10 sebelum uji MGLRU terpisah. Rollback sementara:
`adb shell "su -c 'echo 60 > /proc/sys/vm/swappiness'"`.

## Uji baca tarball, 28 Desember 2026

BusyBox `tar -tzf` pada cache Kali 4,1 GiB, keluaran ke `/dev/null`,
tanpa ekstraksi atau drop cache. MGLRU `0x0007` selama kedua sampel.

| Swappiness | Durasi | CPU kswapd0 | PSI full mem | Swap-out | Δ allocstall_normal | Kill |
|---|---:|---:|---:|---:|---:|---:|
| 10 | 163,70 s, selesai | 1,11% | 0,31% | 0 | 0 | 0 |
| 60 | 12,83 s, dihentikan | 9,82% | 1,01% | 153,09 MiB | 61 | 12 |

`Properties reinitilized` pukul 10:48:24.322, 42 ms sebelum kill pertama.
Pemeriksaan tiap 2 s menghentikan tes setelah rentetan kill; satu kill
lagi pukul 10:48:28.314. Durasi dan kondisi cache berbeda, penyebab
reinit belum diketahui. Belum mengisolasi efek swappiness atau MGLRU.
OFF dilewati pada putaran pertama. Dua kill tambahan terjadi pukul
10:49:29 di luar jendela tes.

### Uji lanjutan, swappiness 10

| MGLRU | Durasi | CPU kswapd0 | PSI full mem / I/O | Swap-in / out (MiB) | Direct scan / allocstall_normal | Kill |
|---|---:|---:|---:|---:|---:|---:|
| ON | 163,70 s | 1,11% | 0,31 / 0,27% | 0,56 / 0 | 0 / 0 | 0 |
| OFF | 165,71 s | 0,42% | 0,05 / 0,58% | 26,26 / 0,03 | 472 / 1 | 0 |

Keduanya `rc=0`. Saat OFF, `nr_active_anon` masih 4.807.720 → 4.760.196
halaman. Toggle tidak mereset anomali. Setelah pemulihan `0x0007`/10,
kedua init masih `systemd`. Satu sampel per mode tanpa kontrol cache
belum cukup untuk mengganti default atau menyimpulkan penyebab kill saat ekstraksi.

### Ekstraksi sementara F2FS, 10:54:19 WIB

ON/10, dirty background/limit 64/256 MiB. Dibanding `tar -tzf` 163,70 s
tanpa kill, `tar -xzpf -` dalam chroot sementara di `/data/local/tmp`
terhenti setelah 4,59 s. LMKD: `10:54:24.132` Calendar adj 905,
`low watermark is breached`. Δ swap-in/out 3/0 halaman, direct scan
dan allocstall_normal +0, kswapd scan/steal +235440/+124100 halaman,
CPU 21,57% satu inti. PSI full mem 6,28% dari Δ total; avg10 1,44%.
Pemicu penghentian adalah kill. Calendar pernah terbunuh di luar tes;
belum bisa mengaitkan kill secara pasti dengan ekstraksi atau MGLRU.
Tanpa loop ext4. Direktori tes sudah dibersihkan, kedua init masih hidup.

### Ekstraksi OFF/10, 10:56:28 WIB

Idle 21,20 s: PSI full mem 0,05%, tanpa kill. Ekstraksi 170,36 s:
CPU kswapd0 4,81%, PSI full mem 1,19%, I/O 2,45%, swap-in/out
6,63/1,20 MiB, direct scan dan allocstall_normal +0. Tidak ada kill
selama sampel. Perintah stop Kali pukul 10:59:16 diikuti penghentian
tes oleh pengaman PID. Hasil parsial, durasi berbeda dari ON/10.
Direktori uji bersih, `0x0007`/10 kembali aktif.

Sesudah sampel, `RecentsView.onGestureAnimationStart` 10:59:21.431,
LMKD reinit 10:59:21.478 lalu 9 kill mulai 10:59:21.531. Pola serupa
pada 10:48:24.265 → .322 → .364. Korelasi waktu belum membuktikan
pemicu reinit. `Active(anon)` tetap 19.042.288 kB setelah kedua
container berhenti.

### Patch kebijakan cache Axion

`TaskFragment` memanggil `tuneMemoryParam` saat pergantian aplikasi.
`AxMemoryManager.handleTuneMemoryParam` menjalankan `applyLmkdCameraPolicy`.
Sebelum patch, nilai kamera dan default sama-sama 0 sehingga jalur
nonkamera menulis 0 kembali dan memanggil `ProcessList.updateLmkProps()`.
`patches/axion_sdk/0001-fix-redundant-lmkd-reinit.patch` membandingkan
nilai saat ini dengan target sebelum menulis dan memuat ulang. Pemulihan
default tetap hanya berlaku bila nilai saat ini cocok dengan nilai kamera.
`setCameraTop` tetap dipanggil seperti sebelumnya.

Verifikasi lokal: `git apply --check` dan `bash -n vendorsetup.sh` lolos.
Pada salinan sementara, pemanggilan pertama `applied`, kedua `skip (already applied)`;
reverse check lolos. Metode Java hasil patch dengan pengganti SystemProperties
dan ProcessList lolos 64 kombinasi. Kasus nonkamera 0 → 0 turun dari
1 reload menurut kode awal menjadi 0 pada uji terisolasi.

Build Ninja 14/14 selesai 28 Des. Nomor incremental lokal dan perangkat
berbeda, tetapi hash baseline `framework.jar` serta empat file services
cocok. Bind mount read-only di namespace init, restart Zygote 11:07:07:
`services.jar` `c0c3ce74` → `6a41ff03`, ART/ODEX/VDEX baru
`07eb47ae`/`fd102231`/`8482a92f`. Hash cocok di namespace system_server
baru (1636 → 26050); maps cocok untuk JAR/ODEX/VDEX. `Boot is finished`
11:07:19, Enforcing, ON/10. Dua reinit LMKD saat startup, 0 kill dan
0 fatal signal/exception hingga 11:07:20. Mount hilang saat reboot;
image perangkat belum berubah.

Uji ADB 11:08:52–11:09:12 WIB setelah patch: 6 siklus, masing-masing
Settings → swipe Home (540,2390 → 540,950, 180 ms), lalu Settings →
`APP_SWITCH` → Home. Swipe lambat saat kalibrasi berakhir di Normal,
jadi gunakan `APP_SWITCH` dan cek `mState` Launcher setiap transisi.
12 START Settings, 6 Normal dan 6 Overview terkonfirmasi, 24 callback
`onGestureAnimationStart`, 0 `Properties reinitilized`, 0 kill LMKD,
0 fatal/ANR. PID system_server tetap 26050, cache_percent 0, ON/10.
Sebelumnya ada dua contoh gesture diikuti reinit dalam 47–57 ms.
Tekanan memori sesudah uji rendah (PSI full avg10 0,00%); perbandingan
ini belum mengisolasi efek patch terhadap kill saat import.

### Beban pascapatch, 11:10:15 WIB

ON/10, kedua container berhenti. Ekstraksi F2FS terisolasi lewat shell,
6 Home + 6 Overview terverifikasi. Seperti uji ringan, 0 reinit LMKD
dan 0 fatal/ANR, tetapi 10 kill `low watermark is breached` (adj 975–995)
pukul 11:10:48.641–49.832. Pertama Droidspaces cached adj 995,
`LOW_MEMORY` importance 400, sekitar 12 s setelah callback gesture
terakhir. Proses ekstraksi terpisah dihentikan pengaman pada 34,77 s.
Δ swap-out 0, direct scan 0, allocstall_normal 0, CPU kswapd0 9,43%,
PSI full mem 2,78%. Direktori uji bersih, system_server tetap 26050.
Kill dapat terjadi tanpa reinit. Risiko untuk import foreground adj 0
belum terukur ulang; sampel ini tidak mengukur CMA saat kill.

### Diagnosis zona dan PSI, 28 Des 11:13–11:16 WIB

Patch aktif, swappiness 10, ekstraksi F2FS tanpa gesture. SHA-256 `lmkd`
live dan staging sama (`abc50d3f…`). Hitung dalam halaman 4 KiB seperti
`system/memory/lmkd/lmkd.cpp:2738–2771`: `(MemFree-CmaFree)/4` dibanding
dengan jumlah watermark dan proteksi maksimum setiap zona berisi RAM.

| Zona | min | low | high | proteksi maks |
|---|---:|---:|---:|---:|
| DMA32 | 2175 | 12698 | 20383 | 4977 |
| Normal | 3968 | 23159 | 37175 | 0 |
| Ambang LMKD | 11120 | 40834 | 62535 | sudah masuk |

`mm/page_alloc.c:7544` membatasi faktor skala minimal 110 dan extra free
minimal 32768 KiB meski sysctl terbaca 100 dan 30375. Untuk order 0,
`mm/vmscan.c:4738,4920,5220` dapat menerima satu zona di atas high
setelah pengurangan CMA dan reserve (`mm/page_alloc.c:3319`). Contoh
OFF: Normal tersisa 208 halaman di luar CMA, DMA32 53631, total 53839.
Ini masih di atas low LMKD dan belum membuktikan salah hitung.

* ON 11:13:09: 33,17 s hingga stop, Δ scan/steal kswapd 151569/79720,
  direct scan, allocstall_normal dan swap-out +0. Selama 241 sampel
  termasuk pemulihan minimum non-CMA 44536. Dalam 1,96 s setelah stop,
  PSI full bertambah 1.314.309 µs (133072236 − 131757927), sekitar 67%.
  LMKD membunuh satu proses cached adj 995 pukul 11:13:44.271
  dengan `device is not responding`. Sampling diskret bisa melewatkan
  penurunan singkat. Jangan tafsirkan avg10 sebagai jendela trigger.
* `lmkd.cpp:3052–3076,3146` membedakan min setelah kill, event PSI
  kritis, dan low biasa. `mm/vmscan.c:4882–4985` menandai balance_pgdat
  sebagai memstall; `kernel/sched/psi.c:649–668` bisa menambah full
  saat tick. Kontribusi per tugas belum diukur.
* Kontrol stop lebih awal (<55000 halaman non-CMA): OFF 27,81 s dan
  ON 23,80 s, tanpa kill baru. Keduanya Δ pgscan_kswapd 0 sehingga
  belum membandingkan efektivitas reclaim. Direktori uji bersih, ON/10.

Sebelum memilih perubahan, bandingkan interval reclaim aktif pada kondisi
cache dan beban sebanding, ukur waktu CPU kswapd dan PSI beserta fase
pemulihan. Pisahkan kill cached dari kematian import foreground adj 0.

### Docker di Kali, Droidspaces 7.6.0 pada X670

Ini kasus terpisah dari LMKD. Setelah `allow_sandboxing=1`, `docker
--version` dan Python saat membuat thread keluar 139, sementara systemd
melaporkan `Failed to spawn executor: Argument list too long`. MD5 CLI
sesuai `docker-cli.md5sums`. Dengan filter tambahan yang mengembalikan
`ENOSYS` hanya untuk `clone3` pada ARM64, CLI dan thread Python lolos.
`kernel/fork.c` lokal meneruskan `kargs.stack` ke `_do_fork` tanpa
penyesuaian ke ujung atas stack yang tumbuh ke bawah; `copy_thread`
memakai alamat itu sebagai SP. Ini kandidat masalah backport, bukan bukti
bahwa source lokal sama persis dengan image live.

Shim manual [x670-init.c](../shims/droidspaces/x670-init.c), di luar
build ROM, dipasang hanya pada Kali. Kompilasi dengan Clang NDK r28c:

```sh
aarch64-linux-android31-clang -Wall -Wextra -Werror -static -Os -s \
  shims/droidspaces/x670-init.c -o x670-init
```

`custom_init=/usr/local/sbin/x670-init` meneruskan PID 1 ke `/sbin/init`.
`/usr/local/bin/docker` adalah symlink ke shim yang menjalankan
`/usr/bin/docker`. Filter diwarisi anak, termasuk daemon. Pemanggilan
langsung `/usr/bin/docker` dari shell yang tidak mewarisi filter tetap
berisiko. Tidak ada perubahan SELinux atau binary paket. Jangan aktifkan
Sandboxing pada rootfs yang tidak dipercaya; opsi ini mempertahankan
`CAP_SYS_PTRACE` dan memperluas akses root container.

Uji kedua: Node UID 65532 gagal `listen EPERM`; UID 5000 dengan GID
65532 tidak bisa membuka SQLite. UID 5000 dengan GID 0 dapat membuka
socket dan menulis direktori data group-writable. Tag `latest` **lokal**
berasal dari container yang belum dijalankan dengan perubahan `USER 5000:0`.
GID 0 memberi akses grup root di dalam image. Tag asal dipertahankan.

```text
systemctl is-active docker containerd → active / active
docker version → CLI 28.5.2+dfsg4 server 28.5.2+dfsg4
docker run --rm -p 127.0.0.1:3000:3000 bkimminich/juice-shop
→ Server listening on port 3000
curl http://127.0.0.1:3000/ → HTTP 200, <title>OWASP Juice Shop</title>
```

Instance uji dihentikan. `docker pull` bisa mengganti tag `latest`;
salinan hasil uji `local/juice-shop:x670`. Rollback tag dengan
`docker tag bkimminich/juice-shop:x670-original-d116ce7 bkimminich/juice-shop:latest`.
Untuk rollback shim, kosongkan Custom Init dan lepaskan symlink lokal
setelah memeriksa targetnya, lalu restart Kali. Beberapa unit systemd
termasuk journald masih gagal; hasil ini hanya memvalidasi Docker.

## Fix permanen kernel `#144` & hasil akhir (28 Des 2026)

- **Kernel (`e641931a4` pada branch `x670`, ter-flash di `boot_a`):**
  1. Mematikan MGLRU (`# CONFIG_LRU_GEN is not set`) di `arch/arm64/configs/infinix_x670_defconfig` (selaras dengan `arise_x698_419_defconfig` dan `mt6781-devs/android_kernel_xiaomi_mt6781`). Sebelumnya, perbandingan terhadap `torvalds/linux`, `kerneltoast/simple_lmk`, dan `Fer1d/android_kernel_lge_sdm845` menunjukkan backport MGLRU lokal memakai `update_lru_size()` (termasuk `memcg`) dengan `max_seq[ANON_AND_FILE]` decoupled, dan `nr_active_anon` membengkak melampaui RAM fisik (`2,209,293` vs `nr_anon_pages 51,846`).
  2. Bypass BPF cgroup untuk socket di non-init netns (`if (!net_eq(sock_net(sk), &init_net)) return 0;`) di `kernel/bpf/cgroup.c` pada `__cgroup_bpf_run_filter_sk()`, `__cgroup_bpf_run_filter_sock_addr()`, dan `__cgroup_bpf_run_filter_skb()`. Sebelumnya, program `netd` (`prog_netd_cgroupsock_inet_create`, `bind4`/`bind6`, dan `cgroupskb_{in,e}gress`) menolak `UID >= 10000` (`listen EPERM` sebelum bypass `sk`/`sock_addr`, lalu TCP `TIMEOUT` sebelum bypass `skb`).
- **Device tree (`3ff4212`):** menghapus blok `# LMK` di `configs/props/vendor.prop` agar `lmkd` memakai default high-end AOSP (`system/memory/lmkd/lmkd.cpp`: `psi_complete_stall_ms=700`, `swap_free_low_percentage=10`, `thrashing_limit=100`, `thrashing_limit_decay=10`, `kill_timeout_ms=100`, `swap_util_max=100`, `kill_heaviest_task=false`).
- **Artefak boot:** `boot_a` backup `SHA-256: 9700c679…`, `boot_a` `#144` (`# CONFIG_LRU_GEN is not set`, `Enforcing`, `Sandboxing: enabled`) `SHA-256: 6c126214…`.

### Before vs After (Import `kaliw` `4.1 GB` & Docker `bkimminich/juice-shop`)

| Uji / Metrik | Before (`#142`, MGLRU ON) | After `#143` (tanpa bypass `skb`) | Final `#144` (Classic LRU + full netns BPF bypass) |
|---|---|---|---|
| `CONFIG_LRU_GEN` | `y` | `# CONFIG_LRU_GEN is not set` | `# CONFIG_LRU_GEN is not set` |
| `nr_active_anon` vs `nr_anon_pages` | `2,209,293` vs `51,846` (*bocor*) | `244,946` vs `245,540` | **`242,808` vs `243,339`** (saat import: `583–812 MB` vs `1.18–1.62 GB`) |
| `nr_inactive_anon` | `0` | `4,196` | **`4,149`** |
| `docker run -p 3000:3000 bkimminich/juice-shop` (`User=65532`) | `listen EPERM` | `listen` OK, TCP `TIMEOUT` | **`HTTP 200`** (`127.0.0.1`, `172.17.0.1`, `172.17.0.2`) |
| Import tarball `kaliw` (`4.1 GB`) | Gagal (kill di `Inspecting tarball`) | — | **Sukses** (`13:06:12–13:15:18`, extract `4m01s`, `Post-extraction fixes completed successfully`) |
| Foreground / perceptible kill (`droidspaces`, `documentsui`, `launcher3`, `latinime`) | Ya (`adj 0–200`) | `0` | **`0`** (hanya cached `adj 920–985` di `13:10:16–13:10:18` saat `vendor_a` lama) |
| `allocstall_normal` / `pgscan_direct` | `14,655` / `8,509,186` | `0` / `0` | **`0` / `0`** selama copy & extract (`10` / `2,283` di akhir) |
| `PSI mem full` (`total`) | `14.77–47.70 s` | — | **`2.41 s`** (`avg10 = 0.00–0.66`) |
| Crash buffer | `0` | `0` | **`0`** |

## Rencana awal pasca-build (historis)

1. Flash `vendor.img` ke slot aktif (`vendor_a`) lewat `fastbootd`, lalu reboot.
2. Verifikasi `getprop | grep ro.lmk.` dan `/proc/sys/vm/dirty_*_bytes`.
3. Ulangi workload Droidspaces + copy microSD ke internal dan isi kolom **Sesudah** pada tabel di atas.
4. Catatan terpisah: terdapat 5 AVC denial permissive untuk `comm="droidspaces"` (`ioctl 0x8933` pada `unix_dgram_socket` di domain `u:r:ksu:s0`), tidak terkait dengan kill `lmkd`.
