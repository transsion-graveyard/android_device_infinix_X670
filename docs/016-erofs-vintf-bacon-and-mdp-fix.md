# 016 — Migrasi `erofs`, Stock `ueventd.rc`, VINTF/OTA `m bacon`, & Fix MDP Wallpaper

## What
1. **Migrasi semua partisi dinamis ke `erofs` (`f58e6a4`):** `system`, `system_ext`, `product`, dan `vendor` diubah dari `ext4` ke `erofs` di `BoardConfig.mk`.
2. **Stock `vendor/etc/ueventd.rc` tanpa `blob_fixup` (`e2bfac2`, `11b73a2`):** Menghapus `rootdir/etc/ueventd.mt6781.rc` dan menyalin `vendor/etc/ueventd.rc` asli dari firmware dump lewat `proprietary-files.txt`. Permission `/dev/mali0` diatur oleh `chmod 0666 /dev/mali0` di `init.mt6781.rc` (sesuai perilaku stock).
3. **VINTF FCM minimal (`3e55721`):** Menambahkan `configs/vintf/framework_compatibility_matrix.xml` untuk mendeklarasikan `android.hardware.health` v3 dan `android.hardware.usb` v3 (`optional="true"`).
4. **Custom kernel & `m bacon` (`50d245b`, `f2143b7`):**
   - Menambahkan kembali `PRODUCT_OTA_ENFORCE_VINTF_KERNEL_REQUIREMENTS := false` di `device.mk` (custom kernel `4.19.325-cip121-st5+` sengaja berbeda pada 4 flag racing/Droidspaces).
   - Menambahkan kembali `AB_OTA_UPDATER := true` dan `AB_OTA_PARTITIONS := boot product system system_ext vendor vbmeta vbmeta_system` sebelum `inherit-product vendor/infinix/X670/X670-vendor.mk` agar `delta_generator` berhasil memaketkan OTA zip.
5. **Fix blank wallpaper di HWC `DEVICE` (`9c230ea`):** Mengembalikan 4 baris `chmod 0640` + `chown system system` untuk `/dev/mtk_mdp` dan `/dev/mdp_sync` di `on post-fs` pada `rootdir/etc/init/hw/init.mt6781.rc`.

## Why
- **`erofs`:** Memangkas ukuran `vendor.img` (`88 MB ext4` → **`47 MB erofs`**, turun ~91.5% dari baseline 551 MB) dan mempercepat flash.
- **Stock `ueventd.rc`:** Menghilangkan duplikasi pemeliharaan file manual; node hardware tak terpakai bersifat harmless.
- **FCM minimal:** `manifest.xml` masih memakai `target-level="6"` sementara HAL `health` dan `usb` sudah AIDL v3, sehingga `check_vintf_all` membutuhkannya.
- **Fix MDP:** Tanpa permission `0640 system:system`, `/dev/mtk_mdp` dan `/dev/mdp_sync` tetap `0600 root:root` → `hwcomposer` gagal `E MDP : DpSync: createFence error -1, 9, Bad file descriptor` → layer yang di-scale seperti wallpaper tampil blank pada komposisi `DEVICE` (ikon/status bar normal, mode `CLIENT` normal).

## Who
- User & agen (branch `crdroid15` → `minimum-lineage-22.2` / `rewrite-lineage-22.2`).

## When
- 2026-12-24 / 2026-12-25.

## Where
- `BoardConfig.mk`
- `device.mk`
- `lineage_X670.mk`
- `proprietary-files.txt`
- `configs/vintf/framework_compatibility_matrix.xml`
- `rootdir/etc/init/hw/init.mt6781.rc`
- Dihapus: `rootdir/etc/ueventd.mt6781.rc`

## How (Verifikasi & Hasil Build)
- **`m bacon` (`userdebug`, all `erofs`) berhasil:**
  - `crDroidAndroid-15.0-20261224-X670-v11.17.zip`: **1.1 GB**
  - `vendor.img`: **47 MB** (`erofs`, rebuild terbaru dengan fix MDP `9c230ea`: `vendor_final_erofs.img`, `48,873,472` bytes)
  - `product.img`: **353 MB** (`erofs`)
  - `system_ext.img`: **454 MB** (`erofs`)
  - `system.img`: **548 MB** (`erofs`)
  - `boot.img`: **32 MB**
- **Fix MDP (`9c230ea`):** Diverifikasi live di perangkat — error `DpSync: createFence error` hilang dan wallpaper tampil normal pada `Comp Type = DEVICE`.
- **Catatan perilaku barebone:** App `Settings` langsung exit saat membuka dashboard (`ServiceNotFoundException: No service published for: wifi` di `DeviceNamePreferenceController`) karena Wi-Fi belum aktif.
