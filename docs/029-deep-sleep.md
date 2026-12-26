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

## Bukti Aktivitas Modem Saat Idle (`Airplane OFF`, Wi-Fi ON, layar mati)

- `dumpsys suspend_control_internal`: wakelock `ttyC0` mencapai **124 aktivasi / 2.265 event / 100.512 ms** pada uptime ~362 s (~27,8% waktu aktif).
- `logcat -b radio` (20 s idle): 77 baris total, **10 URC `+EDMFAPP: 21001,...`** (~1 tiap 1,88–2,0 s) dari `RmcOemUrcHandler` (SIM1 LTE dan SIM2 GSM BCCH SI).
- `R12_SCP2SPM_WAKEUP_B` turun menjadi **0** setelah pindah ke `deep`.

## Belum Diverifikasi / Tindak Lanjut

1. Identifikasi sumber yang mengaktifkan `+EDMFAPP: 21001` di firmware modem / NVRAM (string `21001` tidak ditemukan di `vendor/infinix/X670/proprietary`, hanya `AT+EDMFAPP=3,...` di `libmtk-ril.so`).
2. Soak layar mati tanpa USB (15–30 menit) di Wi-Fi + data seluler setelah sumber `ttyC0`/`CCIF_AP_DATA` tertangani, untuk mengukur persentase deep sleep akhir.
3. Pertimbangkan `suspend-method = "system"` di `mt6781.dts` agar `mt6781_suspend_system_prompt()`/`reflect()` (`md_slp_duration`) teregistrasi bila `dtb` disinkronkan.
