/*
 * SPDX-FileCopyrightText: 2021 The Android Open Source Project
 * SPDX-FileCopyrightText: 2026 The LineageOS Project
 * SPDX-License-Identifier: Apache-2.0
 */

#define LOG_TAG "android.hardware.usb-service.mediatek-legacy"

#include "Usb.h"

#include <android-base/properties.h>
#include <android-base/strings.h>
#include <cutils/uevent.h>
#include <sys/epoll.h>
#include <unistd.h>

#include <cstring>
#include <vector>

namespace aidl {
namespace android {
namespace hardware {
namespace usb {

namespace {
constexpr char kPortName[] = "port0";
constexpr char kExtconStatePath[] = "/sys/class/extcon/extcon0/state";
constexpr char kRoleSwitchPath[] =
        "/sys/devices/platform/mt_usb/usb_role/mt_usb-role-switch/role";
constexpr char kPullupPath[] = "/config/usb_gadget/g1/UDC";
constexpr char kUdcName[] = "musb-hdrc";
constexpr int kUeventMsgLen = 2048;

void* ueventWork(void* param) {
    Usb* usb = static_cast<Usb*>(param);
    int fd = uevent_open_socket(64 * 1024, true);
    if (fd < 0) {
        ALOGE("uevent_open_socket failed");
        return nullptr;
    }

    char msg[kUeventMsgLen + 2];
    while (true) {
        int n = uevent_kernel_multicast_recv(fd, msg, kUeventMsgLen);
        if (n <= 0) {
            continue;
        }
        msg[n] = '\0';
        msg[n + 1] = '\0';

        bool relevant = false;
        const char* cp = msg;
        while (*cp) {
            if (std::strstr(cp, "SUBSYSTEM=extcon") != nullptr ||
                std::strstr(cp, "extcon_usb") != nullptr ||
                std::strstr(cp, "mt_usb-role-switch") != nullptr) {
                relevant = true;
                break;
            }
            while (*cp++) {
            }
        }
        if (relevant) {
            ALOGI("extcon uevent received, updating port status");
            usb->notifyPortStatus();
        }
    }

    close(fd);
    return nullptr;
}
}  // namespace

Usb::Usb()
    : mLock(PTHREAD_MUTEX_INITIALIZER),
      mRoleSwitchLock(PTHREAD_MUTEX_INITIALIZER),
      mUsbDataEnabled(true),
      mPoll(0),
      mPollRunning(false) {}

bool Usb::readExtconState(PortStatus* status) {
    string state;
    bool usbDevice = false;
    bool usbHost = false;

    if (::android::base::ReadFileToString(kExtconStatePath, &state)) {
        for (const auto& line : ::android::base::Split(state, "\n")) {
            string trimmed = ::android::base::Trim(line);
            if (trimmed == "USB=1") {
                usbDevice = true;
            } else if (trimmed == "USB-HOST=1") {
                usbHost = true;
            }
        }
    } else {
        ALOGE("Failed to read %s, defaulting to DEVICE state", kExtconStatePath);
        usbDevice = true;
    }

    bool canSwitch = (access(kRoleSwitchPath, W_OK) == 0);

    status->portName = kPortName;
    if (usbHost) {
        status->currentDataRole = PortDataRole::HOST;
        status->currentPowerRole = PortPowerRole::SOURCE;
        status->currentMode = PortMode::DFP;
    } else if (usbDevice) {
        status->currentDataRole = PortDataRole::DEVICE;
        status->currentPowerRole = PortPowerRole::SINK;
        status->currentMode = PortMode::UFP;
    } else {
        status->currentDataRole = PortDataRole::NONE;
        status->currentPowerRole = PortPowerRole::NONE;
        status->currentMode = PortMode::NONE;
    }

    status->canChangeMode = canSwitch;
    status->canChangeDataRole = canSwitch;
    status->canChangePowerRole = false;
    status->supportedModes = {PortMode::UFP, PortMode::DFP};
    status->supportedContaminantProtectionModes = {ContaminantProtectionMode::NONE};
    status->supportsEnableContaminantPresenceProtection = false;
    status->contaminantProtectionStatus = ContaminantProtectionStatus::NONE;
    status->supportsEnableContaminantPresenceDetection = false;
    status->contaminantDetectionStatus = ContaminantDetectionStatus::NOT_SUPPORTED;
    status->usbDataStatus = {mUsbDataEnabled ? UsbDataStatus::ENABLED
                                             : UsbDataStatus::DISABLED_FORCE};
    status->powerTransferLimited = false;
    status->powerBrickStatus = PowerBrickStatus::UNKNOWN;
    status->supportsComplianceWarnings = false;
    status->complianceWarnings = {};
    status->plugOrientation = PlugOrientation::UNKNOWN;
    status->supportedAltModes = {};

    return true;
}

void Usb::notifyPortStatus() {
    std::vector<PortStatus> statuses(1);
    readExtconState(&statuses[0]);

    pthread_mutex_lock(&mLock);
    if (mCallback != nullptr) {
        ScopedAStatus ret = mCallback->notifyPortStatusChange(statuses, Status::SUCCESS);
        if (!ret.isOk()) {
            ALOGE("notifyPortStatusChange failed: %s", ret.getDescription().c_str());
        }
    }
    pthread_mutex_unlock(&mLock);
}

ScopedAStatus Usb::queryPortStatus(int64_t in_transactionId) {
    notifyPortStatus();

    pthread_mutex_lock(&mLock);
    if (mCallback != nullptr) {
        ScopedAStatus ret =
                mCallback->notifyQueryPortStatus("all", Status::SUCCESS, in_transactionId);
        if (!ret.isOk()) {
            ALOGE("notifyQueryPortStatus failed: %s", ret.getDescription().c_str());
        }
    }
    pthread_mutex_unlock(&mLock);
    return ScopedAStatus::ok();
}

ScopedAStatus Usb::setCallback(const shared_ptr<IUsbCallback>& in_callback) {
    pthread_mutex_lock(&mLock);
    mCallback = in_callback;
    if (mCallback != nullptr && !mPollRunning) {
        mPollRunning = (pthread_create(&mPoll, nullptr, ueventWork, this) == 0);
        if (!mPollRunning) {
            ALOGE("Failed to start extcon uevent thread");
        }
    }
    pthread_mutex_unlock(&mLock);

    if (in_callback != nullptr) {
        notifyPortStatus();
    }
    return ScopedAStatus::ok();
}

ScopedAStatus Usb::switchRole(const string& in_portName, const PortRole& in_role,
                              int64_t in_transactionId) {
    Status status = Status::NOT_SUPPORTED;
    pthread_mutex_lock(&mRoleSwitchLock);

    if (in_role.getTag() == PortRole::dataRole) {
        const auto dataRole = in_role.get<PortRole::dataRole>();
        string value;
        if (dataRole == PortDataRole::HOST) {
            value = "host";
        } else if (dataRole == PortDataRole::DEVICE) {
            value = "device";
        }
        if (!value.empty()) {
            if (::android::base::WriteStringToFile(value, kRoleSwitchPath)) {
                ALOGI("Switched %s data role to %s", in_portName.c_str(), value.c_str());
                status = Status::SUCCESS;
            } else {
                ALOGE("Failed to write %s to %s", value.c_str(), kRoleSwitchPath);
                status = Status::ERROR;
            }
        }
    } else if (in_role.getTag() == PortRole::mode) {
        const auto mode = in_role.get<PortRole::mode>();
        string value;
        if (mode == PortMode::DFP) {
            value = "host";
        } else if (mode == PortMode::UFP) {
            value = "device";
        }
        if (!value.empty()) {
            if (::android::base::WriteStringToFile(value, kRoleSwitchPath)) {
                ALOGI("Switched %s mode to %s", in_portName.c_str(), value.c_str());
                status = Status::SUCCESS;
            } else {
                ALOGE("Failed to write %s to %s", value.c_str(), kRoleSwitchPath);
                status = Status::ERROR;
            }
        }
    }

    pthread_mutex_unlock(&mRoleSwitchLock);

    pthread_mutex_lock(&mLock);
    if (mCallback != nullptr) {
        ScopedAStatus ret =
                mCallback->notifyRoleSwitchStatus(in_portName, in_role, status, in_transactionId);
        if (!ret.isOk()) {
            ALOGE("notifyRoleSwitchStatus failed: %s", ret.getDescription().c_str());
        }
    }
    pthread_mutex_unlock(&mLock);

    if (status == Status::SUCCESS) {
        notifyPortStatus();
    }
    return ScopedAStatus::ok();
}

ScopedAStatus Usb::enableUsbData(const string& in_portName, bool in_enable,
                                 int64_t in_transactionId) {
    string controller = ::android::base::GetProperty("vendor.usb.controller", kUdcName);
    bool ok = ::android::base::WriteStringToFile(in_enable ? controller : "none", kPullupPath);
    if (ok) {
        mUsbDataEnabled = in_enable;
    } else {
        ALOGE("Failed to write UDC pullup (%d) to %s", in_enable, kPullupPath);
    }

    pthread_mutex_lock(&mLock);
    if (mCallback != nullptr) {
        ScopedAStatus ret = mCallback->notifyEnableUsbDataStatus(
                in_portName, in_enable, ok ? Status::SUCCESS : Status::ERROR, in_transactionId);
        if (!ret.isOk()) {
            ALOGE("notifyEnableUsbDataStatus failed: %s", ret.getDescription().c_str());
        }
    }
    pthread_mutex_unlock(&mLock);

    notifyPortStatus();
    return ScopedAStatus::ok();
}

ScopedAStatus Usb::enableContaminantPresenceDetection(const string& in_portName, bool in_enable,
                                                      int64_t in_transactionId) {
    pthread_mutex_lock(&mLock);
    if (mCallback != nullptr) {
        mCallback->notifyContaminantEnabledStatus(in_portName, in_enable, Status::NOT_SUPPORTED,
                                                  in_transactionId);
    }
    pthread_mutex_unlock(&mLock);
    return ScopedAStatus::ok();
}

ScopedAStatus Usb::enableUsbDataWhileDocked(const string& in_portName, int64_t in_transactionId) {
    pthread_mutex_lock(&mLock);
    if (mCallback != nullptr) {
        mCallback->notifyEnableUsbDataWhileDockedStatus(in_portName, Status::NOT_SUPPORTED,
                                                        in_transactionId);
    }
    pthread_mutex_unlock(&mLock);
    return ScopedAStatus::ok();
}

ScopedAStatus Usb::limitPowerTransfer(const string& in_portName, bool in_limit,
                                      int64_t in_transactionId) {
    pthread_mutex_lock(&mLock);
    if (mCallback != nullptr) {
        mCallback->notifyLimitPowerTransferStatus(in_portName, in_limit, Status::NOT_SUPPORTED,
                                                  in_transactionId);
    }
    pthread_mutex_unlock(&mLock);
    return ScopedAStatus::ok();
}

ScopedAStatus Usb::resetUsbPort(const string& in_portName, int64_t in_transactionId) {
    pthread_mutex_lock(&mLock);
    if (mCallback != nullptr) {
        mCallback->notifyResetUsbPortStatus(in_portName, Status::NOT_SUPPORTED, in_transactionId);
    }
    pthread_mutex_unlock(&mLock);
    return ScopedAStatus::ok();
}

}  // namespace usb
}  // namespace hardware
}  // namespace android
}  // namespace aidl
