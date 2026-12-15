#include <errno.h>
#include <stdio.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/ioctl.h>
#include "cmds.h"

static int find_max(int fd, unsigned int cmd)
{
    __u64 lo = 0;
    __u64 hi = 1;

    while (ioctl(fd, cmd, &hi) == 0) {
        lo = hi;
        hi <<= 1;
    }

    if (errno != ENOMEM) {
        perror("ioctl");
        return 1;
    }

    printf("largest successful request: %llu bytes (%llu MiB)\n", lo, lo >> 20);

    return 0;
}

int main(void)
{
    int fd = open("/dev/allocator", O_RDWR);
    if (fd < 0) {
        perror("open");
        return 1;
    }

    printf("kmalloc test\n");
    int k = find_max(fd, ALLOC_KMALLOC);

    printf("\nvmalloc test\n");
    int v = find_max(fd, ALLOC_VMALLOC);

    close(fd);
    return k || v;
}
