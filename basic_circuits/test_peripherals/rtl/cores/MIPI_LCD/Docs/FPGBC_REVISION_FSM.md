# Revisión de estructura de FSM — 2026-11-30

**Alcance de esta revisión inicial:** fuentes de referencia en
`FPGBC_pantalla/rtl/`, que permanecen sin modificar. Después de la autorización
de Carlos se creó una implementación separada en `../rtl/` con FSM reorganizadas
y fuente de imagen en memoria interna. Sus resultados y límites están en
[`../rtl/README.md`](../rtl/README.md); los incumplimientos de la tabla siguiente
describen la referencia original, no el estado de las nuevas fuentes.

## Criterio solicitado

Cada FSM debe separar:

1. Lógica de estado siguiente: combinatoria.
2. Memoria de estado: secuencial.
3. Lógica de salida: combinatoria, con todas las salidas de control asignadas
   explícitamente en cada estado, una asignación por línea.

Los valores por defecto antes del `case` no sustituyen esas asignaciones
explícitas. Deben definirse también las condiciones de reset y estado inválido.
Contadores, registros de datos y sincronizadores siguen siendo secuenciales;
este criterio no exige convertir el datapath en lógica combinatoria.

## Fuentes y alcance

RTL local: `FPGBC_pantalla/rtl/`. Se inspeccionaron las ocho máquinas de estados
explícitas de los seis archivos siguientes. Se contrastaron sus secuencias
principales con las páginas 5, 6, 7, 14, 16 y 20 de
`FPGBC_FLUJOS.pdf` y las interfaces correspondientes de
`FPGBC_BLOQUES_INTERNOS.pdf` mediante extracción de texto.

No es una certificación visual de todas las conexiones de los diagramas,
equivalencia formal, cierre de temporización ni validación eléctrica.

## Hallazgos

Rutas relativas a `FPGBC_pantalla/rtl/`; líneas referidas a la versión inspeccionada.

| Archivo / FSM | Evidencia | Cumplimiento estructural |
|---|---|---|
| `init_sequencer/init_sequencer_ctrl.v` / STATE | Líneas 26–49: transición y memoria juntas en `posedge`. Líneas 52–69: defaults globales y asignaciones parciales en cada estado. | No cumple los tres bloques ni salidas completas por estado. |
| `mipi_tx/link_fsm/link_fsm.v` / STATE | Líneas 83–130: transición, registro de estado y auxiliares `ENTER_T`/`VIDEO_STARTED` juntos. Desde 132: defaults, estados agrupados y salidas parciales; `LOAD_T` se calcula al final. | No cumple. |
| `mipi_tx/lp_tx/lp_tx_step_seq.v` / STATE | Líneas 32–46: transición secuencial. Desde 64: defaults y salidas parciales; `LD_BYTE`, `USE_MARK` y `LP_WE` se calculan fuera del `case`. Líneas 61–62: `INIT_NEXT` y `LP_DONE` por `assign`. | No cumple. Mantener separados los registros `TAKEN` y `FIX_IDX`. |
| `phy/phy_supervisor/phy_supervisor_control.v` / STATE | Desde 37: transiciones en bloque secuencial. Líneas 56–57: `RESET` y `ALLOW` decodifican directamente bits de estado. | No cumple el formato solicitado; la codificación directa es funcionalmente deliberada, no un fallo demostrado. |
| `board/panel_startup.v` / BYTE_STATE y REF_STATE | Desde 73 y 120: transiciones mezcladas con contadores y registros de control. `PANEL_CTRL` se actualiza secuencialmente; `PRE_LP_PN` usa defaults y decodificación parcial. | Ambas FSM incumplen el formato. Preservar los dos dominios de reloj y sus sincronizadores. |
| `phy/phy_ctrl/phy_ctrl_gowin.v` / CLK_STATE y DAT_STATE | Desde 47: transición y estado juntos en `posedge`. Desde 91: controles de drivers registrados en `negedge` y retenidos entre condiciones. Desde 154: `SER_MODE` con default global. | Ambas FSM incumplen el formato; los registros de salida tienen un contrato temporal de medio ciclo que debe preservarse. |

**Resultado:** ninguna de estas ocho FSM presenta íntegramente la estructura
solicitada. Esto no demuestra por sí solo un fallo funcional: los defaults
combinatorios pueden evitar latches, y la retención en registros secuenciales
puede ser intencional.

## Correspondencia funcional revisada

- INIT_SEQUENCER conserva READ → REQUEST → TX → LOAD_DELAY/DELAY → ADV_WAIT;
  espera `INIT_DONE_TX` antes del retardo y distingue `INIT_NEXT` de `INIT_READY`.
- LINK_FSM conserva admisión LP, confirmación, preparación HS, SoT, datos,
  drenaje y retorno LP11; el temporizador funciona en el flanco opuesto.
- LP_TX conserva IDLE → ENTRY → CMD → DATA → EXIT y la confirmación posterior
  de LP11. El contador y el registro de aceptación participan en el handshake.
- PHY_SUPERVISOR conserva WAIT_REF → ACQUIRE → ENABLED con vigilancia y rearme.
- PANEL_STARTUP y PHY_CTRL distribuyen la secuencia entre dominios/flancos;
  el comportamiento no se debe sustituir por una FSM de un único flanco.

Estas correspondencias no eliminan la discrepancia de estructura. Los flujos
describen el comportamiento del RTL existente, no prueban que esté escrito
con tres bloques.

## Condiciones para una corrección posterior

Primero separar el cálculo NEXT_STATE de la memoria STATE, sin alterar estados,
condiciones, prioridades, resets ni flancos. Después expandir la tabla de salidas
completa por estado. Mantener el datapath y sus enables claramente separados.

No reemplazar directamente por salidas combinatorias los controles registrados
del PHY: cambiaría el instante en que actúan los drivers. Su lógica combinatoria
de control y sus registros físicos deben representarse como bloques separados,
conservando las secuencias de aislamiento, bias y habilitación.

El RTL se describe en el README como probado en placa. Esta revisión no lo
modifica; una refactorización necesita autorización expresa y comprobación de
equivalencia temporal, además de la regresión.

## Simulación

Regresión existente ejecutada con Icarus Verilog y productos fuera del proyecto.
Los 16 bancos Verilog y la segunda ejecución de PANEL_STARTUP con fase de
referencia de 9 ns terminaron sin fallo. El integrado verificó inicialización,
inicio de vídeo, CRC, corte y rearme ante pérdida de relojes. No se ejecutó
el modo extendido de dos cuadros completos.

La etapa Python no quedó aprobada: inicialmente fallaron siete de 27 pruebas
porque faltaba el directorio temporal absoluto que el test presupone. Tras
crear únicamente ese directorio, pasaron 21 y seis fallaron por ausencia del
atributo `apycula.gowin_pack.bsram_init_map`.

El entorno del host usa Python 3.13 y apycula 0.35; el proyecto solicita
Python 3.11 y fija apycula 0.32 en `pixi.lock`. No se encontró Pixi disponible
ni entorno local `.pixi/envs/default`. Queda pendiente repetir las pruebas
Python con el entorno fijado antes de atribuir esos errores al código.
No se cambiaron dependencias globales, RTL ni tests y no se programó la placa.

Los resultados funcionales no implican cumplimiento de la estructura de FSM:
la separación en tres bloques y las salidas explícitas siguen pendientes.
