# 032 — Tuning `lmkd` & Dirty Writeback untuk Beban Copy microSD + Droidspaces

**Status:** Build verified (`vendor.img` via `ninja`), **pending flash & uji ulang**.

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

## Langkah Berikutnya

1. Flash `vendor.img` ke slot aktif (`vendor_a`) lewat `fastbootd`, lalu reboot.
2. Verifikasi `getprop | grep ro.lmk.` dan `/proc/sys/vm/dirty_*_bytes`.
3. Ulangi workload Droidspaces + copy microSD ke internal dan isi kolom **Sesudah** pada tabel di atas.
4. Catatan terpisah: terdapat 5 AVC denial permissive untuk `comm="droidspaces"` (`ioctl 0x8933` pada `unix_dgram_socket` di domain `u:r:ksu:s0`), tidak terkait dengan kill `lmkd`.
