# Out-of-tree patches for Infinix X670 (crDroid 15)

Apply from the ROM root (`~/crdroid`) before building `system.img`:

```bash
git -C frameworks/base apply device/infinix/X670/patches/frameworks_base/0001-Process-detect-big-little-clusters-dynamically.patch
```

- `frameworks_base/0001-Process-detect-big-little-clusters-dynamically.patch`: fixes hardcoded `4+4` cluster assumption (`small={0..3}`, `big={4..7}`) in AxionAOSP `BoostFrameworkService` (`android_os_Process_setThreadAffinity`), detecting clusters dynamically from `cpuinfo_max_freq` (MT6781 6+2: `small={0..5}`, `big={6,7}`). Verified A/B in [docs/027-performance-tuning.md](../docs/027-performance-tuning.md).
