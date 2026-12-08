#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <glob.h>
#include <linux/input.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/inotify.h>
#include <sys/ioctl.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

#define MAX_KEYBOARDS 64
#define EVENT_PATH_SIZE 64

struct keyboard {
    char path[EVENT_PATH_SIZE];
    int fd;
};

static int has_bit(const unsigned long *bits, unsigned int bit) {
    const unsigned int bits_per_word = sizeof(*bits) * 8;
    return (bits[bit / bits_per_word] >> (bit % bits_per_word)) & 1UL;
}

static int is_escape_keyboard(int fd) {
    unsigned long event_bits[(EV_MAX + (sizeof(unsigned long) * 8)) /
                             (sizeof(unsigned long) * 8)] = {0};
    unsigned long key_bits[(KEY_MAX + (sizeof(unsigned long) * 8)) /
                           (sizeof(unsigned long) * 8)] = {0};

    if (ioctl(fd, EVIOCGBIT(0, sizeof(event_bits)), event_bits) < 0 ||
        !has_bit(event_bits, EV_KEY)) {
        return 0;
    }
    if (ioctl(fd, EVIOCGBIT(EV_KEY, sizeof(key_bits)), key_bits) < 0) {
        return 0;
    }
    return has_bit(key_bits, KEY_ESC);
}

static int already_open(const struct keyboard *keyboards, size_t count,
                        const char *path) {
    for (size_t i = 0; i < count; ++i) {
        if (strcmp(keyboards[i].path, path) == 0) {
            return 1;
        }
    }
    return 0;
}

static void remove_keyboard(struct keyboard *keyboards, size_t *count,
                            size_t index) {
    close(keyboards[index].fd);
    keyboards[index] = keyboards[--(*count)];
}

static void scan_keyboards(struct keyboard *keyboards, size_t *count) {
    glob_t paths = {0};
    if (glob("/dev/input/event*", GLOB_NOSORT, NULL, &paths) != 0) {
        globfree(&paths);
        return;
    }

    for (size_t i = 0; i < paths.gl_pathc && *count < MAX_KEYBOARDS; ++i) {
        const char *path = paths.gl_pathv[i];
        if (already_open(keyboards, *count, path)) {
            continue;
        }

        int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
        if (fd < 0) {
            continue;
        }
        if (!is_escape_keyboard(fd)) {
            close(fd);
            continue;
        }

        struct keyboard *keyboard = &keyboards[(*count)++];
        snprintf(keyboard->path, sizeof(keyboard->path), "%s", path);
        keyboard->fd = fd;
    }
    globfree(&paths);
}

static void request_mgba_quit(void) {
    pid_t child = fork();
    if (child == 0) {
        execl("/usr/bin/pkill", "pkill", "-TERM", "-x", "mgba", (char *)NULL);
        _exit(127);
    }
    if (child > 0) {
        while (waitpid(child, NULL, 0) < 0 && errno == EINTR) {
        }
    }
}

int main(void) {
    struct keyboard keyboards[MAX_KEYBOARDS] = {0};
    size_t keyboard_count = 0;
    int watcher = inotify_init1(IN_CLOEXEC | IN_NONBLOCK);
    if (watcher < 0 || inotify_add_watch(watcher, "/dev/input",
                                         IN_CREATE | IN_DELETE | IN_MOVED_TO |
                                             IN_MOVED_FROM) < 0) {
        perror("bootgbx-escape-listener: cannot watch /dev/input");
        if (watcher >= 0) {
            close(watcher);
        }
        return 1;
    }

    for (;;) {
        scan_keyboards(keyboards, &keyboard_count);

        struct pollfd fds[MAX_KEYBOARDS + 1];
        fds[0] = (struct pollfd){.fd = watcher, .events = POLLIN};
        for (size_t i = 0; i < keyboard_count; ++i) {
            fds[i + 1] = (struct pollfd){.fd = keyboards[i].fd,
                                         .events = POLLIN};
        }

        int ready = poll(fds, keyboard_count + 1, 2000);
        if (ready < 0) {
            if (errno == EINTR) {
                continue;
            }
            perror("bootgbx-escape-listener: poll");
            return 1;
        }
        if (fds[0].revents & POLLIN) {
            char events[4096];
            while (read(watcher, events, sizeof(events)) > 0) {
            }
        }

        for (size_t i = 0; i < keyboard_count;) {
            short revents = fds[i + 1].revents;
            if (revents & (POLLERR | POLLHUP | POLLNVAL)) {
                close(keyboards[i].fd);
                keyboards[i].fd = -1;
            } else if (revents & POLLIN) {
                struct input_event event;
                ssize_t size;
                while ((size = read(keyboards[i].fd, &event, sizeof(event))) ==
                       (ssize_t)sizeof(event)) {
                    if (event.type == EV_KEY && event.code == KEY_ESC &&
                        event.value == 1) {
                        request_mgba_quit();
                    }
                }
            }
            ++i;
        }
        for (size_t i = 0; i < keyboard_count;) {
            if (keyboards[i].fd < 0) {
                remove_keyboard(keyboards, &keyboard_count, i);
            } else {
                ++i;
            }
        }
    }
}
