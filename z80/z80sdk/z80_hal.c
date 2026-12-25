#include <stdint.h>
#include <stddef.h>

// Hardware serial TX on Z80 I/O port 0x01 (captured by Rust z80-rl-emulator RLBus::cpu_outp).
void z80_putc(uint8_t ch) {
    __asm__ volatile (
        "ld a, %0\n\t"
        "out (0x01), a"
        :
        : "r"(ch)
        : "a"
    );
}

void z80_write(const uint8_t *ptr, size_t len) {
    for (size_t i = 0; i < len; i++) {
        z80_putc(ptr[i]);
    }
}

void z80_out(uint8_t port, uint8_t val) {
    __asm__ volatile (
        "push de\n\t"
        "ld e, %0\n\t"
        "ld d, %1\n\t"
        "ld c, e\n\t"
        "ld a, d\n\t"
        "out (c), a\n\t"
        "pop de"
        :
        : "r"(port), "r"(val)
        : "a", "c"
    );
}

// Host-to-Z80 input mailbox at 0xD000:
//   0xD000..0xD001: uint16_t length (little-endian)
//   0xD002..0xD0FF: payload bytes (up to 254 bytes)
#define Z80_INBOX_LEN_ADDR  ((volatile const uint16_t *)0xD000)
#define Z80_INBOX_DATA_ADDR ((volatile const uint8_t *)0xD002)

uint16_t z80_inbox_len(void) {
    return *Z80_INBOX_LEN_ADDR;
}

uint8_t z80_inbox_byte(uint16_t idx) {
    return Z80_INBOX_DATA_ADDR[idx];
}
