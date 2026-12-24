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

## Follow-up
- Untuk mengaktifkan & menguji `UsbService` penuh (MTP, PTP, USB tethering/RNDIS, dan OTG host switching via Settings), tambahkan `android.hardware.usb.host.xml` & `android.hardware.usb.accessory.xml` ke `device.mk` (saat ini sengaja belum ada di barebone sehingga `dumpsys usb` melaporkan `Can't find service: usb`).
- Uji fisik kabel OTG untuk memastikan apakah `usb_role-switch` saja cukup atau perlu tambahan kontrol VBUS/charger.
