# Herramientas abiertas para FPGA Gowin en Linux

Este tutorial instala **Yosys + nextpnr-himbaechel + Apycula + openFPGALoader** para construir y cargar diseños Verilog en FPGA Gowin. No requiere Gowin IDE, `gw_sh` ni una licencia del fabricante.

Dirigido a Debian/Ubuntu y derivados con compilador C++17. Las instrucciones crean una instalación independiente bajo `$HOME`, sin reemplazar las herramientas de otros proyectos.

## Proyecto PS/2 — Tang Nano 9K

El SoC ejecuta `firmware/c/test_ps2.c`: lee los ocho botones del periférico
PS/2 y muestra por UART cada nueva pulsación. Una tecla mantenida no genera
mensajes nuevos mientras su bit permanezca activo. El núcleo agrupa varios
scancodes en un mismo botón; el texto muestra sus teclas alternativas, no
identifica cuál de ellas se utilizó. Esta aplicación usa sondeo, no ISR.

### Generación desde `rtl`

Directorio de trabajo: `basic_circuits/test_peripherals/rtl`.

| Objetivo del Makefile | Resultado |
|---|---|
| `build_tang_nano_9k_ps2` | Compila firmware, sintetiza, coloca/enruta y genera el `.fs`; no programa la placa. |
| `configure_tang_nano_9k_ps2` | Ejecuta toda la construcción anterior y carga el `.fs` únicamente en SRAM. |

El top es `soc_ps2_tang_nano_9k.v`, con el SoC y la UART a **27 MHz**.
El dispositivo es `GW1NR-LV9QN88PC6/I5`, familia `GW1N-9C`.
Los otros objetivos del Makefile no se sustituyen por este flujo.

La secuencia de construcción es:

1. Compilar la aplicación RV32I con `../firmware/c/Makefile`, objetivo
   `ps2_firmware`; generar un HEX para la BRAM de **4096 bytes**.
2. Copiar ese HEX a **`rtl/firmware.hex`**. Es la copia de referencia visible
   desde `rtl`, y se actualiza cada vez que se ejecuta `ps2_firmware`.
3. Copiar `rtl/firmware.hex` al directorio de construcción. Yosys se ejecuta
   allí, por lo que el `$readmemh("./firmware.hex", MEM)` de la BRAM lee esa
   copia idéntica. También se preparan allí los archivos de inicialización
   requeridos por las fuentes del panel LED.
4. Ejecutar Yosys, nextpnr-himbaechel a 27 MHz y `gowin_pack`.

Salida predeterminada: **`build/nano9k_ps2/soc_ps2_tang_nano_9k.fs`**.
El firmware ELF, HEX y listado quedan en `build/nano9k_ps2/firmware/`;
los registros de síntesis/ruteo y el informe temporal, en `build/nano9k_ps2/`.
`NANO9K_BUILD_DIR` permite comprobar una construcción en una carpeta nueva
sin borrar resultados anteriores.

`NANO9K_OPEN_BIN` selecciona la carpeta de herramientas abiertas instalada.
También se pueden ajustar `NANO9K_YOSYS`, `NANO9K_NEXTPNR` y `NANO9K_PACK`.
Se necesita el compilador `riscv64-unknown-elf`, el conversor existente
`../firmware/firmware_words_src/firmware_words` y la base de datos **GW1N-9C**.
La instalación de ejemplo para GW2A/GW5A descrita más abajo no incluye por sí
sola esa base de datos. No se ejecuta Gowin IDE ni `gw_sh` para este objetivo.

### Pines y consola

Asignaciones de `ps2_tang_nano_9k.cst`, en números de pin del FPGA:

| Puerto | Pin | Nivel / función |
|---|---:|---|
| `clk27` | 52 | LVCMOS33; oscilador de 27 MHz |
| `rst_n` | 4 | LVCMOS18; reset activo bajo |
| `ps2_clk` | 25 | LVCMOS33; pull-up |
| `ps2_dat` | 26 | LVCMOS33; pull-up |
| `RXD` | 18 | Entrada de la FPGA desde el puente USB–UART |
| `TXD` | 17 | Salida de la FPGA hacia el puente USB–UART |

Consola: **57600 baudios, 8N1, sin control de flujo**. El puente verificado fue
`SIPEED_JTAG_Debugger_FactoryAIOT_Pro`, interfaz `if01`, enumerada como
`/dev/ttyUSB1`; comprobar la enumeración en cada conexión.

Después de cargar SRAM, abrir/reconfigurar la consola y **pulsar y soltar
reset**. El mensaje esperado empieza por `PS/2: prueba de pulsaciones`.
En la prueba del 3 de diciembre se recibió texto legible después de reabrir
el puerto y aplicar reset, con el mismo bitstream que antes. No se aisló cuál
de esas dos acciones resolvió la decodificación inicial incorrecta.
No abrir dos lectores sobre la UART simultáneamente.

El [esquema oficial de Sipeed](https://dl.sipeed.com/fileList/TANG/Nano%209K/2_Schematic/Tang_Nano_9k_3672_Schematic.pdf)
identifica TX en 17, RX en 18 y el oscilador FPGA de 27 MHz en 52.
El cristal de 32 MHz del esquema pertenece al BL702, no a este reloj FPGA.

### Registros y estado de prueba

- `0x00480010`: bits A, B, Select, Start, Up, Down, Left y Right, de bit 0 a 7.
- `0x00480014`: bit 0 = `count_done`, activo durante 30 ciclos. Alimenta la
  petición de interrupción del CPU; no es un indicador persistente.
- Ambos registros son de lectura. Las escrituras MMIO se ignoran y no
  reconocen la interrupción. La API C está en `../firmware/c/libfemtorv/hwps2.c`.

La prueba física de 2026-12-03 confirmó el arranque y los botones A, Select,
Start, Up, Down, Left y Right: 719 bytes ASCII recibidos. **B (K/F2) quedó
sin probar**, por decisión de continuar más adelante. No se validó una ISR;
la aplicación de sondeo puede perder una pulsación completa que ocurra
mientras imprime otro mensaje por UART.

La generación desde `rtl` en una carpeta nueva produjo un bitstream idéntico
al probado en placa y cumplió temporización a 27 MHz. En cargas posteriores
no se reprodujo siempre el arranque legible por UART; esa verificación quedó
aplazada por Carlos. No se considera resuelta la repetibilidad de la consola.

## 1. Función de cada herramienta

| Herramienta | Función | Salida |
|---|---|---|
| Yosys | Síntesis del Verilog | Netlist JSON |
| nextpnr-himbaechel, arquitectura Gowin | Colocación, ruteo y análisis temporal | JSON ruteado |
| Apycula / `gowin_pack` | Generación del bitstream | Archivo `.fs` |
| openFPGALoader | Programación por JTAG | Configuración de la FPGA |

El ejecutable de place-and-route utilizado aquí es **`nextpnr-himbaechel`**, no `nextpnr-ice40` ni `nextpnr-ecp5`.

## 2. Dependencias del sistema

```bash
sudo apt update
sudo apt install -y \
  build-essential clang lld git make cmake ninja-build pkg-config \
  bison flex gawk libfl-dev libffi-dev libreadline-dev tcl-dev zlib1g-dev \
  libboost-all-dev libeigen3-dev python3 python3-dev python3-venv \
  graphviz iverilog gtkwave openfpgaloader
```

`iverilog` y `gtkwave` son para simulación; no intervienen en la generación del bitstream. Si la distribución no ofrece `openfpgaloader`, consultar su [instalación oficial](https://trabucayre.github.io/openFPGALoader/guide/install.html).

## 3. Directorios y entorno Python

Ejecutar los bloques siguientes en la misma sesión de terminal. Si se abre otra sesión, restablecer estas variables.

```bash
export GOWIN_ROOT="$HOME/gowin-open-tools"
export GOWIN_PREFIX="$GOWIN_ROOT/install"
export GOWIN_SRC="$GOWIN_ROOT/src"
mkdir -p "$GOWIN_SRC"
python3 -m venv "$GOWIN_PREFIX"
export PATH="$GOWIN_PREFIX/bin:$PATH"
python -m pip install --upgrade pip setuptools wheel
python -m pip install uv 'apycula==0.34'
```

El entorno evita instalar paquetes Python sobre el Python del sistema. Apycula 0.34 es la versión identificada en la instalación local usada como referencia.

**No instalar Apycula solamente desde un checkout de Git sin comprobar sus bases de datos.** El paquete publicado incluye archivos `*.msgpack.xz`; un checkout de fuentes puede no contenerlos. No es necesario ejecutar los fuzzers ni instalar las herramientas propietarias para utilizar el paquete publicado.

Comprobar las bases de datos antes de compilar nextpnr:

```bash
python - <<'PY'
from pathlib import Path
import apycula
base = Path(apycula.__file__).resolve().parent
for name in ('GW2A-18', 'GW2A-18C', 'GW5A-25A'):
    path = base / (name + '.msgpack.xz')
    print(name, 'OK' if path.is_file() else 'FALTA')
    assert path.is_file(), path
PY
```

## 4. Compilar Yosys

La revisión indicada corresponde al Yosys local identificado como **0.59+62**, con soporte de `gw2a`, `gw5a` y `-strict-gw5a-dffs`. Utilizar directorios nuevos; no sobrescribir un checkout de trabajo existente.

```bash
git clone https://github.com/YosysHQ/yosys.git "$GOWIN_SRC/yosys"
git -C "$GOWIN_SRC/yosys" checkout --detach 9aa2dde7e
git -C "$GOWIN_SRC/yosys" submodule update --init --recursive
make -C "$GOWIN_SRC/yosys" config-clang
make -C "$GOWIN_SRC/yosys" -j2 PREFIX="$GOWIN_PREFIX"
make -C "$GOWIN_SRC/yosys" install PREFIX="$GOWIN_PREFIX"
```

Se limita la compilación a dos trabajos para reducir el consumo de RAM. No se necesita `sudo make install` porque el destino pertenece al usuario.

Comprobar versión y familias disponibles:

```bash
yosys -V
yosys -Q -T -p 'help synth_gowin'
```

La ayuda debe incluir `-family gw2a`, `-family gw5a` y `-strict-gw5a-dffs`. Un Yosys antiguo del gestor de paquetes puede no incluir el soporte requerido para la Primer 25K.

## 5. Compilar nextpnr-himbaechel con Gowin

Se fija la revisión del checkout local de referencia. Se incluyen las bases de datos GW2A-18, GW2A-18C y GW5A-25A: el nombre completo del encapsulado se selecciona posteriormente con `--device`.

```bash
git clone https://github.com/YosysHQ/nextpnr.git "$GOWIN_SRC/nextpnr"
git -C "$GOWIN_SRC/nextpnr" checkout --detach 861c57be9c9a0c38ab60b0eabd19903db37efa22
git -C "$GOWIN_SRC/nextpnr" submodule update --init --recursive

cmake -S "$GOWIN_SRC/nextpnr" -B "$GOWIN_ROOT/build-nextpnr" -G Ninja \
  -DARCH=himbaechel \
  -DHIMBAECHEL_UARCH=gowin \
  -DHIMBAECHEL_GOWIN_DEVICES='GW2A-18;GW2A-18C;GW5A-25A' \
  -DAPYCULA_INSTALL_PREFIX="$GOWIN_PREFIX" \
  -DPython3_EXECUTABLE="$GOWIN_PREFIX/bin/python" \
  -DBUILD_GUI=OFF \
  -DBUILD_PYTHON=OFF \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$GOWIN_PREFIX"

cmake --build "$GOWIN_ROOT/build-nextpnr" --parallel 2
cmake --install "$GOWIN_ROOT/build-nextpnr"
```

`APYCULA_INSTALL_PREFIX` hace que la generación de las bases de datos utilice el mismo Python y el mismo Apycula que `gowin_pack`.

`BUILD_PYTHON=OFF` desactiva la integración Python del ejecutable, pero no elimina la necesidad del intérprete Python usado para generar las bases de datos.

Comprobar la instalación:

```bash
nextpnr-himbaechel --version
gowin_pack --help
openFPGALoader --Version
ls "$GOWIN_PREFIX/share/nextpnr/himbaechel/gowin/"
```

Deben aparecer `chipdb-GW2A-18.bin`, `chipdb-GW2A-18C.bin` y `chipdb-GW5A-25A.bin`.

## 6. Familia de síntesis, dispositivo y base de datos

Son tres conceptos distintos:

| FPGA | Familia de Yosys | `--device` de nextpnr | Base de datos / `gowin_pack -d` |
|---|---|---|---|
| GW2AR EQ144 | `gw2a` | `GW2AR-LV18EQ144PC8/I7` | `GW2A-18` o `GW2A-18C`, según revisión del chip |
| Tang Primer 25K | `gw5a` | `GW5A-LV25MG121NC1/I0` | `GW5A-25A` |

**El `C8` de la referencia comercial es un grado de velocidad; no demuestra que la base de datos sea `GW2A-18C`.** La revisión C se identifica mediante el marcado/date code correspondiente. Confirmar la revisión física antes de programar; usar la misma familia en nextpnr y en `gowin_pack`.

El target EQ144 de este proyecto está configurado actualmente con `GW2A-18C`. La instalación de referencia tenía esa base de datos, pero la mera disponibilidad de una base de datos no valida la revisión física de una placa.

## 7. Utilizar las herramientas con este proyecto

Desde la raíz del repositorio `digital_UN`, construir sin programar:

```bash
make -C basic_circuits/test_peripherals/rtl build_gw2ar_eq144 \
  EQ144_OPEN_BIN="$GOWIN_PREFIX/bin" \
  EQ144_YOSYS="$GOWIN_PREFIX/bin/yosys"

make -C basic_circuits/test_peripherals/rtl build_tang_primer_25k \
  PRIMER_OPEN_BIN="$GOWIN_PREFIX/bin" \
  PRIMER_YOSYS="$GOWIN_PREFIX/bin/yosys"
```

Los overrides evitan depender de la ubicación de las herramientas en otra máquina. Las salidas quedan en `build/gw2ar_eq144_open/` y `build/primer25k_open/`, respectivamente.

Antes de programar, comprobar que la construcción terminó sin errores, que existe un `.fs` recién generado y que el análisis temporal pasa para el reloj de la placa. Los warnings de RTL no se corrigen reinstalando herramientas.

### EQ144: pines configurados

| Puerto de SOC | Pin FPGA | Configuración |
|---|---:|---|
| `clk` | 11 | 25 MHz |
| `TXD` | 27 | Salida UART |
| `RXD` | 28 | Entrada UART |
| `resetn` | 38 | Activo bajo, pull-up |
| `interrupt_request` | 39 | Activo alto, pull-down |
| `LEDS` | 45 | Salida LED |

### Programación en SRAM con FT232R/FT232RL

| FT232 | JTAG de la FPGA |
|---|---|
| TXD | TDI |
| CTS | TDO |
| DTR | TCK |
| RXD | TMS |
| GND | GND |

Verificar que los niveles de E/S del adaptador sean compatibles con el banco JTAG; para esta conexión se requieren niveles de 3,3 V. No alimentar una placa ya alimentada desde el adaptador. Este cableado es JTAG, **no** el UART de los pines 27/28.

Solo después de validar el bitstream y el hardware:

```bash
make -C basic_circuits/test_peripherals/rtl configure_gw2ar_eq144 \
  EQ144_OPEN_BIN="$GOWIN_PREFIX/bin" \
  EQ144_YOSYS="$GOWIN_PREFIX/bin/yosys"
```

El target usa `openFPGALoader --cable ft232RL --pins TXD:CTS:DTR:RXD --write-sram`. No escribe la Flash. Si hay varios adaptadores FTDI, seleccionar el programador mediante `EQ144_FTDI_SERIAL`. Aplicar reset a la placa después de cargar el diseño.

## 8. Diagnóstico

| Mensaje | Acción |
|---|---|
| `License verification failed` | Se ejecutó una herramienta propietaria. Este flujo no debe invocar `gw_sh`. |
| `Unable to read chipdb ...` | Comprobar la familia incluida al compilar nextpnr y el directorio de instalación. No cambiar la familia física solamente para evitar el error. |
| `For the GW2A series you need to specify ... family` | Añadir `--vopt family=GW2A-18` o `GW2A-18C`, según el chip. |
| `Unconstrained IO` | Asignar el puerto real en el CST. No ignorar el error ni escoger un pin ocupado. |
| `Invalid constraint: #...` | Eliminar esas líneas o utilizar comentarios compatibles con el parser; no asumir sintaxis de shell en el CST. |
| `Permission denied` al acceder a USB | Revisar reglas udev y permisos del programador siguiendo la documentación de openFPGALoader. No usar permisos globales `777`. |
| El ruteo no termina o se interrumpe | Guardar el log y comprobar la fase donde se detuvo. No afirmar que hay bitstream válido si el empaquetado no terminó. |

## 9. Fuentes y alcance de verificación

- [Yosys: instalación y compilación](https://yosyshq.readthedocs.io/projects/yosys/en/latest/getting_started/installation.html).
- [Yosys, revisión usada como referencia](https://github.com/YosysHQ/yosys/tree/9aa2dde7e).
- [nextpnr, revisión usada como referencia](https://github.com/YosysHQ/nextpnr/tree/861c57be9c9a0c38ab60b0eabd19903db37efa22).
- [Apycula](https://github.com/YosysHQ/apicula), paquete instalado de referencia: 0.34.
- [openFPGALoader: FT232R en bitbang](https://trabucayre.github.io/openFPGALoader/guide/advanced.html).

Revisión del tutorial: 2026-10-13. Versiones y opciones contrastadas con las herramientas y fuentes locales. **No se ejecutó una instalación limpia completa para validar todos los pasos del tutorial.** La compilación/colocación del SoC EQ144 se comprobó durante la preparación; eso no implica validación de programación, revisión física del chip ni funcionamiento del SoC en hardware.
