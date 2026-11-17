# BoardConfig for the GPD XD+ (xdplus) TWRP recovery.
#
# Values marked "verified" were read out of the recovery image that ships on the
# device (TWRP 3.4.0-0, md5 7d116c05b17714fefbcb746eab525dbe), not copied from
# an older tree on faith.

DEVICE_PATH := device/gpd/xdplus

# Bootloader — not built or flashed from this tree; images are written with dd.
TARGET_NO_BOOTLOADER := true
TARGET_BOOTLOADER_BOARD_NAME :=

# Platform
TARGET_BOARD_PLATFORM := mt8173

# Architecture
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-a
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_ABI2 :=
TARGET_CPU_VARIANT := generic

TARGET_2ND_ARCH := arm
TARGET_2ND_ARCH_VARIANT := armv7-a-neon
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 := armeabi
TARGET_2ND_CPU_VARIANT := cortex-a15

TARGET_USES_64_BIT_BINDER := true

# Kernel
# Mainline 6.12 (src/kernel_mainline), copied in with its touch module; this
# tree does not build the kernel itself. See README.md.
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/612/Image.gz-dtb
BOARD_KERNEL_IMAGE_NAME := Image.gz-dtb

# The 6.12 boot image's layout: kernel at 0x48000000 (clear of LK at 0x41e00000),
# ramdisk at 0x55000000, tags at 0x54000000. The build appends buildvariant=
# itself; keep this short, the bootloader truncates the command line it passes on.
BOARD_KERNEL_CMDLINE := mtk_wdt_early=15 printk.devkmsg=on panic=5 androidboot.selinux=permissive
BOARD_KERNEL_BASE := 0x40078000
BOARD_KERNEL_PAGESIZE := 2048
BOARD_MKBOOTIMG_ARGS := --kernel_offset 0x07f88000 --ramdisk_offset 0x14f88000 \
    --second_offset 0x00e88000 --tags_offset 0x13f88000 --header_version 0

# Partitions
# The stock scatter declares boot and recovery as 0x4000000 each, but the live
# mmcblk0p8 measures 96 MB; the shipped 16 MB recovery.img is simply padded with
# zeroes out to the partition size. 0x6000000 is the observed truth.
BOARD_BOOTIMAGE_PARTITION_SIZE := 0x4000000
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 0x6000000
BOARD_FLASH_BLOCK_SIZE := 131072
BOARD_HAS_LARGE_FILESYSTEM := true
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USES_MKE2FS := true

# Virtual A/B on the ROM: every logical partition slotted in a launch-style
# super, slot read from misc (patch 0007). Boot is single.
AB_OTA_UPDATER := true
AB_OTA_PARTITIONS := system system_ext product vendor
BOARD_USES_RECOVERY_AS_BOOT := false

# Recovery
# mediatek-drm scans out XBGR8888 but not the RGBA8888 that ABGR_8888 requests.
TARGET_RECOVERY_PIXEL_FORMAT := RGBX_8888
# Vendor is its own partition; otherwise the root skeleton gets a vendor
# symlink that collides with recovery's vendor files. Recovery only.
TARGET_COPY_OUT_VENDOR := vendor

TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery/root/fstab.mt8173
BOARD_SUPPRESS_SECURE_ERASE := true
TARGET_INCREASES_COLDBOOT_TIMEOUT := true

# Display — 720x1280 portrait-native panel on a device held in landscape.
# The panel scans portrait and is mounted upside-down (the ROM compensates with
# ro.sf.hwrotation=180). 180 of rotation undoes the mount, plus 90 to reach the
# landscape orientation the device is actually held in.
TW_THEME := landscape_hdpi
TW_ROTATION := 270

# Custom ui.xml derived from landscape_hdpi: the on-screen navigation bar is
# redundant on a device with physical buttons, so it is removed and the theme's
# coordinate space shrinks from 1200 to 1104 (where the navbar began). That also
# scales the UI up — 720/1104 = 0.652 against the old 720/1200 = 0.600 — and
# brings the vertical scale closer to the horizontal 1280/1920 = 0.667, so the
# layout is less distorted than before. Lowest row the theme actually uses is
# row18_y = 1008, so nothing is clipped.
#
# ⚠️ Only ui.xml is replaced; images, fonts, languages and common/landscape.xml
# still come from TW_THEME above, so both must stay set.
# ⚠️ The custom-theme path is a plain file copy with no {themeversion}
# substitution, so the literal version is baked into the file. If it ever
# mismatches variables.h's TW_THEME_VERSION, TWRP silently falls back to the
# stock theme with "theme version from xml: 0, expected N" in the log.
TW_CUSTOM_THEME := device/gpd/xdplus/theme/ui.xml
DEVICE_RESOLUTION := 720x1280
DEVICE_SCREEN_WIDTH := 720
DEVICE_SCREEN_HEIGHT := 1280
BOARD_USE_FRAMEBUFFER_ALPHA_CHANNEL := true
TARGET_DISABLE_TRIPLE_BUFFERING := false

# ⚠️ TW_ROTATION rotates GRAPHICS ONLY — minuitwrp's touch path (events.cpp)
# knows nothing about it and supports just SWAP_XY / FLIP_X / FLIP_Y.
# The 6.12 edt-ft5x06 driver already reports landscape screen coordinates
# (x 0-1279 left to right, y 0-719 top to bottom, checked by corner taps), which
# is the 1280x720 space gr_fb_width/height give at rotation 270: no transform.
# (3.18's mtk-tpd reported panel-native portrait and needed SWAP_XY + FLIP_Y.)

# Storage
TW_INTERNAL_STORAGE_PATH := "/data/media"
TW_INTERNAL_STORAGE_MOUNT_POINT := "data"
TW_EXTERNAL_STORAGE_PATH := "/external_sd"
TW_EXTERNAL_STORAGE_MOUNT_POINT := "external_sd"
# Storage must NOT live on /data. This recovery cannot decrypt, so with
# RECOVERY_SDCARD_ON_DATA defined it stored its settings and logs in
# /data/media/0/TWRP -- writing PLAINTEXT names into an ext4 directory that
# carries an fscrypt policy. That produces malformed encrypted dirents, proved
# on hardware by e2fsck: "Encrypted entry 'TWRP' in /media/0 is too short",
# leaving the filesystem with errors. The same corruption shape is what makes
# /data/misc/vold a dirent whose stat() fails, which kills vold's
# fscrypt_init_user0 and reboots the device into recovery on boot.
# The microSD is the storage instead; zips go to /external_sd or /tmp, which is
# what the flashing workflow already does.
#
# RECOVERY_SDCARD_ON_DATA is deliberately LEFT UNSET, never set to false:
# bootable/recovery/Android.mk gates it with ifneq ($(...),), so ANY non-empty
# value -- including "false" -- adds -DRECOVERY_SDCARD_ON_DATA and turns the
# behaviour back on. Verify with:
#   grep -o DRECOVERY_SDCARD_ON_DATA out/build-twrp_xdplus.ninja
# which must print nothing.
#
# Unsetting it is necessary but NOT sufficient: partitionmanager.cpp turns
# datamedia back on by itself when no settings storage is present and there is
# a /data partition. The microSD carries the "settingsstorage" flag in
# twrp.fstab to claim that role before that fallback runs.
# RECOVERY_SDCARD_ON_DATA is intentionally not defined here.
TW_DEFAULT_EXTERNAL_STORAGE := true

# Mainline has no Android f_mtp, and TWRP's functionfs MTP never binds here:
# it starts in mtp,adb and the gadget stays down. adb only.
TW_EXCLUDE_MTP := true

# Crypto: FBE, with metadata encryption when the vendor fstab asks for it (TWRP
# takes /data's options from the device's own vendor fstab). Keys come from the
# OP-TEE keymaster and gatekeeper, built here from the ROM's sources (optee/)
# and started by xd612/tee.sh once their TA store is reachable.
TW_INCLUDE_CRYPTO := true
# TWRP's crypto still links the keystore2 AIDL libraries' ndk_platform variants.
NEED_AIDL_NDK_PLATFORM_BACKEND := true
# Backups record fscrypt policies of one version: 1 for the main line's FBE v1,
# 2 for a metadata-encryption build (which also needs a kernel with dm-default-key).
TW_USE_FSCRYPT_POLICY ?= 1
TW_INCLUDE_FBE_METADATA_DECRYPT := true
TARGET_RECOVERY_DEVICE_MODULES += \
    android.hardware.keymaster@3.0-service.optee \
    android.hardware.gatekeeper@1.0-service.optee \
    tee-supplicant \
    libteec
TW_RECOVERY_ADDITIONAL_RELINK_BINARY_FILES += \
    $(TARGET_OUT_VENDOR_EXECUTABLES)/hw/android.hardware.keymaster@3.0-service.optee \
    $(TARGET_OUT_VENDOR_EXECUTABLES)/hw/android.hardware.gatekeeper@1.0-service.optee \
    $(TARGET_OUT_VENDOR_EXECUTABLES)/tee-supplicant \
    $(TARGET_OUT_SYSTEM_EXT_EXECUTABLES)/hwservicemanager
TW_RECOVERY_ADDITIONAL_RELINK_LIBRARY_FILES += \
    $(TARGET_OUT_VENDOR_SHARED_LIBRARIES)/libteec.so \
    $(TARGET_OUT_VENDOR_SHARED_LIBRARIES)/libkeymaster3device.so \
    $(TARGET_OUT_VENDOR_SHARED_LIBRARIES)/libkeymaster_messages.so \
    $(TARGET_OUT_VENDOR_SHARED_LIBRARIES)/libkeymaster_portable.so \
    $(TARGET_OUT_VENDOR_SHARED_LIBRARIES)/libpuresoftkeymasterdevice.so \
    $(TARGET_OUT_VENDOR_SHARED_LIBRARIES)/libsoft_attestation_cert.so
# recovery and libtar link these, but the base's copy list misses them.
TW_RECOVERY_ADDITIONAL_RELINK_LIBRARY_FILES += \
    $(TARGET_OUT_SHARED_LIBRARIES)/libsysutils.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/libresetprop.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.security.apc-ndk_platform.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.security.authorization-ndk_platform.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.security.maintenance-ndk_platform.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.system.keystore2-V1-ndk_platform.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.system.keystore2-V4-ndk.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.security.keymint-V3-ndk.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.security.rkp-V3-ndk.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.confirmationui-V1-ndk.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.security.aaid_aidl-cpp.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.system.suspend-V1-ndk.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.security.keymint-V1-ndk_platform.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.security.keymint-V3-ndk_platform.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.hardware.security.secureclock-V1-ndk_platform.so \
    $(TARGET_OUT_SHARED_LIBRARIES)/android.system.keystore2-V4-ndk_platform.so
# TW_EXCLUDE_ENCRYPTED_BACKUPS is gated the other way round; keep it set.
TW_EXCLUDE_ENCRYPTED_BACKUPS := false

# Filesystems: the kernel has CONFIG_EXFAT_FS=y, but keep the userspace tools so
# a card formatted by anything else still mounts.
TW_NO_EXFAT := false
TW_NO_EXFAT_FUSE := false

# Misc
# logd + logcat in recovery: the crypto services log only there.
TWRP_INCLUDE_LOGCAT := true
TARGET_USES_LOGD := true
TW_BRIGHTNESS_PATH := /sys/class/leds/lcd-backlight/brightness
TW_DEFAULT_BRIGHTNESS := 128
TW_CUSTOM_CPU_TEMP_PATH := /sys/devices/virtual/thermal/thermal_zone1/temp
TW_IGNORE_MISC_WIPE_DATA := true
TW_EXCLUDE_SUPERSU := true
TW_INCLUDE_FB2PNG := true
TW_EXTRA_LANGUAGES := true
TW_USE_TOOLBOX := true

# TODO: this device has an analog stick and gamepad buttons on its own input
# devices; if TWRP misreads them as touch, blacklist them here by input device
# name (see /proc/bus/input/devices on the running system).
# TW_INPUT_BLACKLIST := "adc_js"

# Recovery needs none of the system APEX images, and their loop mounts fail here.
TW_EXCLUDE_APEX := true
