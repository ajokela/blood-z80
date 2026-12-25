#include <stdint.h>
#include <stddef.h>

static inline uint8_t in_80(void) {
    uint8_t v;
    __asm__ volatile ("in a, (0x80)\n\tld %0, a" : "=r"(v) : : "a");
    return v;
}

static inline uint8_t in_81(void) {
    uint8_t v;
    __asm__ volatile ("in a, (0x81)\n\tld %0, a" : "=r"(v) : : "a");
    return v;
}

static inline void out_80(uint8_t v) {
    __asm__ volatile ("ld a, %0\n\tout (0x80), a" : : "r"(v) : "a");
}

static inline void out_81(uint8_t v) {
    __asm__ volatile ("ld a, %0\n\tout (0x81), a" : : "r"(v) : "a");
}

// Initialize MC6850 ACIA (master reset, then 8N1 / div16).
void rs_acia_init(void) {
    out_80(0x03);
    out_80(0x15);
}

void rs_putc(uint8_t ch) {
    while ((in_80() & 0x02) == 0) {}
    out_81(ch);
}

void rs_write(const uint8_t *ptr, size_t len) {
    for (size_t i = 0; i < len; i++) {
        rs_putc(ptr[i]);
    }
}

uint8_t rs_rx_ready(void) {
    return (in_80() & 0x01);
}

uint8_t rs_getc(void) {
    while ((in_80() & 0x01) == 0) {}
    return in_81();
}

// RetroShield SD Card ports (0x10..0x13)
void rs_sd_cmd(uint8_t cmd) {
    __asm__ volatile ("ld a, %0\n\tout (0x10), a" : : "r"(cmd) : "a");
}

uint8_t rs_sd_status(void) {
    uint8_t v;
    __asm__ volatile ("in a, (0x11)\n\tld %0, a" : "=r"(v) : : "a");
    return v;
}

uint8_t rs_sd_read(void) {
    uint8_t v;
    __asm__ volatile ("in a, (0x12)\n\tld %0, a" : "=r"(v) : : "a");
    return v;
}

void rs_sd_write(uint8_t val) {
    __asm__ volatile ("ld a, %0\n\tout (0x12), a" : : "r"(val) : "a");
}

void rs_sd_fname(uint8_t val) {
    __asm__ volatile ("ld a, %0\n\tout (0x13), a" : : "r"(val) : "a");
}

// RetroShield Memory Dump ports (0x82..0x86)
void rs_mem_dump(uint16_t addr, uint16_t len) {
    uint8_t a_lo = (uint8_t)(addr & 0xFF);
    uint8_t a_hi = (uint8_t)(addr >> 8);
    uint8_t l_lo = (uint8_t)(len & 0xFF);
    uint8_t l_hi = (uint8_t)(len >> 8);
    __asm__ volatile ("ld a, %0\n\tout (0x82), a" : : "r"(a_lo) : "a");
    __asm__ volatile ("ld a, %0\n\tout (0x83), a" : : "r"(a_hi) : "a");
    __asm__ volatile ("ld a, %0\n\tout (0x84), a" : : "r"(l_lo) : "a");
    __asm__ volatile ("ld a, %0\n\tout (0x85), a" : : "r"(l_hi) : "a");
    __asm__ volatile ("xor a\n\tout (0x86), a" : : : "a");
}

uint8_t rs_peek(uint16_t addr) {
    return *((volatile const uint8_t *)addr);
}
