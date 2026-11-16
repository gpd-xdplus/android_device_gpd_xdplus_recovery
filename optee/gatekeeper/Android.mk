# OP-TEE gatekeeper HAL — copied from linaro-swg/kmgk (Apache-2.0, Copyright (C)
# 2017 GlobalLogic) at its initial HIDL-era commit (same commit as the
# keymaster HAL and the TAs: kmgk later changed the HAL<->TA IPC, so the eras
# must not be mixed). Deviations from kmgk: the TA source build include is
# dropped, the init script runs in the HAL's own domain, the vendor manifest
# declares the instance, and a failed TA connect is retried on use.

LOCAL_PATH:= $(call my-dir)

include $(CLEAR_VARS)

LOCAL_MODULE := android.hardware.gatekeeper@1.0-service.optee
LOCAL_MODULE_RELATIVE_PATH := hw
LOCAL_MODULE_TAGS := optional
LOCAL_VENDOR_MODULE := true

LOCAL_CFLAGS = -Wall -Werror
LOCAL_CFLAGS += -DANDROID_BUILD

LOCAL_SRC_FILES := \
	service.cpp \
	optee_gatekeeper_device.cpp \
	optee_ipc.cpp

LOCAL_C_INCLUDES := \
	$(LOCAL_PATH)/include

LOCAL_SHARED_LIBRARIES := \
	liblog \
	libcutils \
	libteec \
	libhardware \
	libhidlbase \
	libutils \
	android.hardware.gatekeeper@1.0

include $(BUILD_EXECUTABLE)