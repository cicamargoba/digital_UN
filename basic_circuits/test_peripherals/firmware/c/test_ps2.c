#include <femtostdlib.h>
#include "libfemtorv/include/peripheral_registers.h"

static void report_pressed(uint8_t pressed)
{
    if (pressed & PS2_BUTTON_A)
        print_string("A: J / Num8\r\n");
    if (pressed & PS2_BUTTON_B)
        print_string("B: K / F2\r\n");
    if (pressed & PS2_BUTTON_SELECT)
        print_string("Select: Espacio / Num0\r\n");
    if (pressed & PS2_BUTTON_START)
        print_string("Start: Enter\r\n");
    if (pressed & PS2_BUTTON_UP)
        print_string("Up: W / Num2\r\n");
    if (pressed & PS2_BUTTON_DOWN)
        print_string("Down: S / Num3\r\n");
    if (pressed & PS2_BUTTON_LEFT)
        print_string("Left: A / Num.\r\n");
    if (pressed & PS2_BUTTON_RIGHT)
        print_string("Right: D / Num6\r\n");
}

int main(void)
{
    uint8_t previous = 0u;

    print_string("\r\nPS/2: prueba de pulsaciones\r\n");
    print_string("Se indican las teclas que comparten cada boton.\r\n");
    print_string("Presione una tecla reconocida.\r\n");

    /* Sondeo del estado persistente; DONE es un pulso y no se espera aqui.
     * Los mensajes UART bloquean: una pulsacion completa durante su envio
     * puede perderse. No se habilitan interrupciones en esta prueba basica. */
    for (;;) {
        uint8_t current = hw_ps2_buttons();
        uint8_t pressed = (uint8_t)(current & (uint8_t)~previous);

        previous = current;
        report_pressed(pressed);
    }
}
