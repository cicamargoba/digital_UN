#include <femtorv32.h>
#include "include/peripheral_registers.h"

/* offset: PS2_BUTTONS o PS2_DONE, expresados en bytes. */
uint32_t hw_ps2_read(uint32_t offset)
{
    volatile uint32_t *ps2 = (volatile uint32_t *)PS2_BASE;

    return ps2[offset / 4];
}

/* Emite una escritura de bus de 32 bits. El hardware actual la ignora;
 * no cambia los botones, no envia comandos ni reconoce la interrupcion. */
void hw_ps2_write(uint32_t offset, uint32_t value)
{
    volatile uint32_t *ps2 = (volatile uint32_t *)PS2_BASE;

    ps2[offset / 4] = value;
}

uint8_t hw_ps2_buttons(void)
{
    volatile uint32_t *ps2 = (volatile uint32_t *)PS2_BASE;

    return (uint8_t)(ps2[PS2_BUTTONS / 4] & PS2_BUTTONS_MASK);
}

uint8_t hw_ps2_done(void)
{
    volatile uint32_t *ps2 = (volatile uint32_t *)PS2_BASE;

    return (uint8_t)(ps2[PS2_DONE / 4] & PS2_DONE_MASK);
}
