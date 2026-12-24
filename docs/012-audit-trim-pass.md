# 012 — Audit Trim Pass (Sepolicy, `ueventd.rc`, MEOW/EGL & `mcRegistry`)

## What
1. **Batch 1 — Dead sepolicy, property, dan `ueventd.rc` (`409a043`):**
   - Menghapus 14 file sepolicy mati di `sepolicy/vendor/` dan `sepolicy/public/` (`dontaudit.te`, `trustonic_kmsetkey_ca.te`, `vndservice.{te,contexts}`, `hwservice.{te,contexts}`, `hal_keymint_default.te`, `property.te`, `system_app.te`, `init_insmod_sh.te`, `audioserver.te`, `hal_audio_default.te`, `public/property.{te,contexts}`).
   - Membersihkan rule/context mati (kamera, fingerprint, `storage_dbg`, `health@2.1`, `power-libperfmgr`, `vibrator_single`, gesture/DT2W, torch, TNE, 33W Pump Express/`aichg`, `gf.debug.`) dari `untrusted_app.te`, `device.te`, `file_contexts`, `property_contexts`, `file.te`, `genfs_contexts`, `vendor_init.te`, `charger_vendor.te`, `hal_health_default.te`, `init.te`, `platform_app.te`, `system_server.te`, dan `private/property_contexts`.
   - Menghapus `ro.hardware.kmsetkey=trustonic` dari `configs/props/vendor.prop`.
   - Memangkas `rootdir/etc/ueventd.mt6781.rc` (terpasang di `/vendor/etc/ueventd.rc`) dari 173 baris menjadi 38 baris (menghapus node eMMC, konektivitas/BT/GPS/WiFi/FM/NFC, V4L2, modem/CCCI/TTY/IR, PowerVR SGX, Hotknot/ttyACM0).
   - Total diff: **+9 / -426 baris** di 29 file.
2. **Batch 2 — Offline-verified blob & prop trim (`842be19`):**
   - Menghapus dari `proprietary-files.txt`:
     - `vendor/lib/egl/egl.cfg` (path 32-bit, tidak relevan di Pure 64-bit).
     - `libGLES_meow.so`, `libMEOW_data.so`, `libMEOW_qt.so`, `libMEOW_trace.so` (~2.5 MB).
     - `vendor/lib64/hw/vulkan.mali.so` (10 KB; `vulkan.mt6781.so` sudah symlink ke `libGLES_mali.so`).
     - 13 file non-inti `vendor/app/mcRegistry/*` (termasuk `85fbf4ccc2fd4a32922a4e90c56179de.tabin` sebesar 1.6 MB), menyisakan 10 file inti (`020f*`, `0512*`, `0706*`, `0717*`).
   - Mengubah `ro.hardware.egl=meow` → `ro.hardware.egl=mali` di `configs/props/vendor.prop`.
   - `proprietary-files.txt` turun dari **98 → 74 baris**.

## Why
Menekan ukuran `vendor.img` dan menghilangkan konfigurasi/SELinux policy mati setelah tree dipangkas ke batas minimal 8 service (`docs/009`–`docs/011`), tanpa mengganggu boot maupun Trustonic Keymaster/Gatekeeper.

## Who
Audit dilakukan oleh subagent `Barebone DT Trim Auditor`, implementasi & verifikasi hardware oleh agen utama atas persetujuan pengguna.

## When
2026-12-24.

## Where
- Repo: `android_device_infinix_X670` (branch `crdroid15`).
- Image uji offline: `/home/rd/Projects/android/custom-rom/x670/imgs/vendor_trim_test1.img` (basis: `vendor_pure64_ext4_ae.img`).
- Device: Infinix X670 (`ASALE37681000041`).

## How
1. Audit referensi silang (`git grep`) di `sepolicy/` sebelum menghapus type/file agar tidak ada referensi menggantung.
2. Patch offline `vendor_trim_test1.img` (`ext4`, `mount -o loop,rw`): hapus `egl.cfg`, 4 lib `MEOW`, `vulkan.mali.so`, 13 file `mcRegistry`, update `build.prop` (`ro.hardware.egl=mali`, hapus `ro.hardware.kmsetkey`). Ruang terpakai turun **93M → 88M (-5 MB)**.
3. Flash via `fastbootd` (`3.067s`) dan verifikasi boot:
   - `sys.boot_completed=1`
   - `getenforce=Enforcing`
   - `init.svc.bootanim=stopped`
   - `ro.hardware.egl=mali`
   - `ro.hardware.kmsetkey` kosong
   - `/dev/mali0 crw-rw-rw- 1 system graphics`
   - Trustonic Keymaster (`TlcTeeKeyMaster: TEE_Update / TEE_Finish exiting with 0`)
   - **0 crash** di `logcat -b crash`.

## Follow-up (Opsional)
- `rootdir/etc/init/hw/init.mt6781.usb.rc` (922 baris / 44 KB) masih dapat dipangkas terpisah bila diperlukan.
- `device.mk` (`audio_policy.stub`, XML permission opsional) dan `extract-files.py` (`libprocessgroup_shim.so`) dapat diverifikasi saat rebuild server berikutnya.
- Regenerasi `vendor/infinix/X670` di server via `./extract-files.py /home/ikanbandengultra/Infinix-X670` setelah commit disinkronkan.
