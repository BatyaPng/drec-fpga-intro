#ifndef ALLOC_CMDS_H
#define ALLOC_CMDS_H

#include <linux/ioctl.h>
#include <linux/types.h>

#define ALLOC_KMALLOC _IOW('k', 0x40, __u64)
#define ALLOC_VMALLOC _IOW('k', 0x41, __u64)

#endif
