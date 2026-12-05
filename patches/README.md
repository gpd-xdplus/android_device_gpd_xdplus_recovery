# Patches against trees outside this repo

These target the `twrp-14.1` base (branch `android-14`). A fresh checkout of the TWRP base gets none of these automatically. Apply them after `repo sync`, or the build fails.

Verify a patch is still applied with a reverse check rather than by reading the source:

```bash
git -C <target-repo> apply --check --reverse <patch>
```

| Patch | Target repo | Why |
|---|---|---|
| `0001-bootable_recovery-tolerate-a-LUN-path-without-a-conversion.patch` | `bootable/recovery` (TeamWin) | Build fix, needed by any device whose mass-storage LUN path contains no `%d`. |
| `0002-theme-drop-navbar-settings-and-twrp-app.patch` | `bootable/recovery` (TeamWin) | Drops dead UI from the shared theme pages: navbar settings, and the TWRP app installer. |
| `0003-bootable_recovery-report-ORS-wipe-and-format-failures.patch` | `bootable/recovery` (TeamWin) | A scripted `twrp wipe` / `twrp format` reported success unconditionally; the return value was discarded. |
| `0004-minuitwrp-drm-fall-back-to-a-blocking-modeset.patch` | `bootable/recovery` (TeamWin) | On the 6.12 kernel the first page flip is refused with EBUSY and minui crashed. |
| `0006-system_core-fs_mgr-map-logical-partitions-writable.patch` | `system/core` (AOSP) | Logical partitions are mapped read-write whatever their metadata attribute, so recovery can edit `system` and `vendor` in place. Same change as the ROM tree's `0062`. |
| `0007-system_core-ab-slot-from-misc-read-only.patch` | `system/core` (AOSP) | The ROM tree's `0064` (slot picked by first-stage init from `bootloader_control` in misc, exported as `ro.boot.slot_suffix`; unsuffixed super; the metadata's own `super` device skipped), made read-only so booting recovery never uses up a slot's tries. |
| `0008-optee_client-soong-build.patch` | `external/optee_client` (`3.20.0`) | `libteec` and `tee-supplicant` build with Soong. Same change as the ROM tree's `0083`. |
| `0009-bootable_recovery-openaes-isaac-with-prototypes.patch` | `bootable/recovery` (TeamWin) | The bundled ISAAC generator was K&R C, which the Android 14 clang refuses; encrypted backups need it. |
| `0010-bootable_recovery-libtar-fscrypt-policy-at-build-time.patch` | `bootable/recovery` (TeamWin) | Reverts `97b84991` and `f15d7384`: their counterparts (`libfscrypttwrp`, the policy helpers) never reached the android-14.1 vold or extras, so no crypto build compiled. The policy version is `TW_USE_FSCRYPT_POLICY` again. |
| `0011-bootable_recovery-crypto-against-the-android-14.1-vold.patch` | `bootable/recovery` (TeamWin) | That vold has no full-disk-encryption helpers left: FDE paths build only with `TW_INCLUDE_FDE`, the decrypted `userdata` device is removed through libdm, and the static vold's libraries are linked. |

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
| `0012-bootable_recovery-metadata-decrypt-zoned-device-argument.patch` | `bootable/recovery` (TeamWin) | The android-14.1 vold takes a zoned device before the fstab path; recovery passed its additional fstab as the zoned device, and metadata decryption crashed. |
| `0013-bootable_recovery-unmount-what-is-mounted-below.patch` | `bootable/recovery` (TeamWin) | Unmounting a partition first unmounts what is mounted below it: vold binds `/data/data` on `/data/user/0` when it unlocks user 0, which kept `/data` busy, so a factory reset or format of `/data` failed. |
| `0014-bootable_recovery-factory-reset-renews-the-metadata-key.patch` | `bootable/recovery` (TeamWin) | A factory reset of a metadata-encrypted `/data` drops the `userdata` mapping, clears the start of the raw partition and deletes only the metadata key directory, so Android formats it with a new key at the next boot (AOSP erases `/metadata`; here it also holds the OP-TEE store). |
| `0015-bootable_recovery-unlocked-fbe-data-stays-mounted.patch` | `bootable/recovery` (TeamWin) | `UnMount_Main_Partitions()` leaves an unlocked FBE `/data` mounted. fscrypt v2 keys belong to the mounted filesystem, so the unmount at the end of start-up, a backup or a restore locked the user's storage again while TWRP still reported it decrypted (since 0013 made that unmount succeed). |
