#define LOG_TAG "tinyalsa_mtk_shim"

#include <dlfcn.h>
#include <errno.h>
#include <string.h>
#include <sys/ioctl.h>

#include <log/log.h>
#include <sound/asound.h>
#include <tinyalsa/asoundlib.h>

typedef struct pcm *(*pcm_open_fn)(unsigned int, unsigned int,
                                   unsigned int, struct pcm_config *);
typedef int (*pcm_set_config_fn)(struct pcm *, struct pcm_config *);

/*
 * audio.primary.mt6781.so sets config.stop_threshold = ~0U (0xffffffff).
 * On 64-bit kernels runtime->boundary is 64-bit (~0x4000000000000000),
 * so Hostless_Speech (pcm22p) hits -EPIPE unless stop_threshold is ~0UL.
 */
static void fix_stop_threshold_64(struct pcm *pcm, unsigned int flags,
                                  const struct pcm_config *config) {
    if (!pcm || !config || config->stop_threshold != ~0U || !pcm_is_ready(pcm)) {
        return;
    }

    int fd = pcm_get_poll_fd(pcm);
    if (fd < 0) {
        return;
    }

    struct pcm_config resolved = *config;
    (void)pcm_get_config(pcm, &resolved);

    struct snd_pcm_sw_params sparams;
    memset(&sparams, 0, sizeof(sparams));
    sparams.tstamp_mode = SNDRV_PCM_TSTAMP_ENABLE;
    sparams.period_step = 1;

    if (!resolved.start_threshold) {
        sparams.start_threshold = (flags & PCM_IN)
            ? 1U
            : (resolved.period_count * resolved.period_size / 2U);
    } else {
        sparams.start_threshold = resolved.start_threshold;
    }

    sparams.stop_threshold = ~0UL;

    if (!resolved.avail_min) {
        sparams.avail_min = (flags & PCM_MMAP) ? resolved.period_size : 1U;
    } else {
        sparams.avail_min = resolved.avail_min;
    }

    sparams.xfer_align = resolved.period_size / 2U;
    sparams.silence_threshold = resolved.silence_threshold;
    sparams.silence_size = resolved.silence_size;

    if (ioctl(fd, SNDRV_PCM_IOCTL_SW_PARAMS, &sparams) < 0) {
        ALOGW("SNDRV_PCM_IOCTL_SW_PARAMS (~0UL) failed: %d", errno);
    }
}

struct pcm *pcm_open(unsigned int card, unsigned int device,
                     unsigned int flags, struct pcm_config *config) {
    static pcm_open_fn real_pcm_open = NULL;
    if (!real_pcm_open) {
        real_pcm_open = (pcm_open_fn)dlsym(RTLD_NEXT, "pcm_open");
    }
    if (!real_pcm_open) {
        return NULL;
    }

    struct pcm *pcm = real_pcm_open(card, device, flags, config);
    fix_stop_threshold_64(pcm, flags, config);
    return pcm;
}

int pcm_set_config(struct pcm *pcm, struct pcm_config *config) {
    static pcm_set_config_fn real_pcm_set_config = NULL;
    if (!real_pcm_set_config) {
        real_pcm_set_config = (pcm_set_config_fn)dlsym(RTLD_NEXT, "pcm_set_config");
    }
    if (!real_pcm_set_config) {
        return -ENOSYS;
    }

    int ret = real_pcm_set_config(pcm, config);
    if (ret == 0) {
        fix_stop_threshold_64(pcm, 0, config);
    }
    return ret;
}
