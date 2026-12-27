# 029 — Deep Sleep (`deep` vs `s2idle`) & Investigasi Wakeup Modem

Tanggal: 26 Des 2026

## Ringkasan

- `mt6781.dts` mengatur `suspend-method = "s2idle"`, sehingga `mtk_lpm_init()` memaksa `mem_sleep_current = PM_SUSPEND_TO_IDLE` dan mendaftarkan `mt6781_suspend_s2idle_prompt()`/`reflect()`. Pada setiap wakeup di dalam loop `s2idle`, keduanya memanggil `syscore_suspend()`/`syscore_resume()`, menyebabkan spin loop ~190 µs (`R12_SCP2SPM_WAKEUP_B` / `R12_CCIF0_EVENT_B`).
- **Fix yang dipasang & di-flash (`vendor_a`):**
  - `rootdir/etc/init/hw/init.mt6781.power.rc`: `write /sys/power/mem_sleep deep` pada `on boot`, serta `write /sys/devices/platform/bootdevice/clkgate_enable 1` pada `on charger` dan `on property:sys.boot_completed=1`.
  - `configs/props/vendor.prop`: 5 properti Fast Dormancy (`ro.vendor.mtk_fd_support=1`, `persist.vendor.radio.fd.{counter=150,off.counter=50,r8.counter=150,off.r8.counter=50}`).
  - `host_init_verifier` exit `0`, SHA-256 staging dan perangkat cocok, `sys.boot_completed=1`, SELinux `Enforcing`, `0` denial `mem_sleep`/`clkgate`/`vendor_init`, crash buffer kosong.

## Matriks Uji A/B (`deep` dengan USB terpasang)

| Kondisi | `last_suspend_time` (hardware sleep) | `last_resume_reason` | Temuan Utama |
|---|---:|---|---|
| Baseline `s2idle` (Wi-Fi + LTE) | — | — | `445` `R12_CCIF0_EVENT_B` (~190 µs loop); boot sebelumnya `189` `R12_SCP2SPM_WAKEUP_B` |
| `deep`, Airplane ON, Wi-Fi OFF (USB terpasang) | **7.94 s** | `330 mt6358-rtc` | `CCIF_AP_DATA` = 0; dibangunkan timer charger (~10 s) |
| `deep`, Airplane ON, Wi-Fi ON (USB terpasang) | **10.26 s** | `330 mt6358-rtc` | `CCIF_AP_DATA` = 0; dibangunkan timer charger (~10 s) |
| `deep`, Airplane OFF, Wi-Fi ON (USB terpasang) | **1.64 – 2.95 s** | `""` (`Resume cause unknown`) | `CCIF_AP_DATA` +1 (IRQ 28), `ttyC0` aktif |

Kesimpulan penting: wakeup dini `1.64–2.95 s` saat `deep` **bukan** disebabkan USB (`usb_top_sel`/`infra_icusb`), melainkan **aktivitas modem seluler (`CCIF_AP_DATA` / `ttyC0`)**.

## Soak Semalaman (8 jam 08 menit, `23:54 → 08:01`, `mem_sleep=s2idle [deep]`)

Delta dari `uptime=662.27s` ke `29930.31s` (`29.268 s` total):

| Metrik | Hasil | Catatan |
|---|---:|---|
| `total suspend time` | **19.089,4 s** (65,2%) | Terbatas wakeup modem |
| `suspend overhead` | 1.222,3 s (4,18%) | Turun dari 50,5% (`s2idle`) |
| `wakeup165 [timerfd]` | +80,8 s (0,28%) | Turun dari 50,4%; `Abort: Pending [timerfd]` = **0** (dari 100%) |
| `wakeup154 NETLINK` | +59,7 s (0,20%) | Turun dari 21,3% |
| `DhcpClient.wlan0.TIMEOUT` | **0** | Hanya `RENEW` normal 7× |
| `success` / `fail` | `+2.753` / `+285` | `9 → 2.762` / `5 → 290` (`failed_freeze=169`, `failed_suspend=55`, `failed_suspend_late=6`, `sync_time=104`, abort `ttyC0` `28+17=45`, backoff `259`, sleep-between `338.000 ms`) |
| `WakeupInfo: unknown` (`CCIF_AP_DATA` IRQ 28) | **2.705** (98,3%) | ~1 wakeup tiap **7,05 s** tidur; IRQ 28 `4.281 → 12.208` (`+7.927`) |
| `wakeup37 ttyC0` (`/vendor/bin/gsm0710muxd`) | **+47m 40s** (`+2.860 s`) | `tt` `149,5 s → 3.009,7 s`, `ac` `209 → 5.091` (`+4.882`), `wc` `0 → 2.843` |

## Bukti Aktivitas Modem & Analisis `md1img_a` (`MOLY.LR13.R2.MP.V97.6.P21`)

- `dumpsys suspend_control_internal` (awal): wakelock `ttyC0` **124 aktivasi / 2.265 event / 100.512 ms** pada uptime ~362 s (~27,8% waktu aktif). Setelah soak (`active_count=5.331`, `expire_count=5.331`, `total_time_ms=3.153.167 ms`): rata-rata **591 ms** per aktivasi karena `drivers/misc/mediatek/eccci/port/port_proxy.c:1012` menahan `port->rx_wakelock` selama `HZ/2` (**500 ms**) pada setiap paket RX CCCI.
- Distribusi `+EDMFAPP: 21001` di `logcat -b radio` (jendela 3 jam 02 menit, `05:03 → 08:05`, total `RmcOemUrcHandler:` 4.329 baris):
  - **`21001,9,1` (SIM2, GSM 2G BCCH SI):** **1.646×** (**95,9%**, ~1 tiap **6,6 s**; pasangan SI2quater/SI13 tiap 30 s + burst SI3/SI4 tetangga).
  - **`21001,7,0` (SIM1, LTE 4G MIB/SIB):** **71×** (**4,1%**, ~1 tiap **154 s / 2,57 menit**).
  - URC lain hampir nihil (`+EXLCE` 6×, `+ECCAUSE` 1×).
- **Sumber di firmware modem (`md1img_a`, MIPS16e `md1rom` tidak terkompresi, base `0x90000000`):**
  - Modul telemetri kustom Transsion DMF: `DMF_CUST_TRANS_SIM_APP_ID` (`va 0x91197328`), `dmf_custom_em_rrm_si_msg_info_handler` (2G GSM SI), `dmf_custom_em_errc_eutra_rrc_message_s_handler` (4G LTE MIB/SIB), `dmf_custom_em_fdd_sibe_3g_bcch_info_handler` (3G UMTS BCCH SI), `protocol/dmf/common/dmf_at_hdlr.c`, `protocol/dmf/common/dmf_base.c`, `protocol/layer4/atp/src/atp_mt_msgs.c` (`+EDMFAPP: %d`).
  - `persist.vendor.radio.oem_urc_enable` sudah default `"0"` di `RmcOemUrcHandler::handleOemUrc` (`0x34b3b0` di `libmtk-ril.so`). Mengabaikan URC di AP tidak menghentikan wakeup `CCIF_AP_DATA` / `ttyC0` karena pesan sudah dikirim modem.
- **Probe AT read-only via `/dev/socket/rild-atci` (`RecordStream` 4-byte BE + AT string):**
  - `AT` → `OK` (slot 0 & slot 1).
  - `AT+EAPC?` → `+EAPC: 0` (pseudo-cell detection sudah mati).
  - `AT+ZZZZZZ=?` → `+CME ERROR: 100` (command tidak dikenal).
  - `AT+EDMFAPP` dikenali modem tetapi **semua bentuk yang diuji mengembalikan `+CME ERROR: 50`** (`incorrect parameters`): `=?`, `?`, `=3,2101`, `=3,21001` (slot 0 & 1), `=2,21001`, `=6,21001`, `=0,21001`, `=4,21001`, `=5,21001`, `=21001,0`, `=20001,0`, `=1,21001,0`, `=0,21001,0`, `=3,21001,0`, `=6,4`.
  - `AT+ERAT?`: slot 0 = `+ERAT: 7,0,6,4,0` (**LTE**); slot 1 = `+ERAT: 3,1,0,0,0` (**GSM-only**).
- **Temuan & fix RAT SIM2:** `preferred_network_mode=9,9` dan `allowedNetworkTypesForReasons=user=316295` di kedua SIM, `ro.vendor.md_mims_support=3`, `persist.vendor.mims_support=2`, namun **`persist.vendor.radio.mtk_ps2_rat` belum diset** di `vendor.prop`, sehingga SIM2 turun ke 2G (`raf2=65536`, `rilj_nw_type2=1`, CS `GSM`, PS `OUT_OF_SERVICE`).
  - **Uji live `setprop persist.vendor.radio.mtk_ps2_rat Lf/Lt/W/G` + restart `vendor.ril-daemon-mtk`:**
    - Kedua SIM langsung aktif di **4G LTE** (CS+PS `IN_SERVICE`, Band 8 EARFCN 3500 / Band 3 EARFCN 1850, `persist.vendor.radio.simswitch=1`, SELinux context `u:object_r:vendor_mtk_radio_prop:s0`, crash buffer kosong).
    - Jendela 177 s (`08:17:05 → 08:20:02`, USB terpasang): **`+EDMFAPP: 21001,9,1` (2G GSM) turun ke `0`** (dari ~1 tiap 6,6 s). `21001,7,0` = 7 (2 burst), `21001,7,1` = 13 (5 burst saat reselection Band 3 ↔ Band 8).
    - Sudah ditambahkan permanen ke `configs/props/vendor.prop` (belum di-rebuild/flash ke `vendor_a`; aktif saat ini lewat `persist.*`).
- `R12_SCP2SPM_WAKEUP_B` turun menjadi **0** setelah pindah ke `deep`.

## Soak 31 Menit Dual-LTE (`08:26:38 → 08:57:51`, `mem_sleep=s2idle [deep]`, `ps2_rat=Lf/Lt/W/G`)

Delta dari `uptime=31406.13s` ke `33287.68s` (`1.881,6 s` total; `batterystats` layar mati `30m 45s` realtime / `8m 13s` uptime, Doze `93,4%`, partial wakelock `3,22 s`, discharge **`0 mAh`**):

| Metrik | Hasil | Catatan |
|---|---:|---|
| `deep sleep` (layar mati) | **73,5%** (`22m 33s / 30m 46s`) | Naik dari 48,6% (`s2idle`) dan 65,2% (`deep` GSM+LTE) |
| `suspend overhead` | +127,2 s (6,9%) | |
| `wakeup165 [timerfd]` | +8,1 s (0,43%) | Tetap bersih |
| `wakeup154 NETLINK` | +6,0 s (0,32%) | Tetap bersih |
| `+EDMFAPP: 21001,9,1` (GSM 2G) | **0** | Tereliminasi 100% |
| `+EDMFAPP: 21001,7,0` / `7,1` (LTE) | **2.258** / **1.971** | Burst SIB/cell-reselection LTE pada kedua SIM (`4.229` total) |
| `WakeupInfo: unknown` (`CCIF_AP_DATA`) | **+277** dari `+285` suspend sukses (**97,2%**) | ~1 wakeup tiap **4,88 s** tidur; IRQ 28 `16.659 → 21.299` (`+4.640`) |
| `wakeup37 ttyC0` | **+329,3 s** (`+5m 29s`) | `ac +311`, `ec +4.865`, `wc +595` (wakelock `HZ/2` = 500 ms per paket) |
| `fail` / backoff | `+52` / `+43,3 s` | `failed_freeze +33`, `failed_suspend +11`, `failed_suspend_late +2`, `new backoffs +40` |

## Soak 35 Menit Dual-LTE + Kernel `#142` (`port_proxy.c` `50 ms`, `09:10:06 → 09:45:57`)

Patch `drivers/misc/mediatek/eccci/port/port_proxy.c:1012` (`__pm_wakeup_event(port->rx_wakelock, jiffies_to_msecs(HZ/2))` → `50` ms) di-build dan di-flash ke `boot_a` (`#142 SMP PREEMPT`, SHA-256 `f904b03d…`, `Enforcing`, `LTE,LTE`, crash buffer kosong).

Delta dari `uptime=40.07s` ke `2203.37s` (`batterystats` layar mati `35m 12s` realtime / `7m 18s` uptime, Doze `94,0%`, partial wakelock `5,98 s`, discharge **`0 mAh`**):

| Metrik | Hasil | Perbandingan vs 31 mnt (`HZ/2`) |
|---|---:|---|
| `deep sleep` (layar mati) | **79,3%** (`27m 53s / 35m 12s`) | Naik dari **73,5%** (dan 48,6% `s2idle`) |
| `wakeup37 ttyC0` | **+144,2 s** (`6,8%`) | Turun ~62% dari `+329,3 s`; avg hold `~120 ms` (turun 5× dari `591 ms`) |
| `suspend overhead` | +157,4 s (`7,4%`) | `348/353` (`98,6%`) bangun oleh `unknown` (`CCIF_AP_DATA` IRQ 28, `+4.964`) |
| `backoff sleep` / `fail` | +54,9 s / `+81` | `failed_freeze=64`, `userspace-abort ttyC0=25`, `sync_time=15`, `ttyC0=8`, `new backoffs=68` |
| `wakeup165 [timerfd]` / `NETLINK` | `0,48%` / `0,33%` | Tetap bersih |
| `+EDMFAPP: 21001,7,0` / `7,1` (LTE) | **2.367** / **2.453** | `4.820` total; tetap menjadi penghalang utama di atas ~80% |

## Verifikasi Toggle Resmi `AT+EDMFAPP=21001,0,0` & `x670_dmf_disable` (`99,5%`)

Dekompilasi read-only `md1rom` (`md1img_a`, MIPS16e LE, VA base `0x90000000`, offset file `0x200`; tanpa mem-patch biner bertanda tangan `cert1`/`cert2`):

- **`dmf_custom_em_errc_eutra_rrc_message_s_handler` (`0x9029d478..0x9029d4d6`):** memeriksa dua byte enable global (`0x22d3ca39` dan **`0x22d3ca40`**) sebelum mengirim URC `+EDMFAPP: 21001,7,<ps_id>`. Jika `*(u8*)0x22d3ca40 == 0`, handler langsung `return`.
- **Dispatcher AT (`0x9028fae8..0x9028fb92`):** membutuhkan **3 argumen integer** `(app_id, value_id, value)` pada offset `msg+8`, `msg+32` (tag `+40==2`), dan `msg+56` (tag `+64==2`). Itu sebabnya percobaan 1–2 argumen sebelumnya selalu mengembalikan `+CME ERROR: 50`.
- **Handler `21001` (`0x9029a298..0x9029a300`):** `AT+EDMFAPP=21001,0,0` memanggil `0x9501a0d0(ps)` untuk tiap `ps` dengan `0x22f6318c[ps] == 0` lalu menyetel `*(u8*)0x22d3ca40 = 0` (`21001,0,1` mengembalikan ke `1`).

Uji soak bersih layar mati tanpa USB dan tanpa koneksi TCP wireless ADB (dual-LTE `by.U` + `Telkomsel`, Wi-Fi ON, `batterystats`, crash buffer `0`):

| Uji | Jendela | Deep sleep | `uptime` | `ttyC0` | `CCIF_AP_DATA` | `+EDMFAPP` | Doze | Discharge |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `21001,0,0` + Power Save ON | `15m 11,656s` | **99,5%** | `4,205 s` (`0,5%`) | `129 ms` (`3×`) | `+2` total | **`0`** | `100,0%` | `50 mAh` (`99→98%`) |
| `21001,0,0` **tanpa Power Save** | `15m 19,978s` | **99,5%** | `5,017 s` (`0,5%`) | `127 ms` (`3×`) | `+2` total | **`0`** | `100,0%` | **`0 mAh`** (`98→98%`) |

*(Catatan: selama TCP wireless ADB masih terhubung aktif, paket keepalive `wlan0` memicu `R12_CONN2AP_SPM_WAKEUP_B` 9/13 log SPM sehingga deep sleep terbaca `41,4%`; setelah `adb disconnect`, `R12_CONN2AP` turun ke hampir nol dan deep sleep langsung mencapai `99,5%`.)*

### Permanenisasi di Device Tree (`vendor_a`)

- **`dmf_disable/`** (`Android.bp`, `x670_dmf_disable.c`, `x670_dmf_disable.rc`): binary C kecil `vendor: true` (`liblog`) + init script terpisah `/vendor/etc/init/x670_dmf_disable.rc` (`class late_start`, `user radio`, `group radio`, `oneshot`, dipicu saat `sys.boot_completed=1`). Mengirim `RecordStream` 4-byte BE + `AT+EDMFAPP=21001,0,0` ke `/dev/socket/rild-atci` (`u:object_r:gsmrild_socket:s0`), retry maks 15× jeda 2 s.
- **`sepolicy/vendor/x670_dmf_disable.te` + `file_contexts`:** hanya `gsmrild_socket:sock_file w_file_perms` + `unix_socket_connect(x670_dmf_disable, rild_atci, rild)`.
- **`device.mk`:** ditambahkan di blok `# Modem DMF telemetry disable` terpisah.
- **Verifikasi build & boot:** `host_init_verifier` exit `0`, `m -k 0 vendorimage` (`lineage_X670-bp4a-user`, `WITH_GMS=true`) sukses (`sepolicy_neverallows` & `apex_sepolicy_tests` lolos), di-flash ke `vendor_a` via `fastbootd` (sekalian membawa `persist.vendor.radio.mtk_ps2_rat=Lf/Lt/W/G`). Pasca-reboot: `Enforcing`, `mem_sleep=s2idle [deep]`, `persist.vendor.radio.mtk_ps2_rat=Lf/Lt/W/G`, `x670_dmf_disable: sent AT+EDMFAPP=21001,0,0 -> OK`, **0 AVC denial**, `EDMFAPP_10S=0`, crash buffer `0`, dual-LTE `IN_SERVICE`.

## Belum Diverifikasi / Tindak Lanjut

1. Uji panggilan masuk/keluar, SMS, dan data seluler nyata untuk memastikan tidak ada efek samping dari helper `0x9501a0d0(ps)` saat `AT+EDMFAPP=21001,0,0`.
2. Soak semalaman layar mati tanpa USB di kondisi pemakaian harian untuk mengonfirmasi konsumsi `%`/jam.
3. Pertimbangkan `suspend-method = "system"` di `mt6781.dts` agar `mt6781_suspend_system_prompt()`/`reflect()` (`md_slp_duration`) teregistrasi bila `dtb` disinkronkan.
