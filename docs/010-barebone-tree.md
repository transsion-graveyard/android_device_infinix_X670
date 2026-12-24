# 010 — Barebone Device Tree Pass (`rootdir/`, `configs/`, `sepolicy/`, `proprietary-files.txt`, `extract-files.py`)

**Status:** Accepted / Verified on Hardware (`vendor.img` **64 MB**, boot bersih!)

## What (Apa)
Memangkas 30+ file tidak terpakai dan ~1,000 baris `proprietary-files.txt` serta menyederhanakan `extract-files.py` agar selaras dengan batas minimal 8 service yang sudah terbukti boot bersih (`009-minimal-boot-results.md`):
- **`rootdir/`**: hapus `init.connectivity.rc`, `init.modem.rc`, `init.sensor_1_0.rc`, `init.mt6781.power.rc` (+ hapus `import`-nya dari `init.mt6781.rc`, `rootdir/Android.bp`, dan `device.mk`).
- **`configs/`**: hapus `configs/audio/{audio_em.xml,audio_policy_configuration_bluetooth_legacy_hal.xml,bluetooth_offload_audio_policy_configuration.xml}` dan `configs/keylayout/mtk-tpd.kl`.
- **`sepolicy/`**: hapus 22 file `.te` untuk domain service yang sudah di-drop (2 di `private/`, 20 di `vendor/`).
- **`proprietary-files.txt`**: hapus seluruh section untuk AEE, Audio MTK (diuji pakai AOSP `audio.primary.default` / `audio_policy.stub`), Bluetooth, Camera, Camera Configurations, DRM, Fingerprint, GNSS, Media, MMAgent, MMS, Neural Networks, Picture Quality, Power, Radio, Radio (IMS), Sensors, Secure Element, Thermal, Transsion Camera, Wi-Fi, dan komentar Xiaomi lama. Hanya menyisakan section inti: Display configs, Fuelgauge, Gatekeeper, Graphics, Keymaster, NVRAM, TEE, kpoc, USB.
- **`extract-files.py`**: disederhanakan (hanya fixup untuk `usb`, `libnvram`, `libsysenv`, dan `hwcomposer.mt6781.so`).

## Why (Mengapa)
Menjaga device tree benar-benar *barebone* dan konsisten — tidak menyimpan blob, fixup, init script, maupun SELinux policy untuk fitur yang sudah dipastikan tidak dibutuhkan agar bisa boot.

## Who (Siapa)
Maintainer device tree Infinix X670.

## When (Kapan)
Tahap 9 rewrite (2026-12-24), setelah matriks batas minimal 8 service (`009`) terverifikasi di hardware.

## Where (Di mana)
- `rootdir/`, `configs/`, `sepolicy/`, `device.mk`, `proprietary-files.txt`, `extract-files.py`

## How (Bagaimana)
1. Hapus file `.rc`, config, dan `.te` yang hanya melayani service hasil drop.
2. Pangkas `proprietary-files.txt` dan `extract-files.py`.
3. Validasi sintaks `extract-files.py`.
4. Verifikasi hardware (`ASALE37681000041`) — **2026-12-24**:
   - **Pass 1 (`vendor_barebone.img`):** `551 MB → 64 MB` (`62M` ter-mount), flash `2.009s`, `sys.boot_completed = 1`, `Enforcing`, 0 crash.
   - **Pass 2 (`vendor_ultra_mali.img`, pure 64-bit blobs + `init.mt6781.rc` 64 baris):**
     - `proprietary-files.txt`: **98 baris** (drop `# NVRAM`, `# Fuelgauge`, `# kpoc`, `AbnormalDisplayLog_dynamic.xml`, `keymaster_attestation*`, `kmsetkey_ca`, `libTEECommon`/`libgz_*`, `libSoftGatekeeper`, 14 lib Graphics unreachable, `libMEOW_gift.so`, dan semua 9 duplikat 32-bit `vendor/lib/*.so`).
     - Bug saat rewrite `init.mt6781.rc`: `surfaceflinger` crash (`uku_open: failed to open device file /dev/mali0`) karena `ueventd.mt6781.rc` hanya memuat `/dev/mali` (tanpa `0`) dan `chmod 666 /dev/mali0` ikut terhapus. Diperbaiki dengan menambahkan `/dev/mali0 0666 system graphics` di `ueventd.mt6781.rc` dan `chmod 0666 /dev/mali0` di `init.mt6781.rc` (`on post-fs`).
     - Hasil cold-boot: `sys.boot_completed = 1`, `init.svc.bootanim = stopped`, SELinux **`Enforcing`**, **0 crash**, **0 `*:E`**.
   - `android.hardware.audio.service` + AOSP `audio.primary.default` berjalan bersih **tanpa satu pun blob audio MTK**.
