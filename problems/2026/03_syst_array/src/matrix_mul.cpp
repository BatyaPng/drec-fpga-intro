#include <cstdint>

extern "C" {
void matrix_mul(int size, const uint64_t* a, const uint64_t* b, uint64_t* c) {
    for (int i = 0; i < size; i++) {
        for (int j = 0; j < size; j++) {
            uint64_t sum = 0;

            for (int k = 0; k < size; k++)
                sum += a[i * size + k] * b[k * size + j];

            c[i * size + j] = sum;
        }
    }
}

}
