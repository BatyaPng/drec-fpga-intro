obj-m := alloc.o

KERNELDIR ?= /lib/modules/$(shell uname -r)/build

.PHONY: all modules clean
all: modules

modules:
	$(MAKE) -C $(KERNELDIR) M=$(CURDIR) modules

clean:
	$(MAKE) -C $(KERNELDIR) M=$(CURDIR) clean
