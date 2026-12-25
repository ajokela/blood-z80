#include <stdint.h>
#include <stddef.h>

volatile uint8_t z80_out_buf[64];
volatile uint16_t z80_out_len = 0;

void z80_putc(uint8_t b) {
    uint16_t n = z80_out_len;
    if (n < sizeof(z80_out_buf)) {
        z80_out_buf[n] = b;
        z80_out_len = n + 1;
    }
}

void z80_write(const uint8_t *ptr, size_t len) {
    for (size_t i = 0; i < len; i++) {
        z80_putc(ptr[i]);
    }
}
