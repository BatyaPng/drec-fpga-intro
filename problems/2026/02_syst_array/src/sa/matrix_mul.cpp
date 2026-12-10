#define SIZE 4

typedef unsigned long long u64;

extern "C" void matrix_mul(const u64* a, const u64* b, u64* c) {
    for (int i = 0; i < SIZE; ++i) {
        for (int j = 0; j < SIZE; ++j) {
            u64 sum = 0;
            for (int k = 0; k < SIZE; ++k) {
                sum += a[i * SIZE + k] * b[k * SIZE + j];
            }
            c[i * SIZE + j] = sum;
        }
    }
}
