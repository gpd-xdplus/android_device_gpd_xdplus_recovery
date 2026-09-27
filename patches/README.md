# Patches against trees outside this repo

A fresh checkout of the TWRP base gets none of these automatically. Apply them after `repo sync`, or the build fails.

Verify a patch is still applied with a reverse check rather than by reading the source:

```bash
git -C <target-repo> apply --check --reverse <patch>
```

| Patch | Target repo | Why |
|---|---|---|
| `0001-bootable_recovery-tolerate-a-LUN-path-without-a-conversion.patch` | `bootable/recovery` (TeamWin, `android-11`) | Build fix, needed by any device whose mass-storage LUN path contains no `%d`. |
| `0002-theme-drop-navbar-settings-and-twrp-app.patch` | `bootable/recovery` (TeamWin, `android-11`) | Drops dead UI from the shared theme pages: navbar settings, and the TWRP app installer. |
| `0003-bootable_recovery-report-ORS-wipe-and-format-failures.patch` | `bootable/recovery` (TeamWin, `android-11`) | A scripted `twrp wipe` / `twrp format` reported success unconditionally; the return value was discarded. |
| `0004-minuitwrp-drm-fall-back-to-a-blocking-modeset.patch` | `bootable/recovery` (TeamWin, `android-11`) | Branch `android-11-612` only: on the 6.12 kernel the first page flip is refused with EBUSY and minui crashed. |
| `0005-system_core-fs_mgr-super-partition-from-device-tree.patch` | `system/core` (AOSP, `android-11`) | Branch `android-11-612` only: `fs_mgr_get_super_partition_name()` read `super_partition` from the command line only; the retrofit `super` on `system` is named in the DTB's `/firmware/android` because LK has no room on the command line. Same change as the ROM tree's `0060`. |
| `0006-system_core-fs_mgr-map-logical-partitions-writable.patch` | `system/core` (AOSP, `android-11`) | Branch `android-11-612` only: logical partitions are mapped read-write whatever their metadata attribute, so recovery can edit the retrofit `system` in place as before. Same change as the ROM tree's `0062`. |
| `0007-system_core-ab-slot-from-misc-read-only.patch` | `system/core` (AOSP, `android-11`) | Branch `android-11-612` only: the ROM tree's `0064` (slot picked by first-stage init from `bootloader_control` in misc, exported as `ro.boot.slot_suffix`; unsuffixed super; the metadata's own `super` device skipped), made read-only so booting recovery never uses up a slot's tries. |

## 0001 — LUN path without a conversion

TWRP calls `sprintf(lun_file, CUSTOM_LUN_FILE, 0)` in six places, guarded at *runtime* by a check for `%` in the path. On this device the path is `/sys/class/android_usb/android0/f_mass_storage/lun/file` — verified against the live device, which exposes a single `lun` directory and no `lun0`/`lun1` — so the format string has no conversion, the compiler sees an unused argument, and `-Wformat-extra-args` under `-Werror` fails the build.

The path is correct and the runtime guard already handles it; only the compile-time check needed satisfying. The patch routes `CUSTOM_LUN_FILE` through a function returning `const char*`, so the format string is no longer a literal the checker can fold. Behaviour is unchanged on devices whose path does contain `%d`.

⚠️ A `static const char* const` initialised from the macro is **not** enough — clang folds through it and the warning fires anyway. The indirection has to be opaque.

## 0002 — dead UI in the shared theme pages

Two removals from `gui/theme/common/landscape.xml`, which `TW_CUSTOM_THEME` cannot reach because it only replaces `ui.xml`:

- **Navbar settings** — the "Reversed navbar layout" checkbox and six navbar-alignment radio buttons. This device has physical buttons, so the on-screen navbar is removed by our theme and these settings control nothing.
- **"Install TWRP App"** — the Advanced menu entry that offers to install the official TWRP app. The theme is the only entry point (nothing in the C++ navigates to that page), so removing the entry removes the feature. The now-unreachable `installapp` page is deliberately left in place to keep the patch small.

## 0003 — a scripted wipe could not fail

`openrecoveryscript.cpp` called `Format_Data()`, `Factory_Reset()`, `Wipe_By_Path()` and `Wipe_Dalvik_Cache()` and dropped the result on the floor, so `twrp format data` printed "Done processing script file" and exited 0 no matter what happened underneath. The GUI path is unaffected — `GUIAction::wipe` passes the same call's `ret_val` to `operation_end()`, so the button does surface a failure.

⚠️ **This is the reporting half only.** On this device the format itself works: `twrp format data` on TWRP 3.7.0_11-0 ran `mke2fs -t ext4 -b 4096 /dev/block/mmcblk0p25 6670331` with RC=0 followed by `e2fsdroid` RC=0, and left `/data` genuinely empty. `Wipe_EXTFS()` unmounts before calling `mke2fs`, so the missing `-F` never bites here.

## 0004 — a refused page flip crashed the GUI (6.12 kernel)

mediatek-drm on mainline is an atomic driver. The legacy `drmModePageFlip` minui issues straight after its initial `drmModeSetCrtc` is refused with `-EBUSY` while that commit is still in flight, and `drm_flip()` returned `NULL`, which its caller dereferenced: recovery segfaulted and init restarted it every 5 s. The patch shows the buffer with a blocking `drmModeSetCrtc` instead and keeps the draw surface if even that fails. Harmless on the 3.18 kernel, which uses fbdev.
