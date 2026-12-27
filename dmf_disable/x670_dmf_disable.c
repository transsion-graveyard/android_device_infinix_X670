/*
 * Sends AT+EDMFAPP=21001,0,0 once at boot over /dev/socket/rild-atci
 * to disable Transsion custom DMF LTE RRC URC telemetry (+EDMFAPP: 21001,7,*),
 * which otherwise wakes the AP multiple times per second during screen-off idle.
 */

#define LOG_TAG "x670_dmf_disable"

#include <arpa/inet.h>
#include <errno.h>
#include <log/log.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <sys/un.h>
#include <unistd.h>

#define ATCI_SOCKET_PATH "/dev/socket/rild-atci"
#define AT_CMD "AT+EDMFAPP=21001,0,0"
#define MAX_RETRIES 15
#define RETRY_SLEEP_SEC 2

static int try_send_cmd(void) {
    int fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0) {
        ALOGW("socket() failed: %s", strerror(errno));
        return -1;
    }

    struct timeval tv = {.tv_sec = 5, .tv_usec = 0};
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));

    struct sockaddr_un addr;
    memset(&addr, 0, sizeof(addr));
    addr.sun_family = AF_UNIX;
    strncpy(addr.sun_path, ATCI_SOCKET_PATH, sizeof(addr.sun_path) - 1);

    if (connect(fd, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
        ALOGW("connect(%s) failed: %s", ATCI_SOCKET_PATH, strerror(errno));
        close(fd);
        return -1;
    }

    uint32_t len = (uint32_t)strlen(AT_CMD);
    uint32_t be_len = htonl(len);
    if (write(fd, &be_len, sizeof(be_len)) != sizeof(be_len) ||
        write(fd, AT_CMD, len) != (ssize_t)len) {
        ALOGW("write() failed: %s", strerror(errno));
        close(fd);
        return -1;
    }

    char buf[128];
    memset(buf, 0, sizeof(buf));
    ssize_t n = read(fd, buf, sizeof(buf) - 1);
    close(fd);

    if (n <= 0) {
        ALOGW("read() failed or empty: n=%zd errno=%s", n, strerror(errno));
        return -1;
    }

    if (strstr(buf, "OK") != NULL) {
        ALOGI("sent %s -> OK", AT_CMD);
        return 0;
    }

    ALOGW("sent %s -> unexpected response: %s", AT_CMD, buf);
    return -1;
}

int main(void) {
    for (int i = 0; i < MAX_RETRIES; i++) {
        if (try_send_cmd() == 0) {
            return 0;
        }
        sleep(RETRY_SLEEP_SEC);
    }

    ALOGW("gave up after %d attempts", MAX_RETRIES);
    return 0;
}
