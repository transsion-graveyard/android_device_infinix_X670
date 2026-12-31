# 033 — Play Store App Visibility (`ro.opengles.version` & dEQP) dan Investigasi Play Integrity

## Ringkasan

- **Gejala:** Play Store menampilkan `This app isn't compatible with your device anymore` untuk Firefox (`org.mozilla.firefox`) dan `This app is available only for your other devices` untuk Mobile Legends (`com.mobile.legends`), serta Play Integrity hanya mengembalikan `MEETS_BASIC_INTEGRITY` (`Device is not certified` di Play Protect certification).
- **Akar masalah Play Store:** `ro.opengles.version` tidak diset di `build.prop` mana pun sehingga `pm list features` melaporkan `feature:reqGlEsVersion=0x0`. File `android.software.opengles.deqp.level.xml` dan `android.software.vulkan.deqp.level.xml` juga hilang dari `/vendor/etc/permissions/`.
- **Perubahan:**
  - `lineage_X670.mk` (commit `69fc86f`): menyamakan `PRODUCT_MANUFACTURER=INFINIX`, `PRODUCT_SYSTEM_NAME=X670-GL`, `DeviceName=Infinix-X670`, `DeviceProduct=X670-GL`, dan `BuildDesc=... release-keys`.
  - `configs/props/vendor.prop`: menambah `ro.opengles.version=196610` (`0x30002`, OpenGL ES 3.2).
  - `device.mk`: menambah `android.software.opengles.deqp.level-2020-03-01.xml` dan `android.software.vulkan.deqp.level-2020-03-01.xml` ke `/vendor/etc/permissions/`.

## Bukti Before vs After

### 1. OpenGL ES Version & Play Store

| Pemeriksaan | Before | After |
|---|---|---|
| `getprop ro.opengles.version` | *(kosong; tidak ada di `build.prop`)* | `196610` (terverifikasi live pasca-flash `slot=_b`, `Enforcing`, `boot_completed=1`) |
| `pm list features \| grep reqGlEsVersion` | `feature:reqGlEsVersion=0x0` | `feature:reqGlEsVersion=0x30002` |
| `/vendor/etc/permissions/*deqp*` | tidak ada | `android.software.opengles.deqp.level.xml` (`920 B`, feature `132383489`) & `android.software.vulkan.deqp.level.xml` (`915 B`, feature `132383489`) |
| Crash buffer & AVC (`keymaster`/`keystore`/`mobicore`/`gatekeeper`) | — | Crash buffer kosong, 0 AVC denial |
| Play Store (`org.mozilla.firefox`, `com.mobile.legends`) | `This app isn't compatible with your device anymore` / `This app is available only for your other devices` | **Muncul kembali di Play Store** (user verified) |

Referensi yang dibandingkan:
- Stock dump X670 (`vendor/build.prop:118`, `system/system/build.prop:78`): `ro.opengles.version=196610` + XML `opengles`/`vulkan` dEQP.
- `mt6781-devs/android_device_xiaomi_fleur`: `ro.opengles.version=196610` + XML dEQP (`2023-03-01`).
- Branch `infinity-bp4a` & `origin/lineage-23.2-infinity`: `ro.opengles.version=196610` + XML dEQP (`2020-03-01` & `2021-03-01.prebuilt.xml`).
- `core_64_bit_only.mk`: identik antara `infinity-bp4a` dan `rewrite-lineage-23.2`.

### 2. Investigasi Play Integrity (`MEETS_BASIC_INTEGRITY`)

Hasil yang sudah diverifikasi langsung dari perangkat (`slot=_b`, `BP4A.251205.006`, `Enforcing`):

- **Key Attestation TEE (`AndroidKeyStore`, ekstensi `1.3.6.1.4.1.11129.2.1.17`):**
  - `attestationVersion=4`, `keymasterVersion=41`, `attestationSecurityLevel=1 (TrustedEnvironment)`
  - `rootOfTrust.deviceLocked=True`, `rootOfTrust.verifiedBootState=0 (Verified / GREEN)`
  - `rootOfTrust.verifiedBootHash=b7e4b11de995c2bdb5840cca8032dc6d7be09704d9e51b4a412d97bc36768ee1` (identik dengan `ro.boot.vbmeta.digest`)
  - `rootOfTrust.verifiedBootKey=4ffc881faafb2d1af7dd40cfba4ca90464b4f5689ef7f4ec3a0fe7b741440688` (berbeda dari SPKI SHA-256 `external/avb/test/data/testkey_rsa2048.pem`: `27f501a0...`)
  - `osVersion=160000`, `osPatchLevel=202612`, `vendorPatchLevel=20261201`, `bootPatchLevel=20261201`
  - Signature rantai `CERT_0..CERT_3` valid dan **tidak ada** di daftar revokasi Google (`https://android.googleapis.com/attestation/status`, 1.827 entri).
- **Blob & service TEE vs stock dump:**
  - `/vendor/app/mcRegistry/` identik 100% dengan stock (`diff` kosong).
  - `vendor.mediatek.hardware.keymaster_attestation@1.1-service`, `...-impl.so`, dan `.rc`-nya memiliki SHA-256 identik dengan stock (`ea5a3211...`, `f691446e...`, `c5bb0b4f...`). Di stock `.rc` bernilai `disabled`, hanya dijalankan oleh `factory_init.rc:431` dan `meta_init.rc:232`, dan hanya mengekspor `attestKeyInstall`/`attestKeyCheck`.
- **Override `ro.boot.*`:** `SetSafetyNetProps()` di `system/core/init/property_service.cpp:1169` memaksa `ro.boot.vbmeta.avb_version=1.0` dan `ro.boot.veritymode=enforcing` meskipun `/proc/cmdline` berisi `1.2` dan `disabled`.
- **Uji `CANNOT_ATTEST_IDS` (`-66`):** bahkan setelah `BRAND`/`DEVICE`/`PRODUCT`/`MANUFACTURER`/`MODEL` disamakan eksak dengan stock `vendor/build.prop` (`Infinix` / `Infinix-X670` / `X670-GL` / `INFINIX` / `Infinix X670`), `TlcTeeKeyMaster: TEE_AttestKey` tetap mengembalikan `-66`, lalu retry tanpa `ATTESTATION_ID_*` berhasil (`0`) dan `Finsky` mencatat `Integrity key attestation record generated successfully`.
- **Uji `resetprop` prop stock + `security_patch=2024-02-05`:** Play Integrity tetap `MEETS_BASIC_INTEGRITY` (`deviceAttributes.sdkVersion: 36`).
- **Sisa faktor belum terisolasi:** mismatch `osVersion=160000` / `osPatchLevel=202612` di TEE vs fingerprint `:13/`, `verifiedBootKey` custom LK, artefak root `/system/bin/su` + `/data/adb/ksu`, dan `-66` (`CANNOT_ATTEST_IDS`).
