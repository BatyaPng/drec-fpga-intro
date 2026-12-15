obj-m := alloc.o

KERNELDIR ?= /lib/modules/$(shell uname -r)/build

.PHONY: all modules clean
all: modules test

modules:
	$(MAKE) -C $(KERNELDIR) M=$(CURDIR) modules

test: test.c cmds.h
	$(CC) $(CFLAGS) -Wall -Wextra test.c -o test

clean:
	$(MAKE) -C $(KERNELDIR) M=$(CURDIR) clean
	$(RM) test
