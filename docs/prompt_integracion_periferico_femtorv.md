# Prompt: integrar un periférico Verilog en FemtoRV32 y documentar el proceso

Copiar el bloque de instrucciones siguiente y completar los datos de entrada.
La IA debe tener acceso al repositorio `digital_UN` y a las herramientas de
desarrollo para poder editar y verificar archivos. Sin ese acceso, debe indicar
la limitación y no afirmar que compiló, simuló o generó archivos.

---

## Objetivo

Partiendo de un periférico existente en Verilog, realizar su integración en el
SoC FemtoRV32 del repositorio `digital_UN`:

1. Crear un wrapper de registros mapeados en memoria.
2. Instanciarlo y conectarlo en el SoC.
3. Declarar el mapa y la API en C.
4. Implementar funciones básicas de lectura y escritura de registros.
5. Incorporar el driver a la librería.
6. Crear una aplicación mínima de prueba en C.
7. Verificar simulación y construcción.
8. Documentar el procedimiento en un HTML animado basado directamente en las
   referencias del repositorio, mostrando los archivos y bloques modificados.

No entregues sólo una explicación: crea los archivos autorizados y ejecuta las
comprobaciones que permitan las herramientas disponibles.

## Datos de entrada

Completar antes de implementar:

| Dato | Valor |
|---|---|
| Raíz del repositorio | `<ruta del checkout digital_UN>` |
| Nombre del periférico | `<nombre>` |
| Módulo superior y archivo del núcleo | `<módulo y ruta relativa al repositorio>` |
| Estado del núcleo | `<validado / experimental / desconocido>` |
| Señales funcionales, anchos y reset | `<interfaz del núcleo>` |
| Dirección base y chip-select | `<asignados, o por determinar revisando SOC.v>` |
| Registros y permisos | `<offset, ancho, R/W, reset y efectos laterales>` |
| Interrupción, si aplica | `<señal, polaridad, duración y reconocimiento>` |
| Placa, reloj y restricciones | `<placa, frecuencia real, CST/PCF/SDC>` |
| Comportamiento de la aplicación de prueba | `<estímulos y resultados observables>` |
| HTML de salida | `docs/integracion_<nombre>_femtorv.html` |

Si un dato esencial no puede determinarse a partir del código o documentación,
pregunta por ese dato antes de asumirlo. No reutilices una dirección ya ocupada.

## Alcance y protección del trabajo existente

- Lee las instrucciones del repositorio y revisa el estado de Git antes de editar.
- Trabaja únicamente sobre el periférico y sus puntos de integración autorizados.
- No sobrescribas cambios ajenos ni ejecutes limpiezas generales.
- No modifiques un núcleo validado sin autorización explícita. Añade la interfaz
  del bus en un wrapper independiente.
- No cambies valores que el usuario haya fijado para pruebas sin confirmarlo.
- No cambies de rama, crees commits, hagas push, programes la FPGA ni escribas
  flash sin autorización específica. Crear archivos no autoriza esas acciones.
- Ejecuta tú las herramientas disponibles; no sustituyas la verificación por una
  lista de comandos para que el usuario los ejecute.

## 1. Revisar las referencias y el contrato real

Lee estos archivos antes de diseñar la integración:

**Documentación y apariencia que se deben reutilizar:**

- `docs/periferico_mapeado.html`
- `docs/soc_acceso_periferico.html`
- `docs/integracion_periferico_femtorv.html`, como aplicación del procedimiento
  al PS/2 y ejemplo de referencias a los archivos reales.

**Implementación de referencia:**

- `basic_circuits/test_peripherals/rtl/cores/test/perip_test.v`
- `basic_circuits/test_peripherals/rtl/SOC.v`
- `basic_circuits/test_peripherals/rtl/Makefile`
- `basic_circuits/test_peripherals/firmware/c/libfemtorv/hwmath.c`
- `basic_circuits/test_peripherals/firmware/c/libfemtorv/hwps2.c`
- `basic_circuits/test_peripherals/firmware/c/libfemtorv/include/peripheral_registers.h`
- `basic_circuits/test_peripherals/firmware/c/libfemtorv/include/femtorv32.h`
- `basic_circuits/test_peripherals/firmware/c/libfemtorv/Makefile`
- `basic_circuits/test_peripherals/firmware/c/Makefile`

Comprueba que las rutas existan. Los HTML enseñan el método; el código actual
determina el mapa y las conexiones reales. No copies direcciones ni números de
chip-select de un ejemplo que corresponda a otro periférico.

Identifica los anchos del bus, señales `rd`, `wr`, `cs`, máscaras de escritura,
temporización de lectura y polaridades de reset. Examina también cómo se
inicializa la BRAM y desde qué directorio se ejecuta la síntesis.

## 2. Definir el mapa de registros

Prepara una tabla con nombre, offset en bytes, dirección absoluta, ancho útil,
permiso R/W, valor tras reset y efecto de cada lectura o escritura.

- Distingue los datos persistentes de los pulsos de evento.
- Define expresamente el comportamiento de START, DONE y acknowledge si existen.
- Un pulso DONE no se convierte en una bandera persistente porque C lo consulte.
- Para palabras de 32 bits, utiliza offsets alineados a cuatro bytes.
- Si sólo se decodifican algunos bits de dirección, documenta los alias resultantes.
- No asignes registros de escritura a un núcleo que sólo necesita exponer estado.

## 3. Crear el wrapper Verilog

Usa el estilo y la interfaz de `perip_test.v`, adaptados al contrato comprobado:

- Instancia el núcleo existente.
- Implementa la selección local de registros con `cs` y los bits bajos de dirección.
- Para registros escribibles, carga únicamente el registro seleccionado durante
  una escritura válida; conserva su valor en los demás ciclos.
- Define el tratamiento de máscaras de byte si se admiten escrituras parciales.
- Implementa el camino de lectura y la extensión a 32 bits de los datos pequeños.
- Conserva la temporización compatible con el CPU; no intercambies arbitrariamente
  una lectura síncrona por una combinacional.
- Define reset, accesos inválidos y comportamiento cuando `cs=0`.
- Conecta la petición de interrupción según el núcleo, sin condicionarla al
  chip-select salvo que el contrato lo exija.

Documenta lo que el wrapper realmente hace. Por ejemplo, en el PS/2 existente,
`rd` y `wr` son puertos de interfaz, pero la lectura registrada se actualiza con
`cs`; las escrituras no modifican el estado.

## 4. Integrar el periférico en el SoC

Revisa y modifica todos los puntos necesarios, no sólo la instancia:

1. Puertos externos del SoC y del top de placa.
2. Declaración de datos de retorno y señales auxiliares.
3. Ancho del vector de chip-select, conservando las asignaciones existentes.
4. Decodificador de dirección base.
5. Instancia del wrapper y conexiones al bus.
6. Entrada correspondiente del multiplexor de `mem_rdata`.
7. Reset e interrupción, sin perder las fuentes de interrupción anteriores.
8. Lista completa de fuentes y dependencias del Makefile.
9. Restricciones de pines y reloj, cuando se haya solicitado un objetivo de placa.

Comprueba en el esquema o pinout de la placa la dirección TX/RX desde la
perspectiva de la FPGA. No confundas el reloj del puente USB con el del FPGA.

## 5. Crear la interfaz y el driver C

En `peripheral_registers.h`, declara base, offsets en bytes, máscaras y bits.
En `femtorv32.h`, añade prototipos compatibles con los tipos utilizados.

Implementa el driver siguiendo el patrón del repositorio:

```c
uint32_t hw_nombre_read(uint32_t offset)
{
    volatile uint32_t *per = (volatile uint32_t *)NOMBRE_BASE;
    return per[offset / 4];
}

void hw_nombre_write(uint32_t offset, uint32_t value)
{
    volatile uint32_t *per = (volatile uint32_t *)NOMBRE_BASE;
    per[offset / 4] = value;
}
```

Adapta nombres y cabeceras al proyecto. Usa únicamente offsets válidos y
alineados. Añade funciones específicas de estado o control cuando sean útiles.

Explica por qué se divide el offset entre cuatro: el puntero avanza en palabras
de 32 bits, mientras que el mapa expresa offsets en bytes.

`volatile` no genera esperas, pulsos ni reconocimiento de interrupciones. Una
función de escritura sólo emite un acceso MMIO: el hardware determina su efecto.
Si el periférico ignora escrituras, indícalo; no presentes la función como una
forma de borrar o modificar registros de sólo lectura.

## 6. Incorporar el driver a la librería

- Añade su archivo objeto a `OBJECTS` en `libfemtorv/Makefile`.
- Declara las dependencias de cabeceras correspondientes.
- Comprueba que el objeto se incorpore a `libfemtorv.a`.
- Verifica que la aplicación enlace la implementación: incluir una cabecera no
  sustituye al enlace.
- Si el objetivo de prueba enlaza el objeto directamente, explica esa ruta como
  alternativa; no afirmes que usa la librería cuando no lo hace.

## 7. Crear la aplicación mínima de prueba

Diseña una prueba C que use la API y produzca un resultado observable.

- Inicializa sólo lo que requiera el contrato del periférico.
- Comprueba valores conocidos, operaciones normales y casos límite pertinentes.
- Si usas sondeo, explica qué estado permanece disponible y qué pulsos podrían
  perderse. Si usas una ISR, implementa y verifica su configuración y atención.
- Si informas pulsaciones, distingue estado mantenido de transición 0→1.
- No atribuyas información al hardware que éste no entrega: dos teclas que
  comparten un bit no pueden distinguirse leyendo ese bit.
- Añade startup y linker script específicos sólo si son necesarios; comprueba
  pila, inicialización de `.bss`, mapa y capacidad de BRAM.

## 8. Verificar la construcción

Ejecuta las pruebas y conserva resultados concretos:

- Testbench del wrapper: reset, selección, offsets, lectura y escritura según sus
  permisos, estados y eventos.
- Integración: decodificación de dirección y retorno de datos al CPU.
- Compilación y enlace del firmware C.
- Generación del HEX y comprobación de la imagen usada por la BRAM.
- Síntesis y ruteo con la frecuencia real, si el objetivo está autorizado.

El flujo debe poder iniciarse desde `basic_circuits/test_peripherals/rtl`.
Cuando se genere firmware de prueba, su objetivo debe copiarlo a
`rtl/firmware.hex`. Si Yosys se ejecuta en otra carpeta, prepara allí la misma
imagen y verifica que ambas copias sean idénticas.

Comprueba una construcción en una carpeta de salida nueva, sin borrar trabajo
anterior. Distingue generación de bitstream, programación y funcionamiento de la
aplicación: el CRC de carga no verifica la consola ni el arranque del CPU.

Si se autoriza una prueba física, anuncia inmediatamente antes de programar,
respeta SRAM frente a flash y comprueba la enumeración del puerto. Tras la carga,
prepara la captura y solicita el reset apropiado. No reanudes pruebas que el
usuario haya dejado pendientes.

## 9. Crear el HTML animado: reutilizar las referencias, no rediseñarlas

**Esta condición es obligatoria:** la apariencia y la forma de la animación
deben provenir de `periferico_mapeado.html` y `soc_acceso_periferico.html`.
No basta con conservar sus conceptos y crear un diseño nuevo.

1. Inspecciona ambas páginas, su SVG, CSS, distribución y controles.
2. Reutiliza directamente su estructura visual: núcleo, registros,
   decodificadores, buses, multiplexores, panel de código, tabla y narración.
3. Une sus secuencias: primero construir el periférico mapeado; después mostrar
   cómo se incorpora y se accede a él dentro del SoC.
4. Adapta señales, registros, direcciones, selecciones y fragmentos al periférico
   real. Elimina u oculta lo que no exista; no conserves operandos o escrituras
   del multiplicador como si existieran en PS/2.
5. Mantén el recorrido de construcción **HW: CORE → PERIFÉRICO → SOC** y el
   recorrido **SW: definición de registros → funciones de lectura/escritura →
   inclusión en la librería → aplicación**.
6. Usa un color distinto por etapa, con fondo claro y colores no neón. No
   reemplaces los esquemáticos de las referencias por una colección de tarjetas.
7. Haz visible la correspondencia entre señal del núcleo, registro, offset,
   dirección absoluta y expresión C. Resalta el mismo acceso en dibujo y código.
8. En cada etapa indica **archivo, zona concreta y acción**: conservar, crear,
   modificar o probar. Por ejemplo: instancia, `case` del decodificador,
   multiplexor, prototipos o lista `OBJECTS`.
9. Muestra rutas completas relativas con el prefijo `digital_UN/...`. Los enlaces
   locales deben resolverse desde `docs/`; se pueden añadir enlaces al repositorio
   remoto y a líneas verificadas del código.
10. Mantén los controles Anterior, Siguiente, Reproducir/Pausa e Inicio, la
    selección de escenas y el contador de pasos.
11. Distingue un extracto real de una plantilla conceptual. Una animación didáctica
    no debe presentarse como simulación ciclo a ciclo ni como medición física.
12. No modifiques los dos documentos originales: crea el HTML de salida en `docs/`.

No inventes una nueva apariencia. Si una adaptación requiere mover elementos,
conserva las formas y convenciones del esquema de referencia y evita cruces de
líneas sobre bloques o texto ilegible.

## 10. Validar el HTML y entregar

- Comprueba sintaxis, IDs, enlaces y existencia de cada archivo citado.
- Prueba las escenas, controles y resaltado en un navegador real si está disponible.
- Revisa capturas de la vista del periférico y del SoC frente a las referencias;
  no consideres validada la fidelidad visual sólo porque JavaScript no falla.
- Comprueba que código, registros y direcciones coincidan en cada escena.
- Respeta reducción de movimiento y evita desbordamientos de la página.
- Entrega un resumen breve con archivos creados/modificados, pruebas realizadas
  y limitaciones pendientes. No atribuyas un resultado físico a una compilación.
- No hagas commit, push o programación adicional sin la autorización correspondiente.

## Referencia concreta: PS/2 existente

Estos datos describen el caso de ejemplo; **no son valores universales**:

| Elemento | Implementación |
|---|---|
| Núcleo | `rtl/cores/ps2/PS2_flujo_verilog/PS2_FLUJO.v` |
| Wrapper | `rtl/cores/ps2/perip_ps2.v`, módulo `peripheral_ps2` |
| Base y selección | `0x00480000`, `cs[9]` |
| BUTTONS | offset `0x10`, bits 7:0, sólo lectura |
| DONE | offset `0x14`, bit 0, pulso de 30 ciclos |
| IRQ | Derivada de `count_done`, independiente del chip-select |
| Escrituras | Ignoradas; no modifican botones ni reconocen DONE |
| Driver | `firmware/c/libfemtorv/hwps2.c` |
| Aplicación | `firmware/c/test_ps2.c`, sondeo y reporte de nuevas pulsaciones |
| Construcción desde `rtl` | `build_tang_nano_9k_ps2` |
| Construcción y carga SRAM | `configure_tang_nano_9k_ps2`, sólo con autorización |

Las rutas de esta tabla parten de `basic_circuits/test_peripherals/`.
Verifica el contenido actual del repositorio antes de reutilizar el ejemplo.
