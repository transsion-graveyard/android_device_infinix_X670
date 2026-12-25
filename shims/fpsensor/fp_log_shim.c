#include <android/log.h>
#include <stdarg.h>
#include <string.h>

/*
 * Stock fpsensor_fingerprint.default.so logs "fpCoreHal [INFO]" messages with
 * ANDROID_LOG_ERROR (6) across 79 call sites. Android persist.log.tag.* cannot
 * match tags containing spaces/brackets, so downgrade those INFO messages to
 * ANDROID_LOG_INFO here without binary-patching the vendor HAL.
 */
int __android_log_print(int prio, const char *tag, const char *fmt, ...) {
    if (prio == ANDROID_LOG_ERROR && tag != NULL &&
        strcmp(tag, "fpCoreHal [INFO]") == 0) {
        prio = ANDROID_LOG_INFO;
    }

    va_list ap;
    va_start(ap, fmt);
    int ret = __android_log_vprint(prio, tag, fmt, ap);
    va_end(ap);
    return ret;
}
