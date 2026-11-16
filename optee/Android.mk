#
# SPDX-FileCopyrightText: 2026 António Sarmento
# SPDX-License-Identifier: Apache-2.0
#

# The OP-TEE keymaster and gatekeeper services, the ROM tree's sources
# (device/gpd/xdplus/optee there), relinked into the recovery ramdisk.
# Recovery starts them from its own init script, not their vendor ones.
LOCAL_PATH := $(call my-dir)
include $(call all-makefiles-under,$(LOCAL_PATH))
