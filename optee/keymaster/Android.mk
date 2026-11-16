#
# SPDX-FileCopyrightText: 2018-2024 Linaro Limited
# SPDX-FileCopyrightText: 2026 António Sarmento
# SPDX-License-Identifier: Apache-2.0
# Derived from linaro-swg/kmgk 09c9e40 (+ 93493be): ASN.1 parser PTA gone, HAL still on
# Android 11 keymaster messages; matches the TA it talks to.
# Make, not Soong: libteec comes from optee_client's Android.mk.
#

LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)
LOCAL_MODULE := android.hardware.keymaster@3.0-service.optee
LOCAL_MODULE_RELATIVE_PATH := hw
LOCAL_VENDOR_MODULE := true
LOCAL_CFLAGS := -DANDROID_BUILD -Wall -Wextra
LOCAL_C_INCLUDES := $(LOCAL_PATH)/include
LOCAL_SRC_FILES := \
	3.0/service.cpp \
	3.0/optee_keymaster3_device.cpp \
	ipc/optee_keymaster_ipc.cpp \
	optee_keymaster.cpp
LOCAL_SHARED_LIBRARIES := \
	android.hardware.keymaster@3.0 \
	libbase \
	libcutils \
	libdl \
	libhardware \
	libhidlbase \
	libkeymaster3device \
	libkeymaster_messages \
	liblog \
	libteec \
	libutils
include $(BUILD_EXECUTABLE)
