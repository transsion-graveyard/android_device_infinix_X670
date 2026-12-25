#!/usr/bin/env python3
#
# SPDX-FileCopyrightText: The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#
"""Fast workflow helper for android_device_infinix_X670."""

import argparse
import os
import subprocess
import sys

SSH_HOST = os.environ.get("X670_SSH_HOST", "ikanbandengultra@kitkat.serverhive.in")
SSH_PORT = os.environ.get("X670_SSH_PORT", "5156")
ROM_ROOT = os.environ.get("X670_ROM_ROOT", "/home/ikanbandengultra/crdroid")
SERVER_DUMP = os.environ.get("X670_SERVER_DUMP", "/home/ikanbandengultra/Infinix-X670/vendor")
LOCAL_DUMP = os.environ.get(
    "X670_LOCAL_DUMP",
    "/home/rd/Projects/android/kernel/x670/Infinix-Note-12-X670-13-11/vendor",
)
ADB = os.environ.get("ADB", os.path.expanduser("~/Android/Sdk/platform-tools/adb"))


def ssh_run(script: str, check: bool = True) -> subprocess.CompletedProcess:
    return subprocess.run(
        ["ssh", "-p", SSH_PORT, SSH_HOST, script],
        check=check,
    )


def cmd_elf_audit(args: argparse.Namespace) -> int:
    roots = args.paths
    py = f"""
import re, os, subprocess
ROOT = {ROM_ROOT!r}
DUMP = {SERVER_DUMP!r}
roots = {roots!r}
inst = open(f"{{ROOT}}/out/soong/installs-lineage_X670.mk", errors="replace").read()
known = {{os.path.basename(m) for m in re.findall(r"out/target/product/X670/[^\\s:]*lib64/([A-Za-z0-9@._+-]+\\.so):", inst)}}
prop_dir = f"{{ROOT}}/vendor/infinix/X670/proprietary/vendor/lib64"
if os.path.isdir(prop_dir):
    known |= {{os.path.basename(f) for f in os.listdir(prop_dir) if f.endswith(".so")}}
compat_bp = f"{{ROOT}}/hardware/lineage/compat/Android.bp"
compat = set(re.findall(r"^\\s{{0,8}}name:\\s*\\"([^\\"]+)\\"", open(compat_bp).read(), re.M)) if os.path.exists(compat_bp) else set()

def find_in_dump(so):
    for d in ("lib64", "lib64/hw"):
        p = f"{{DUMP}}/{{d}}/{{so}}"
        if os.path.exists(p):
            return p, f"vendor/{{d}}/{{so}}"
    return None, None

q = list(roots)
seen = set()
to_add = set()
unres = set()
while q:
    rel = q.pop(0)
    if rel in seen:
        continue
    seen.add(rel)
    p = f"{{DUMP}}/{{rel}}"
    if not os.path.exists(p):
        unres.add(f"NOFILE:{{rel}}")
        continue
    out = subprocess.run(["readelf", "-d", p], capture_output=True, text=True).stdout
    for n in re.findall(r"Shared library: \\[([^\\]]+)\\]", out):
        if n in known:
            continue
        sp, srel = find_in_dump(n)
        if sp:
            if srel not in seen:
                to_add.add(srel)
                q.append(srel[len("vendor/"):])
        else:
            unres.add(n)

banned = [x for x in sorted(to_add) if any(k in x.lower() for k in ("megvii", "sensetime", "sense_time"))]
conflicts = [os.path.basename(x)[:-3] for x in sorted(to_add) if os.path.basename(x)[:-3] in compat]
soname_bad = []
for x in sorted(to_add):
    p = DUMP + "/" + x[len("vendor/"):]
    out = subprocess.run(["readelf", "-d", p], capture_output=True, text=True).stdout
    for l in out.splitlines():
        if "SONAME" in l:
            sn = l.split("[")[1].split("]")[0]
            if sn != os.path.basename(p):
                soname_bad.append((x, sn))

print(f"add_libs={{len(to_add)}} unresolved={{len(unres)}} compat_conflicts={{len(conflicts)}} banned={{len(banned)}} soname_bad={{len(soname_bad)}}")
for x in sorted(unres):
    print(f"  UNRES: {{x}}")
for x in conflicts:
    print(f"  COMPAT: {{x}}")
for x in banned:
    print(f"  BANNED: {{x}}")
for x, sn in soname_bad:
    print(f"  SONAME: {{x}} ({{sn}})")
if {args.print_list!r}:
    for x in sorted(to_add):
        print(x)
"""
    return ssh_run(f"python3 - <<'PY'\n{py}\nPY", check=False).returncode


def cmd_g_checks(args: argparse.Namespace) -> int:
    script = f"""bash -eo pipefail -c '
cd {ROM_ROOT}
echo "=== G1: extract-files.py idempotency ==="
if [ "{args.extract}" = "True" ]; then
  (cd device/infinix/X670 && ./extract-files.py ~/Infinix-X670 > ~/x670-regen.log 2>&1) || {{ tail -n 20 ~/x670-regen.log; exit 1; }}
fi
md5sum vendor/infinix/X670/Android.bp vendor/infinix/X670/X670-vendor.mk > /tmp/x670_h
(cd device/infinix/X670 && ./extract-files.py ~/Infinix-X670 >/dev/null 2>&1)
md5sum -c /tmp/x670_h && rm -f /tmp/x670_h

echo "=== G2: artefact ownership ==="
python3 - <<PY
import re, os
DEV="device/infinix/X670"; VND="vendor/infinix/X670"
t={{}}
def add(d,s): t.setdefault(d,[]).append(s)
for mk in [f"{{VND}}/X670-vendor.mk", f"{{DEV}}/device.mk", f"{{DEV}}/lineage_X670.mk"]:
    if not os.path.exists(mk): continue
    txt=open(mk,errors="replace").read().replace("\\\\\\n"," ")
    for src,dst in re.findall(r"([^\\s:]+):\\$\\(TARGET_COPY_OUT_VENDOR\\)(/[^\\s]+)", txt):
        add("vendor"+dst, f"COPY:{{os.path.basename(src)}}")
bp=open(f"{{VND}}/Android.bp",errors="replace").read()
for kind,pat in [("prebuilt_etc_xml",r"prebuilt_etc_xml \\{{(.*?)\\n\\}}"),
                 ("install_symlink",r"install_symlink \\{{(.*?)\\n\\}}"),
                 ("cc_prebuilt_binary",r"cc_prebuilt_binary \\{{(.*?)\\n\\}}")]:
    for m in re.finditer(pat, bp, re.S):
        b=m.group(1); nm=re.search(r"name:\\s*\\"([^\\"]+)\\"",b); nm=nm.group(1) if nm else "?"
        if kind=="prebuilt_etc_xml":
            sub=re.search(r"sub_dir:\\s*\\"([^\\"]+)\\"",b); fn=re.search(r"src:\\s*\\"([^\\"]+)\\"",b)
            if sub and fn: add("vendor/"+sub.group(1)+"/"+os.path.basename(fn.group(1)), f"ETC_XML:{{nm}}")
        elif kind=="install_symlink":
            loc=re.search(r"installed_location:\\s*\\"([^\\"]+)\\"",b)
            if loc: add("vendor/"+loc.group(1).lstrip("/"), f"SYMLINK:{{nm}}")
        else:
            st=re.search(r"stem:\\s*\\"([^\\"]+)\\"",b)
            if st: add("vendor/bin/hw/"+st.group(1), f"PREBUILT:{{nm}}")
bad=[(d,s) for d,s in t.items() if len(s)>1]
print(f"conflicts: {{len(bad)}}")
for d,s in bad:
    print(" ",d); [print("    <-",x) for x in s]
assert not bad
PY

echo "=== G3: vendor vs compat ==="
python3 - <<PY
import re
def bp_names(p):
    return set(re.findall(r"^\\s{{0,8}}name:\\s*\\"([^\\"]+)\\"", open(p, errors="replace").read(), re.M))
print("conflicts:", sorted(bp_names("vendor/infinix/X670/Android.bp") & bp_names("hardware/lineage/compat/Android.bp")) or "none")
PY

echo "=== G4: SONAME mismatch ==="
python3 - <<PY
import os, glob, subprocess
bad=0
for f in sorted(glob.glob("vendor/infinix/X670/proprietary/vendor/**/*.so", recursive=True)):
    out = subprocess.run(["readelf", "-d", f], capture_output=True, text=True).stdout
    for l in out.splitlines():
        if "SONAME" in l:
            sn = l.split("[")[1].split("]")[0]
            if sn != os.path.basename(f):
                print(f"SONAME mismatch: {{os.path.basename(f)}} ({{sn}})")
                bad+=1
print(f"SONAME mismatches: {{bad}}")
PY

echo "=== G5: init + XML ==="
out/host/linux-x86/bin/host_init_verifier -p system/core/libcutils/include/private/android_filesystem_config.h device/infinix/X670/rootdir/etc/init/hw/init.mt6781.rc && echo "init.mt6781.rc: OK"
out/host/linux-x86/bin/xmllint --noout device/infinix/X670/configs/vintf/manifest.xml device/infinix/X670/configs/vintf/framework_compatibility_matrix.xml && echo "xmllint: OK"
'"""
    return ssh_run(script, check=False).returncode


def cmd_ninja(args: argparse.Namespace) -> int:
    targets = " ".join(args.targets)
    dry = "-n " if args.dry_run else ""
    script = f"cd {ROM_ROOT} && prebuilts/build-tools/linux-x86/bin/ninja -f out/combined-lineage_X670.ninja {dry}{targets}"
    return ssh_run(script, check=False).returncode


def cmd_link_check(args: argparse.Namespace) -> int:
    bins = " ".join(args.bins)
    cmd = f"""
for b in {bins}; do
  echo "--- $b ---"
  timeout 2 "$b" 2>&1 | head -n 5 || true
done
"""
    return subprocess.run([ADB, "shell", cmd], check=False).returncode


def cmd_probe(_: argparse.Namespace) -> int:
    cmd = """
echo "=== BASIC ==="
echo "boot_completed=$(getprop sys.boot_completed) enforce=$(getenforce) slot=$(getprop ro.boot.slot_suffix) batt=$(cat /sys/class/power_supply/battery/capacity) nvram=$(getprop vendor.service.nvram_init)"
echo "=== SERVICES ==="
for s in vendor.gnss-default mnld agpsd vendor.vibrator-mediatek android-hardware-media-c2-hal vendor.fps_hal ccci_mdinit vendor.ccci_rpcd vendor.ril-daemon; do
  printf "%-32s: %s\\n" "$s" "$(getprop init.svc.$s)"
done
echo "=== SERVICE CHECK ==="
for i in wifi phone fingerprint location media.camera bluetooth_manager android.hardware.gnss.IGnss/default android.hardware.vibrator.IVibrator/default android.hardware.bluetooth.audio.IBluetoothAudioProviderFactory/default; do
  service check "$i"
done
echo "=== CRASH BUFFER ==="
logcat -d -b crash | grep -E "Cmdline:|CANNOT LINK|Abort message:" | tail -n 10
echo "=== AVC SUMMARY ==="
logcat -d | grep "avc:  denied" | awk -F"tclass=" "{print \\$2}" | awk "{print \\$1}" | sort | uniq -c | sort -rn | head -n 8
"""
    return subprocess.run([ADB, "shell", cmd], check=False).returncode


def cmd_push_tar(args: argparse.Namespace) -> int:
    src = os.path.abspath(args.list_file)
    subprocess.run([ADB, "shell", "mount -o remount,rw /vendor"], check=True)
    p1 = subprocess.Popen(["tar", "-C", LOCAL_DUMP, "-cf", "-", "-T", src], stdout=subprocess.PIPE)
    p2 = subprocess.Popen([ADB, "shell", "tar -xf - -C /vendor"], stdin=p1.stdout)
    assert p1.stdout is not None
    p1.stdout.close()
    rc2 = p2.wait()
    rc1 = p1.wait()
    return rc1 or rc2


def main() -> int:
    parser = argparse.ArgumentParser(description="X670 fast workflow helper")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_elf = sub.add_parser("elf-audit", help="Recursive readelf closure on server stock dump")
    p_elf.add_argument("paths", nargs="+", help="Paths relative to vendor/ (e.g. bin/hw/camerahalserver)")
    p_elf.add_argument("--print-list", action="store_true", help="Print full list of stock libs to add")
    p_elf.set_defaults(func=cmd_elf_audit)

    p_g = sub.add_parser("g-checks", help="Run G1-G5 host-side checks on server without Soong")
    p_g.add_argument("--extract", action="store_true", help="Run extract-files.py before idempotency check")
    p_g.set_defaults(func=cmd_g_checks)

    p_n = sub.add_parser("ninja", help="Invoke ninja directly (skip soong_ui/ckati)")
    p_n.add_argument("-n", "--dry-run", action="store_true", help="Dry run")
    p_n.add_argument("targets", nargs="+", help="Ninja target paths")
    p_n.set_defaults(func=cmd_ninja)

    p_lc = sub.add_parser("link-check", help="Run timeout 2 link check on device binaries")
    p_lc.add_argument("bins", nargs="+", help="Full device paths (e.g. /vendor/bin/hw/camerahalserver)")
    p_lc.set_defaults(func=cmd_link_check)

    p_pr = sub.add_parser("probe", help="Run concise device Charter status probe")
    p_pr.set_defaults(func=cmd_probe)

    p_pt = sub.add_parser("push-tar", help="Tar-stream stock dump files listed in a file to /vendor")
    p_pt.add_argument("list_file", help="Text file of vendor-relative paths")
    p_pt.set_defaults(func=cmd_push_tar)

    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
