//
// Copyright (C) 2026 The LineageOS Project
//
// SPDX-License-Identifier: Apache-2.0
//

#define LOG_TAG "fingerprint.fpsensor"

#include <dlfcn.h>
#include <errno.h>
#include <hardware/fingerprint.h>
#include <hardware/hardware.h>
#include <log/log.h>
#include <pthread.h>
#include <stddef.h>

#define REAL_FINGERPRINT_HAL "/vendor/lib64/hw/fpsensor_fingerprint.default.so"

static pthread_mutex_t g_lock = PTHREAD_MUTEX_INITIALIZER;
static void* g_real_handle = NULL;
static const struct hw_module_t* g_real_module = NULL;

static int load_real_module_locked(void) {
    if (g_real_module != NULL) {
        return 0;
    }

    void* handle = dlopen(REAL_FINGERPRINT_HAL, RTLD_NOW);
    if (handle == NULL) {
        ALOGE("dlopen(%s) failed: %s", REAL_FINGERPRINT_HAL, dlerror());
        return -ENODEV;
    }

    const struct hw_module_t* module =
            (const struct hw_module_t*)dlsym(handle, HAL_MODULE_INFO_SYM_AS_STR);
    if (module == NULL || module->methods == NULL || module->methods->open == NULL) {
        ALOGE("dlsym(%s) invalid in %s", HAL_MODULE_INFO_SYM_AS_STR, REAL_FINGERPRINT_HAL);
        dlclose(handle);
        return -EINVAL;
    }

    g_real_handle = handle;
    g_real_module = module;
    return 0;
}

static int fingerprint_wrapper_open(const struct hw_module_t* module, const char* id,
                                    struct hw_device_t** device) {
    (void)module;

    pthread_mutex_lock(&g_lock);
    int ret = load_real_module_locked();
    const struct hw_module_t* real_module = g_real_module;
    pthread_mutex_unlock(&g_lock);

    if (ret != 0) {
        return ret;
    }

    return real_module->methods->open(real_module, id, device);
}

static struct hw_module_methods_t fingerprint_wrapper_methods = {
    .open = fingerprint_wrapper_open,
};

fingerprint_module_t HAL_MODULE_INFO_SYM = {
    .common = {
        .tag = HARDWARE_MODULE_TAG,
        .module_api_version = FINGERPRINT_MODULE_API_VERSION_2_0,
        .hal_api_version = HARDWARE_HAL_API_VERSION,
        .id = FINGERPRINT_HARDWARE_MODULE_ID,
        .name = "Infinix X670 Fingerprint HAL Wrapper",
        .author = "LineageOS",
        .methods = &fingerprint_wrapper_methods,
    },
};
