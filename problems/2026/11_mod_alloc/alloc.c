#include <linux/module.h>
#include <linux/miscdevice.h>
#include <linux/fs.h>
#include <linux/uaccess.h>
#include <linux/slab.h>
#include <linux/vmalloc.h>
#include "cmds.h"

static int test_alloc(__u64 __user *sizep, bool use_kmalloc)
{
    __u64 size;
    void *ptr;

    if (get_user(size, sizep))
        return -EFAULT;
    if (!size)
        return -EINVAL;

    if (use_kmalloc)
        ptr = kmalloc(size, GFP_KERNEL);
    else
        ptr = vmalloc(size);

    if (!ptr)
        return -ENOMEM;

    kvfree(ptr);
    return 0;
}

static long alloc_ioctl(struct file *filp,
        unsigned int cmd, unsigned long arg)
{
    __u64 __user *sizep = (__u64 __user *)arg;

    switch (cmd) {
    case ALLOC_KMALLOC:
        return test_alloc(sizep, true);
    case ALLOC_VMALLOC:
        return test_alloc(sizep, false);
    default:
        return -ENOTTY;
    }
}

static const struct file_operations alloc_fops = {
    .owner = THIS_MODULE,
    .unlocked_ioctl = alloc_ioctl,
};

static struct miscdevice alloc_miscdev = {
    .minor = MISC_DYNAMIC_MINOR,  // Use free number
    .name = "allocator",          // Device name
    .fops = &alloc_fops,          // File operations
    .mode = 0600,                 // Owner read/write
};

static int __init alloc_init(void)
{
    return misc_register(&alloc_miscdev);
}

static void __exit alloc_exit(void)
{
    misc_deregister(&alloc_miscdev);
}

module_init(alloc_init);
module_exit(alloc_exit);

MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Compare single kmalloc and vmalloc requests");
