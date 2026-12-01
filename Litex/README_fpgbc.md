# FPGBC: LCD MIPI DSI en LiteX

El perfil `with_mipi_lcd` del [target FPGBC](fpgbc_target.py) usa la copia local de MIPI_LCD en `rtl/`, junto al [adaptador](rtl/fpgbc_mipi.py). Instancia [`fpgbc.v`](rtl/fpgbc.v) directamente: conserva el supervisor, el prearranque del LCD, LPDT y el transmisor HS. La compilación de LiteX no lee la carpeta de origen ni el submódulo de pantalla del SoC de referencia.

El LCD se alimenta de la ROM en BSRAM (144 × 144 RGB565, réplica 5× en X e Y, salida 720 × 720 RGB888). La [fuente local](rtl/video_source/video_source.v) lee por adelantado el siguiente par de píxeles y lo registra antes de entregarlo al empaquetador. Así, el camino de medio ciclo desde BSRAM no incluye el cálculo de CRC. La ROM, el contrato `VID_*` y el PHY no cambian. No usa framebuffer, DMA ni PSRAM; la CPU no necesita escribir registros para mostrar la imagen. La PLL de MIPI conserva su referencia de 40 MHz y sus salidas de 55/220 MHz, independientemente del reloj del SoC.

La [plataforma](board/fpgbc_plat.py) incorpora el pinout de LCD (`HS/LP`, pin 26 de control, pines 46/47 de retroiluminación) y las definiciones de botones, EEPROM, GB Link y PSRAM SiP. La PSRAM sólo está declarada; el SoC sigue usando su RAM de bloque. `serial` y `GB_Link` son alternativos: comparten los pines 27/28. El perfil sin LCD conserva el nombre de salida `fpgbc_plat`; el de LCD genera `fpgbc_mipi`.

El flujo MIPI usa Yosys, nextpnr-himbaechel con SDC y el empaquetador Apicula con los ajustes DSI de `FPGBC_digital_UN` (banco LVDS25 y `TLVDS_TBUF` con habilitación dinámica). El build incluye ambos flancos lógicos del enlace tal como están en el RTL, y no omite fallos de temporización. El place-and-route y el empaquetado no sustituyen la validación del panel en placa.
