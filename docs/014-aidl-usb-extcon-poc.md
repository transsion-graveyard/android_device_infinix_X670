# 014 — PoC Source-Built AIDL `IUsb` v3 (`extcon` Backend)

## What
- Menambahkan PoC service source-built **`android.hardware.usb-service.mediatek-legacy`** (`aidl/usb/{Android.bp,android.hardware.usb-service.mediatek-legacy.rc,android.hardware.usb-service.mediatek-legacy.xml,service.cpp,Usb.h,Usb.cpp}`).
- Menghapus 3 blob prebuilt `# USB` (`android.hardware.usb@1.2-service-mediatekv2{,.rc,.xml}`) dari `proprietary-files.txt` (`74 → 69` baris).
- Menghapus **`libbase_shim`** dari `device.mk` dan fixup `usb@1.2` dari `extract-files.py` (kini hanya tersisa 1 shim: `libprocessgroup_shim.so`).

## Why
`hardware/mediatek/aidl/usb/Usb.cpp` meng-hardcode `/sys/class/typec/` yang **tidak ada** di kernel Infinix X670 (`MT6781`), sehingga menyebabkan bug *charging only*. Kernel X670 sebenarnya mengekspos:
- `/sys/class/extcon/extcon0/state` (`USB=1` / `USB-HOST=0`)
- `/sys/devices/platform/mt_usb/usb_role/mt_usb-role-switch/role` (`device` / `host`)
- `/sys/devices/platform/mt_usb/portmode`
- `/config/usb_gadget/g1/UDC`

Nama binary `android.hardware.usb-service.mediatek-legacy` dipilih agar tidak bentrok dengan `hardware/mediatek/aidl/usb/` dan otomatis mendapat label SELinux `u:object_r:mtk_hal_usb_exec:s0` dari `device/mediatek/sepolicy_vndr/basic/non_plat/file_contexts:776`.

## Who
Dikerjakan dan diverifikasi langsung oleh agen utama atas permintaan pengguna ("buat poc").

## When
2026-12-24.

## Where
- Repo: `android_device_infinix_X670` (branch `crdroid15`), direktori `aidl/usb/`.
- Image build server: `out/target/product/X670/vendor.img` (**89 MB `ext4`**) → `/home/rd/Projects/android/custom-rom/x670/imgs/vendor_aidl_usb_poc.img`.
- Device: Infinix X670 (`ASALE37681000041`).

## How
1. Implementasi `aidl/usb/Usb.cpp`:
   - `readExtconState()` memetakan `USB=1` → `DEVICE/SINK/UFP`, `USB-HOST=1` → `HOST/SOURCE/DFP`, selain itu `NONE`.
   - Thread `ueventWork()` memantau `SUBSYSTEM=extcon` / `extcon_usb` / `mt_usb-role-switch` dan memanggil `notifyPortStatusChange`.
   - `switchRole()` menulis `device`/`host` ke `/sys/devices/platform/mt_usb/usb_role/mt_usb-role-switch/role`.
   - `enableUsbData()` menulis `musb-hdrc` atau `none` ke `/config/usb_gadget/g1/UDC`.
2. Build `m vendorimage` di server: sukses pada percobaan pertama (**08:55**), lulus `precompiled_sepolicy` + `apex_sepolicy_tests`, ukuran **`vendor.img` = 89 MB `ext4`**.
3. Verifikasi hardware (`ASALE37681000041`):
   - `BOOT_OK=1` (144s), `Enforcing`, `init.svc.bootanim=stopped`, `sys.usb.state=adb`, **0 crash**.
   - `android.hardware.usb-service.mediatek-legacy` berjalan sebagai `system` (PID 769) dan terdaftar sebagai `android.hardware.usb.IUsb/default`.
   - Node `/sys/devices/platform/mt_usb/{portmode,usb_role/mt_usb-role-switch/role}` berpemilik `system:system` (`0664`).
   - **0 SELinux denial** dari `mtk_hal_usb`.

## Verifikasi `UsbService` Penuh & End-to-End Mode USB
Kedua permission XML ditambahkan ke `device.mk` dan diuji offline pada `vendor_aidl_usb_test.img` (96 MB `ext4`). Hasil `dumpsys usb` di perangkat (`Enforcing`, `BOOT_OK=1` pada 140s, **0 crash**):
- `feature:android.hardware.usb.accessory` & `feature:android.hardware.usb.host` aktif.
- `device_manager`: `current_functions_applied=true`, `connected=true`, `configured=true`, `sink_power=true`, `kernel_state=CONFIGURED`.
- `port_manager`: `usb_hal_version=20` (AIDL `IUsb` v3), `id=port0`, `supported_modes=dual`, `connected=true`, `current_mode=ufp`, `power_role=sink`, `data_role=device`, `can_change_mode=true`, `can_change_data_role=true`, `usb_data_status=enabled`.

### Fix Trigger MTP/PTP (`6993bf7`)
- Saat uji MTP pertama, `sys.usb.config=mtp,adb` namun `idProduct` nyangkut di `0x2005` (`rndis,adb`) dan `f1` tidak di-symlink ke `ffs.mtp`, karena trigger masih menunggu `vendor.usb.ffs.{mtp,ptp}.ready=1` (kosong di Android 15).
- Setelah syarat tersebut dihapus dari `rootdir/etc/init/hw/init.mt6781.usb.rc`, **4/4 mode USB lulus end-to-end**:
  - **PTP:** `0e8d:200c`, `ptp,adb`, `f1 → ffs.ptp`, `f2 → ffs.adb`
  - **RNDIS (Tethering):** `0e8d:2005`, `rndis,adb`, `f1 → rndis.gs4`, `f2 → ffs.adb`
  - **MTP:** `0e8d:201d`, `mtp,adb`, `f1 → ffs.mtp`, `f2 → ffs.adb`
  - **Default / ADB:** `0e8d:201c`, `adb`, `f1 → ffs.adb`

## Follow-up
- Uji fisik kabel OTG untuk memvalidasi `switchRole()` (host/DFP) dan apakah VBUS ikut naik tanpa kontrol charger tambahan.
- `configs/props/system.prop` juga sudah dihapus (`d3a822b`) karena seluruh isinya opsional untuk barebone boot.
