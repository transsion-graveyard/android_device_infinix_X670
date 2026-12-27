# 030 — Offline Charger (`kpoc_charger`) C11 di `vendor/TranssionParts`

## 5W+1H Ringkas

- **What:** Mengganti blob stock `system/bin/kpoc_charger` + `system/lib64/libshowlogo.so` dengan implementasi C11 bersih di `vendor/TranssionParts/kpoc_charger/` (hanya link `libc`, `liblog`, `libz`).
- **Why:** Setup stock di Android 16 QPR2 menampilkan indikator sekali lalu mati/tidak merespons tombol Power karena bentrok dengan `vendor.charger` (`class charger`), tidak ada `vendor.health-mediatek`/`vendor.light-default` di `on charger`, dan `libshowlogo.so` bergantung pada ABI `libgui.so`/`libui.so` yang berubah.
- **Who / Where:** `vendor/TranssionParts/kpoc_charger/` + `vendor/TranssionParts/sepolicy/vendor/{kpoc_charger.te,file_contexts}`, diintegrasikan di `device/infinix/X670/{device.mk,proprietary-files.txt,rootdir/etc/init/hw/init.mt6781.power.rc}`.
- **When:** 2026-12-27 (`lineage_X670-bp4a-user`, SELinux `Enforcing`, kernel `4.19.325-cip121-st5+`).
- **How:** DRM dumb buffer double-buffered (`/dev/dri/card0..3`) dengan fallback `fbdev` (`/dev/graphics/fb0` + `/dev/tty0` `KD_GRAPHICS` untuk kompatibilitas MT6768/X6812B), parser native MTK `logo_a`/`logo_b`, `epoll` + `NETLINK_KOBJECT_UEVENT` + `evdev KEY_POWER`, dan log persisten `/metadata/kpoc.log` (capped `256 KB`).

---

## Arsitektur & Peta `logo.bin` X670

- Binary terinstal di `/vendor/bin/kpoc_charger` (`~43 KB`), `init_rc: ["kpoc_charger.rc"]`, berjalan di domain `u:r:charger_vendor:s0` dengan `stop vendor.charger` saat `init.svc.vendor.charger=running`.
- Container `logo_a`/`logo_b` (`magic=0x58881688`, header `512` byte, tabel di offset `0x200`): **`61` slot**, zlib-compressed, **32-bit `BGRA`** (`alpha=0xFF`).

| Slot | Dimensi | Isi |
|---:|---|---|
| `0`, `38` | `1080×2400` | Boot logo (`Infinix` + `Powered by android`) |
| `1`, `37` | `1080×2400` | Full battery `100%` (normal) |
| `2` | `1080×2400` | Outline baterai + petir kuning (background normal) |
| `3` | `1080×2400` | Charger OV / error |
| `4–13` | `42×60` | Digit `0–9` putih |
| `14` | `48×60` | Simbol `%` putih |
| `15–24` | `224×12` | 10 frame animasi gelombang cairan hijau |
| `25–34` | `1080×2400` | Low battery merah (tanpa kabel) |
| `35` | `1080×2400` | Low battery dasar (garis hijau `x=427..650`, `y=1367..1396`) |
| `36` | `224×1` | Garis solid hijau (`#25B64E`) pengisi cairan |
| `39–41` | `1080×2400` | Low battery + petir kuning + kabel |
| `42` | `1080×2400` | Super Charge `100%` (hijau glow) |
| `43–48` | `1080×2400` | Super Charge animasi fill (6 frame) |
| `49–58` | `42×60` | Digit `0–9` hijau |
| `59` | `48×60` | Simbol `%` hijau |
| `60` | `1080×2400` | Layar `FASTBOOT` |

Koordinat overlay `1080×2400` (cocok dengan `libshowlogo.so` & bounding box):
- Teks persen: top `y=873`, center `x=540`, digit `42×60`, `%` `48×60`.
- Isi & gelombang cairan: `x=427..650` (`w=224`), `y=1020..1396`, wave tinggi `12 px`.

---

## Timeline Debug & Perbaikan

| Tahap | Gejala / Bukti Log | Akar Masalah | Fix |
|---|---|---|---|
| 1 | `cat: /metadata/kpoc.log: No such file or directory`; `console-ramoops-0`: `avc: denied { execute } name="kpoc_charger" tcontext=u:object_r:vendor_file:s0` (`status 127`) | `system/sepolicy/vendor/hal_health_default.te:13` hanya mengizinkan `domain_trans(init, hal_health_default_exec, charger_vendor)` | Tambah `/vendor/bin/kpoc_charger u:object_r:hal_health_default_exec:s0` di `sepolicy/vendor/file_contexts` |
| 2 | `ls: /dev/block/by-name/logo: No such file or directory` | X670 memakai slot A/B (`logo_a`/`logo_b`, `ro.boot.slot_suffix=_b`) | Tambah `open_logo_auto()` membaca `ro.boot.slot_suffix` lalu fallback `logo` |
| 3 | `init_power: cap=0 online=0 mv=0` → `RB_POWER_OFF` di `t=6.0s` | `/sys/class/power_supply/*` adalah symlink `u:object_r:sysfs:s0`; `charger_vendor` belum punya `sysfs:lnk_file read` | Tambah `allow charger_vendor sysfs:lnk_file read;` di `kpoc_charger.te` |
| 4 | `power: open .../fast_chg_indicator failed: ENOENT`; `cap=100 online=0 mv=4444` → `RB_POWER_OFF` di `t=6.0s` | `fast_chg_indicator` tidak ada di X670; `mt-charger-det` baru selesai BC1.2 (`VBUS_VALID`) di `t=11.0s` sehingga `online` masih `0` di `t=4.4s` | Ganti probe dengan `usb/quick_charge_type` + `ADC_Charger_Voltage >= 3500` dan tambah `BOOT_GRACE_MS=15000` |
| 5 | Layar menyala sendiri setelah resume (`t=66.186`, `t=87.185`) | `hide_screen()` memanggil `show_screen()` tanpa syarat setiap resume suspend (termasuk bangun karena alarm `charger_thread`) | Saat resume tetap gelap dengan `screen_tfd=1500ms`; hanya `KEY_POWER` yang menyalakan layar |
| 6 | Klik Power wake tidak menyala (`key: POWER_UP was_down=0 screen_on=0`) | `input_read_fd()` menguras `DOWN` + `UP` dalam satu batch sehingga `was_down=0` | `on_input_event()` memproses semua event berurutan; `INPUT_POWER_UP && !screen_on` selalu memanggil `show_screen()` |
| 7 | `render: mode=fast_full slot=42` bolak-balik dengan `mode=full slot=1` pada `vbus=5251 mV` | `battery/charge_type` di `mtk_battery.c:582-586` selalu `Fast` saat `3.1V <= vbat < 4.45V`; `usb/quick_charge_type` di `mtk_chg_type_det.c:470-531` sempat fluktuasi `0 ↔ 1` | Hapus fallback `battery/charge_type`; pakai `(fast >= 2) \|\| (fast == 1 && (vbus_mv < 0 \|\| vbus_mv >= 7000)) \|\| (vbus_mv >= 7000)` |
| 8 | Tombol Power tidak merespons setelah `hide_screen` (`suspend: enter` tanpa `suspend: resume`) | `write("/sys/power/state", "mem")` hang di mode `on charger` baik pada `s2idle` maupun `deep` (`PM: suspend entry (deep)` di `console-ramoops-0`) | Hapus panggilan `power_enter_suspend()` dari `hide_screen()`; blank display + backlight `0` + lepas wakelock dengan `epoll_wait()` tetap hidup |
| 9 | Audit `/boost` (P0–P3 lintas MTK/X6812B) | `BGRA32`-only, `fbdev` belum lengkap (`FBIOPAN_DISPLAY`/`KD_GRAPHICS`), `realloc(out, 0)` UAF, 32-bit `off_t`, overflow `yres * 2u`, `klog` underflow & tanpa batas ukuran, FD leak error path, polling 150ms | Semua diperbaiki di `vendor/TranssionParts` commit `9cf6b59` |

---

## Kesalahan & Pelajaran Utama

1. **Jangan asumsi arti node sysfs atau enum — baca source kernel dulu.**
   - `battery/charge_type = Fast` di `mtk_battery.c` bukan indikator fast charge, melainkan CC charging normal (`3.1V <= vbat < 4.45V`).
   - `usb/quick_charge_type` di `mtk_chg_type_det.c` adalah `0=NORMAL, 1=FAST, 2=FLASH, 3=TURPE`. Sempat terpasang `fast >= 2` tanpa membaca enum terlebih dulu sehingga harus direvisi setelah cek source.
2. **Cek catatan dan repo referensi sebelum menebak.**
   - `device_infinix_X6812B` (`AGENTS.md`) sudah mendokumentasikan dua hal krusial sejak awal: (a) kegagalan offline charger tidak selalu masuk `pstore` sehingga butuh `/metadata/kpoc.log` (`CLOCK_BOOTTIME` + `fsync`), dan (b) memindahkan daemon ke `charger_vendor` wajib mengecek seluruh grant dari 3 file `kpoc_charger.te` di `device/mediatek/sepolicy_vndr/`.
3. **Jangan berasumsi tidak bisa diuji — coba dulu.**
   - Rebuild `kpoc_charger` lewat `ninja -f out/combined-lineage_X670.ninja kpoc_charger` hanya butuh **11–25 detik** tanpa bootstrap Soong.
   - Uji userspace via `adb push` + `mount --bind` tetap berguna untuk memverifikasi `display_open`, `logo_b`, `input_open`, `uevent_open`, `power_supply`, `wakelock`, `backlight`, dan `epoll` sebelum mem-flash `vendor.img`.
4. **Bedakan noise log lama dari boot terbaru.**
   - Karena `/metadata/kpoc.log` awalnya append-only, baris `SETCRTC failed: Permission denied` dari smoke test userspace ikut terbaca saat melihat boot offline charging berikutnya. Selalu gunakan separator sesi (`=== start pid=... bootreason=... ===`) dan bersihkan log sebelum uji ulang.
5. **Verifikasi `file_contexts` & symlink sysfs sejak awal.**
   - Transisi `init` → `charger_vendor` hanya sah dari `hal_health_default_exec` (`system/sepolicy/vendor/hal_health_default.te:13`).
   - Akses `/sys/class/power_supply/*` membutuhkan `sysfs:lnk_file read`.
6. **Gunakan `skipGlobs 0` setiap kali menambah file sumber baru.**
   - Menambah `src/klog.c` ke `Android.bp` saat `skipGlobs 1` aktif menyebabkan `undefined symbol: klog_printf` karena `kpoc_charger.rsp` masih memakai daftar objek lama.

---

## Verifikasi Live Terakhir (X670, `user`, `Enforcing`)

Dari `/metadata/kpoc.log` (`t=4.297`–`94.812`, **0 error / 0 denial**):
- `display_open: ok is_drm=1 1080x2400 stride=4320 bpp=32 max_bl=255`
- `logo_open: ok path=/dev/block/by-name/logo_b count=61`
- `input_open: count=3`, `uevent_open: fd=7`
- `t=4.453`: `psy: ac=0 usb=0 chg=0 mtk=-1 vbus=5222 qc=0 cap=100` → `init_power: online=1`
- `t=4.481`: `render: mode=full slot=1 cap=100` (stabil sepanjang 90 detik)
- `t=8.026`: `psy: ac=0 usb=1 chg=1 mtk=-1 vbus=5279 qc=0 cap=100 st=Charging`
- `t=14.483` → `14.611`: auto-blank bersih (`hide_screen: blank=0`)
- `t=18.832`, `30.307`, `88.275`, `90.920`, `91.530`, `92.792`: toggle layar Power ON/OFF responsif; tetap gelap `48 detik` (`40.8s` → `88.2s`) tanpa menyala sendiri
- `t=93.309` → `94.812`: long-press Power `1.5 s` → `reboot: power key long press -> reboot (cmd=0x1234567)`

## Belum Diuji

- Cabut kabel saat offline charging → debounce `1.5 s` → `RB_POWER_OFF`.
- Tampilan animasi gelombang (`mode=normal`, `cap < 100%`) dan `mode=fast` pada charger HV/PD asli.
- Uji build ARM 32-bit dan runtime `fbdev` (`KD_GRAPHICS` / `RGB565` / `BGR565` / `FBIOPAN_DISPLAY`) di perangkat MTK lain seperti X6812B.
