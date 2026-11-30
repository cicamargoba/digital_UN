# Implementación independiente del sistema MIPI LCD

Fuentes nuevas bajo `MIPI_LCD/rtl/`, según la instrucción de Carlos del
2026-11-30. El repositorio de referencia `Docs/FPGBC_pantalla` no se modificó.
Se conservan los módulos y el cableado del TOP de referencia, sustituyendo la
fuente de barras por una ROM interna de imagen y reorganizando sus FSM.

## Arquitectura general

`fpgbc.v` integra BOARD_CONTROL, PHY_SUPERVISOR, PANEL_STARTUP,
INIT_SEQUENCER, VIDEO_SOURCE, MIPI_TX y PHY. La simulación no omite la
inicialización LP, el encuadre, el empaquetado ni la serialización del PHY.

La lectura de imagen se implementa en `video_source/image_rom.v` como ROM
síncrona con dos puertos de lectura. El registro de memoria se lee en ↑ de
CLK_BYTE y el consumidor toma la palabra estable en ↓, conservando el
contrato del datapath. No se agregó una lectura asíncrona para simular una
memoria que después no pueda mapearse a BSRAM.

La imagen suministrada es `../images/250px-Tux.png`. Se reduce conservando
proporciones a 121×144 y se centra en un lienzo blanco de 144×144. Se almacena
en RGB565 y se expande por réplica de bits a RGB888 antes de formar las palabras
DSI. Cada columna y cada fila se repite cinco veces, produciendo 720×720.

El orden de bytes es `(R0,G0)`, `(B0,R1)`, `(G1,B1)`, con el byte bajo por D0
y el alto por D1. Dos píxeles adyacentes pueden pertenecer a posiciones de ROM
distintas, especialmente en los límites de las repeticiones impares de cinco.

## FSM y datapath

Se separaron cálculo combinatorio de estado siguiente, memoria secuencial de
estado y salidas combinatorias explícitas por estado en INIT_SEQUENCER_CTRL,
LP_TX_STEP_SEQ, LINK_FSM, PHY_SUPERVISOR_CONTROL, las dos FSM de PANEL_STARTUP
y las dos de PHY_CTRL_GOWIN.

Los bloques combinatorios nuevos usan `always_comb` (compilar con soporte
SystemVerilog), para garantizar también su evaluación al inicio de simulación.
Los contadores, sincronizadores y registros de datos siguen siendo secuenciales.
`phy/phy_ctrl/phy_ctrl_outputs.v` separa los registros físicos de los drivers,
conservando su actualización en ↓. READY conserva además un bloqueo combinatorio
por reset/aislamiento para que sea seguro aun sin reloj.

## Recursos de síntesis

Síntesis Yosys del TOP, familia GW2A:

| Recurso | Resultado |
|---|---:|
| Datos lógicos de imagen | 331776 bits, 41472 bytes |
| ROM de imagen | 20 DPX9B |
| ROM de inicialización | 1 SPX9 |
| BSRAM total | 21 de 46 bloques del GW2AR-18 |
| LUT1 + LUT2 + LUT3 + LUT4 | 1159 |
| Flip-flops DFF* | 473 |

Ocupación preliminar del TOP: 45,7 % de BSRAM y 3,0 % de flip-flops.
Las 1159 LUT1–4 más 511 celdas ALU equivalen aproximadamente al 8,1 % de
las 20736 posiciones lógicas; no es un informe de ocupación después del enrutado.

La estimación inicial era de 21 bloques para la imagen sola; la síntesis
optimizó su organización a 20. La capacidad se contrastó con la tabla de
recursos del [GW2AR-18, DS226](https://cdn.gowinsemi.com.cn/DS226E.pdf).
Las cifras prueban cabida en recursos lógicos, no cierre de temporización,
enrutado ni validación eléctrica. No se utiliza SDRAM/PSRAM ni memoria externa.

## Simulación y reconstrucción

El banco `../sim/mipi_tx_TB.v` instancia el TOP completo. Utiliza modelos de
primitivas Gowin de la referencia, sin modificar esos archivos. Acorta esperas
largas de arranque/inicialización únicamente en el banco; no cambia el RTL.

Resultado del cuadro completo:

- 18 paquetes LP, 204 bytes DSI, 18 WAIT y END.
- 743 períodos de línea, de ellos 720 RGB; 1166 ciclos por línea.
- Cabeceras, CRC y estructura de paquetes comprobados desde los pads modelados.
- 777600 palabras capturadas, equivalentes a 1555200 bytes RGB.
- `../images/restored.png`: 720×720, reconstruida exclusivamente desde esas palabras.
- Repetición 5×5 validada; comparación posterior píxel a píxel con la referencia
  RGB565 expandida sin diferencias. La referencia no alimenta el decodificador.

El receptor de simulación muestrea D0_HS y D1_HS usando CLK_HS_PAD, serialización
LSB primero. Escribe los bytes de payload recibidos, no los datos internos de
la ROM ni VID_WORD. Los tiempos y niveles son los del modelo digital, no una
medición en la placa.

Artefactos relativos a MIPI_LCD:

- `build/mipi_tux/capture.log`: resultados del TOP.
- `build/mipi_tux/pads_rgb_words.hex`: payload decodificado de pads.
- `build/mipi_tux/restored-receipt.json`: hashes y procedencia.
- `build/mipi_tux/pads.vcd`: ondas desde el inicio del vídeo hasta seis líneas RGB.
- `Docs/FPGBC_ONDAS_SIMULADAS.svg`: ventana extraída del VCD.
- `Docs/FPGBC_ANIMACION.html`: animación y acceso a imagen/ondas.
- `build/mipi_tux/full-synthesis.log`: síntesis del sistema completo.

Los bancos unitarios existentes de LP_TX, INIT_SEQUENCER y LINK_FSM también
pasaron con estas nuevas fuentes. PANEL_STARTUP pasó a escala real con fases
de referencia de 0 ns y 9 ns: flancos LP, CDC, pulso de 8000 ciclos y espera
de 100 ms. Evidencia: `build/mipi_tux/panel-startup-tests.log`.

## Reproducción para mantenimiento

Desde MIPI_LCD, el asistente puede ejecutar:

```sh
python3 tools/prepare_tux_rom.py images/250px-Tux.png --output Docs/tux_rom --rtl-hex rtl/video_source/tux_144_rgb565.hex
make -f sim/Makefile capture
make -f sim/Makefile restore
python3 tools/render_pad_waves.py
make -f sim/Makefile memory
```

Para síntesis completa se requiere `read_verilog -sv -Irtl/init_sequencer`
sobre las fuentes de `rtl/` y `synth_gowin -family gw2a -top fpgbc`, sin
`-nobram`. El flujo de empaquetado de la referencia no se reutiliza: rechaza
inicialización BSRAM. No se produjo ni cargó un bitstream nuevo.
