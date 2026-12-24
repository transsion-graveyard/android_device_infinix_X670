# 013 — Trim Lanjutan (`init.mt6781.usb.rc`, `init.mt6781.rc`, `device.mk`)

## What
1. **`rootdir/etc/init/hw/init.mt6781.usb.rc`:** Dipangkas dari **922 baris (~44 KB) → 102 baris (~4 KB)**, menyisakan hanya `on early-init`, `on post-fs`, `on boot`, `none`, `adb`, `mtp`, `mtp,adb`, `ptp`, `ptp,adb`, `rndis`, dan `rndis,adb`.
2. **`rootdir/etc/init/hw/init.mt6781.rc`:** Menghapus `mkdir /data/vendor/thh` dan `mkdir /data/vendor/audio` (64 → 60 baris).
3. **`device.mk`:**
   - Menghapus `audio_policy.stub`.
   - Menghapus 6 permission XML opsional (`keystore.app_attest_key`, `opengles.aep`, `touchscreen`, `touchscreen.multitouch`, `vulkan.level-1`, `vulkan.version-1_1`), menyisakan `handheld_core_hardware.xml` dan `android.hardware.hardware_keystore.km41.xml`.
4. **Verifikasi `extract-files.py` (`libprocessgroup_shim.so`):** **Dipertahankan** — `readelf -d` pada `hwcomposer.mt6781.so` memastikan `NEEDED: [libprocessgroup_shim.so]` masih aktif dan dirujuk oleh `vendor/infinix/X670/Android.bp`.

## Why
Menghilangkan boilerplate gadget USB MTK (`via_bypass`, `bicr`, `acm_gs0..3`, `atm`, `hid`, `midi`, `mass_storage`, `usb_rawbulk`), direktori data yang tidak digunakan oleh Trustonic/AOSP default audio, serta paket/permission XML yang tidak dibutuhkan untuk barebone boot.

## Who
Dikerjakan dan diverifikasi langsung oleh agen utama atas permintaan pengguna ("trim lanjutan").

## When
2026-12-24.

## Where
- Repo: `android_device_infinix_X670` (branch `crdroid15`).
- Image uji offline: `/home/rd/Projects/android/custom-rom/x670/imgs/vendor_trim_test2.img` (basis: `vendor_trim_test1.img`).
- Device: Infinix X670 (`ASALE37681000041`).

## How
1. Patch offline `vendor_trim_test2.img` (`ext4`, `mount -o loop,rw`, label `security.selinux` dipertahankan dengan `chcon --reference`).
2. Flash via `fastbootd` (`2.976s`) dan verifikasi boot:
   - `BOOT_OK=1` (138s)
   - `getenforce=Enforcing`
   - `init.svc.bootanim=stopped`
   - `sys.usb.state=adb`
   - `ro.hardware.egl=mali`
   - `/dev/mali0 crw-rw-rw- 1 system graphics`
   - **0 crash** di `logcat -b crash`.
