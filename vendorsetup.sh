#!/bin/bash
#
# Auto-apply out-of-tree patches for Infinix X670 (idempotent: skips if already applied).
# Sourced automatically by build/envsetup.sh.
#

_x670_apply_patches() {
    local rom_root="${ANDROID_BUILD_TOP:-$(pwd)}"
    local patches_dir="${rom_root}/device/infinix/X670/patches"

    [ -d "$patches_dir" ] || return 0

    local repo_dir repo_name target_repo patch patch_name
    for repo_dir in "$patches_dir"/*/; do
        [ -d "$repo_dir" ] || continue
        repo_name="$(basename "$repo_dir")"
        case "$repo_name" in
            axion_sdk) target_repo="${rom_root}/axion_sdk" ;;
            *) target_repo="${rom_root}/${repo_name//_//}" ;;
        esac

        if [ ! -d "$target_repo" ]; then
            echo "[X670] skip repo (not found): ${target_repo}"
            continue
        fi

        for patch in "$repo_dir"*.patch; do
            [ -f "$patch" ] || continue
            patch_name="${repo_name}/$(basename "$patch")"

            if git -C "$target_repo" apply --reverse --check "$patch" >/dev/null 2>&1; then
                echo "[X670] skip (already applied): ${patch_name}"
            elif git -C "$target_repo" apply --check "$patch" >/dev/null 2>&1; then
                if git -C "$target_repo" apply "$patch"; then
                    echo "[X670] applied: ${patch_name}"
                else
                    echo "[X670] WARN: failed to apply ${patch_name}"
                fi
            else
                echo "[X670] WARN: patch does not apply cleanly: ${patch_name}"
            fi
        done
    done
}

_x670_apply_patches
unset -f _x670_apply_patches
