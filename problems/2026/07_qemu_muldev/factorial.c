#define UARTDR 0x9000000
#define MULDEV_A 0x9008000
#define MULDEV_B 0x9008008
#define MULDEV_RESULT 0x9008010

typedef unsigned char uint8_t;
typedef unsigned long long uint64_t;

void pl011_putc(const uint8_t c) {
    *(volatile uint8_t *)UARTDR = c;
}

void muldev_set(const uint64_t a, const uint64_t b) {
    *(volatile uint64_t *)MULDEV_A = a;
    *(volatile uint64_t *)MULDEV_B = b;
}

uint64_t muldev_get() {
    return *(volatile uint64_t *)MULDEV_RESULT;
}

void entry() {
    unsigned int factorial = 1;

    pl011_putc('1');
    for (int i = 1; i <= 5; i++) {
        muldev_set(factorial, i);
        factorial = muldev_get();

        pl011_putc(' ');
        if (factorial >= 100)
            pl011_putc('0' + factorial / 100);
        if (factorial >= 10)
            pl011_putc('0' + factorial / 10 % 10);
        pl011_putc('0' + factorial % 10);
    }
    pl011_putc('\n');
}
