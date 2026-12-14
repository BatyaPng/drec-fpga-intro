ARM_PREFIX ?= arm-none-eabi-

AS=$(ARM_PREFIX)as
LD=$(ARM_PREFIX)ld
CC=$(ARM_PREFIX)gcc
OBJCOPY=$(ARM_PREFIX)objcopy
OBJDUMP=$(ARM_PREFIX)objdump
READELF=$(ARM_PREFIX)readelf

all:
	$(AS) start.s -o start.o
	$(CC) factorial.c -g -c -o factorial.o
	$(LD) -T virt.ld factorial.o start.o -o factorial.elf
	$(OBJCOPY) -O binary factorial.elf factorial.bin
	$(OBJDUMP) -d --visualize-jumps factorial.elf

clean:
	rm -f *.o *.elf *.bin
