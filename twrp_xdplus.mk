# TWRP product definition for the GPD XD+ (xdplus).
#
# Codename note: the OEM codename is "xds" and the 2018-era community trees used
# "gpd_en". The recovery that ships on this device reports ro.product.device and
# ro.omni.device as "xdplus", so that is what this tree uses.

PRODUCT_RELEASE_NAME := xdplus

# base.mk is the minimal product to inherit here.
$(call inherit-product, $(SRC_TARGET_DIR)/product/base.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/languages_full.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)

# TWRP itself
$(call inherit-product, vendor/twrp/config/common.mk)

# Retrofit super on the system partition, named by the DTB.
PRODUCT_USE_DYNAMIC_PARTITIONS := true
# Slot switching from the reboot menu; reads and writes bootloader_control in misc.
PRODUCT_PACKAGES += \
    android.hardware.boot@1.1-impl.recovery

PRODUCT_DEVICE := xdplus
PRODUCT_NAME := twrp_xdplus
PRODUCT_BRAND := GPD
PRODUCT_MODEL := XD Plus
PRODUCT_MANUFACTURER := GPD

# The 6.12 touch driver is a module; init.recovery.mt8173.rc loads it.
PRODUCT_COPY_FILES += \
    device/gpd/xdplus/prebuilt/612/edt-ft5x06.ko:$(TARGET_COPY_OUT_RECOVERY)/root/xd612/edt-ft5x06.ko

# The GPU firmware the built-in powervr driver loads at probe, from the ROM's
# vendor tree (copied in like the kernel).
PRODUCT_COPY_FILES += \
    device/gpd/xdplus/prebuilt/612/rogue_4.40.2.51_v1.fw:$(TARGET_COPY_OUT_RECOVERY)/root/lib/firmware/powervr/rogue_4.40.2.51_v1.fw

# The OP-TEE TAs, where tee-supplicant looks for them; the HALs are relinked
# into /system (BoardConfig.mk).
PRODUCT_COPY_FILES += \
    device/gpd/xdplus/optee/ta/015b5768-b9dd-4266-a144-b5cefce30450.ta:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/optee_armtz/015b5768-b9dd-4266-a144-b5cefce30450.ta \
    device/gpd/xdplus/optee/ta/4d573443-6a56-4272-ac6f-2425af9ef9bb.ta:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/optee_armtz/4d573443-6a56-4272-ac6f-2425af9ef9bb.ta
