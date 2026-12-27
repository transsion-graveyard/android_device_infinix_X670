# 031 — PowerOffAlarm & `PowerOffAlarmBridge` (Google Clock Support)

**Status:** Accepted / Live Verified (`SET`, `UPDATE`, `CANCEL`, RTC auto-boot `bootreason=rtc`, alarm berbunyi di Google Clock, 0 error / 0 AVC denial)

## 5W+1H

- **What (Apa):** Mengaktifkan kembali `PowerOffAlarm` (`hardware/mediatek/packages/PowerOffAlarm`), menambahkan RRO `overlay/PowerOffAlarmResOverlay` (memaksa driver `rtc`), serta membuat `PowerOffAlarmBridge` di `vendor/TranssionParts/PowerOffAlarmBridge/` agar Google Clock (`com.google.android.deskclock`) dan aplikasi jam lain ikut menggerakkan power-off alarm MTK.
- **Why (Mengapa):**
  1. `PowerOffAlarm` sebelumnya di-drop pada eksperimen minimal boot (`docs/008`).
  2. Default `config_powerOffAlarmDrivers` (`timerfd,alarm,rtc`) memilih `timerfd` (karena `CLOCK_POWER_OFF_ALARM=12` terdefinisi di `device/common/kernel-headers/include/uapi/linux/time.h:90`), yang di kernel MT6781 memicu `alarm1m15s = 1` dan melewatkan `fdput(f)` di `fs/timerfd.c:483`.
  3. Build `WITH_GMS=true` memasang `PrebuiltDeskClockGoogle_76007351` (`overrides: ["DeskClock"]`) yang tidak mengirim broadcast `org.codeaurora.poweroffalarm.action.{SET,CANCEL}_ALARM`.
- **Who (Siapa):** Maintainer device tree Infinix X670.
- **When (Kapan):** 2026-12-27 (`lineage_X670-bp4a-user`, SELinux `Enforcing`, kernel `4.19.325-cip121-st5+ #142`).
- **Where (Di mana):**
  - `device/infinix/X670/device.mk` (`PowerOffAlarm`, `PowerOffAlarmResOverlay`, `PowerOffAlarmBridge`)
  - `device/infinix/X670/overlay/PowerOffAlarmResOverlay/{Android.bp,AndroidManifest.xml,res/values/config.xml}`
  - `vendor/TranssionParts/PowerOffAlarmBridge/{Android.bp,AndroidManifest.xml,src/org/lineageos/poweroffalarm/bridge/NextAlarmReceiver.java}`
- **How (Bagaimana):**
  - `AlarmManagerService.java:237-239` mengirim `ACTION_NEXT_ALARM_CLOCK_CHANGED` dengan `FLAG_RECEIVER_INCLUDE_BACKGROUND` setiap kali aplikasi jam mana pun memanggil `setAlarmClock()`.
  - `PowerOffAlarmBridge` (`sharedUserId="android.uid.system"`, `directBootAware="true"`, `exported="false"`) membaca `AlarmManager.getNextAlarmClock()`, menyimpan `last_alarm_time` di device-protected `SharedPreferences`, lalu meneruskan `SET_ALARM`/`CANCEL_ALARM` secara eksplisit ke `com.qualcomm.qti.poweroffalarm`.
  - `PowerOffAlarm` menggunakan `RtcDriver.cpp` (`RTC_POFF_ALM_SET` → `rtc_mt6358.c:1030`) tanpa patch `frameworks/base` maupun `hardware/mediatek`.

---

## Kenapa Driver `rtc` (Bukan `timerfd` atau `alarm`)

| Driver | Izin Node Live | Perilaku Kernel MT6781 (`4.19`) | Status |
|---|---|---|---|
| `timerfd` (`CLOCK_POWER_OFF_ALARM=12`) | anon fd | `fs/timerfd.c:454` set `alm.enabled = 5` → `alarm1m15s = 1` (bangun 1 menit lebih awal lagi di luar `config_preBootMillis=150s`), `return 0;` di baris 483 tanpa `fdput(f)` | Tidak dipilih |
| `alarm` (`/dev/alarm`) | `crw------- root:root` | `ANDROID_ALARM_POWER_ON_LOGO=7` | Tidak dapat dibuka oleh UID `system` |
| `rtc` (`/dev/rtc0`) | `crw-r----- system:system u:object_r:rtc_device:s0` | `RTC_POFF_ALM_SET` set `alm.enabled = 3` (enable dengan logo, tanpa `alarm1m15s`) / `4` (disable) | Dipakai (`PowerOffAlarmResOverlay`) |

---

## Error vs Working (Snippet)

### 1. Sebelum Overlay & Saat Alarm Terlalu Dekat (< `config_preBootMillis`)
```text
# Alarm dipasang hanya ~65 detik ke depan (default config_preBootMillis=150000 ms)
12-27 19:48:55.145  2750  2750 D PowerOffAlarmBridge: org.codeaurora.poweroffalarm.action.SET_ALARM time=1798375800000
12-27 19:48:55.253  5042  5042 D PowerOffAlarm: trying driver config rtc
12-27 19:48:55.258  5042  5042 D PowerOffAlarm: selected driver rtc
12-27 19:48:55.261  5042  5042 D PowerOffAlarmBroadcastReceiver: alarmTime=1798375800000 alarmInPref=0
12-27 19:48:55.263  5042  5042 W PowerOffAlarm: 1798375800000 is too early, current time is 1798375735263!
```

### 2. Siklus `SET` → `UPDATE` → `CANCEL` di Google Clock (Working)
```text
# SET alarm 19:53 WIB
12-27 19:50:00.084  2750  2750 D PowerOffAlarmBridge: org.codeaurora.poweroffalarm.action.SET_ALARM time=1798375980000
12-27 19:50:00.103  5042  5042 D PowerOffAlarmBroadcastReceiver: alarmTime=1798375980000 alarmInPref=1798375800000
[  114.070692] (6)[5042:i.poweroffalarm]rtc_mt6358: set al time = 2026/12/27 12:50:29 (3)
[  114.070701] -(6)[5042:i.poweroffalarm]rtc_mt6358: mtk_rtc_set_pwron_alarm_time

# UPDATE (hapus 19:53 -> otomatis pindah ke 19:55 WIB)
12-27 19:52:08.632  2750  2750 D PowerOffAlarmBridge: org.codeaurora.poweroffalarm.action.SET_ALARM time=1798376100000
12-27 19:52:08.642  5042  5042 D PowerOffAlarmBroadcastReceiver: alarmTime=1798376100000 alarmInPref=1798375980000
[  242.609856] (2)[5042:i.poweroffalarm]rtc_mt6358: set al time = 2026/12/27 12:52:29 (3)

# CANCEL (toggle 19:55 OFF)
12-27 19:52:24.337  2750  2750 D PowerOffAlarmBridge: org.codeaurora.poweroffalarm.action.CANCEL_ALARM time=1798376100000
12-27 19:52:24.344  5042  5042 D PowerOffAlarmBroadcastReceiver: alarmTime=1798376100000 alarmInPref=1798376100000
[  258.311293] (1)[5042:i.poweroffalarm]rtc_mt6358: set al time = 1970/01/01 00:00:00 (4)
```

### 3. Uji Wake-Up Fisik (`reboot -p` dengan USB Tercolok)
- Alarm dipasang di `19:57:00 WIB` (`1798376220000`), RTC diprogram ke `2026/12/27 12:54:29 (3)` (`19:54:29 WIB`).
- Hasil: `kpoc_charger` berjalan normal pada `cap=95%` (`mode=normal slot=2`), HP otomatis menyala ke Android di `19:54` (`bootreason=rtc`, `bootmode=normal`, `sf_stop_bootanim: 22538 ms`), dan Google Clock membunyikan alarm di `19:57`.

```text
bootreason=rtc
bootmode=normal
12-27 19:55:05.620   958   993 I sf_stop_bootanim: 22538
[    4.472] init_power: cap=95 online=1 fast=0 ov=0 full=0 low=0 mv=4410
[    4.499] render: mode=normal slot=2 cap=95
[    8.049] psy: ac=0 usb=1 chg=1 mtk=-1 vbus=5222 qc=0 cap=95 st=Charging hl=Good
[   14.631] hide_screen: blank=0
```

---

## Kesalahan & Yang Benar

- **Mengira `com.qualcomm.qti.poweroffalarm` tidak cocok untuk MediaTek:** Nama package & permission `org.codeaurora.*` dipertahankan hanya untuk kompatibilitas `DeskClock` dan pemetaan `device/mediatek/sepolicy_vndr/basic/non_plat/seapp_contexts:1`. Jangan di-rename.
- **Mengira `PowerOffAlarm` otomatis jalan dengan Google Clock:** Pada build `WITH_GMS=true`, `PrebuiltDeskClockGoogle_76007351` menimpa `DeskClock` AOSP/Lineage sehingga tidak mengirim `org.codeaurora.poweroffalarm.action.*`. Solusi bersih tanpa patch framework adalah `PowerOffAlarmBridge` via `ACTION_NEXT_ALARM_CLOCK_CHANGED`.
- **Mengira `CANCEL_ALARM` bisa dikirim tanpa `time`:** `PowerOffAlarmBroadcastReceiver.java:43` mengecek `isCancelAlarm && alarmTime == alarmInPref`. Bridge wajib menyimpan `last_alarm_time` di device-protected `SharedPreferences` dan mengirim nilai yang sama persis saat membatalkan.
- **Mengira `timerfd` aman karena `CLOCK_POWER_OFF_ALARM` ada di header:** Selalu cek implementasi driver di kernel (`fs/timerfd.c` + `rtc-mt6358.c`) dan izin node live (`/dev/alarm` vs `/dev/rtc0`).

---

## Catatan Terbuka
- `config_preBootMillis` masih default `150000` (2,5 menit); karena `sf_stop_bootanim` X670 hanya `~22,5 s`, nilai bisa diturunkan ke `60000`–`90000` bila diinginkan.
- Perlu dikonfirmasi ulang skenario bangun otomatis **tanpa kabel USB** dan **dengan PIN/pola aktif (BFU)**.
