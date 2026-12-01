#
# This file is part of LiteX-Boards.
#
# Copyright (c) 2023 Icenowy Zheng <uwu@icenowy.me>
# SPDX-License-Identifier: BSD-2-Clause

from migen import *

from litex.build.generic_platform import *
from litex.build.gowin.platform import GowinPlatform
from litex.build.openfpgaloader import OpenFPGALoader


# IOs ----------------------------------------------------------------------------------------------

_io = [
    # Clk / Rst.
    ("clk40",  0, Pins("11"), IOStandard("LVCMOS33")),

    # Serial.
    ("serial", 0,
        Subsignal("rx", Pins("28")),
        Subsignal("tx", Pins("27")),
        IOStandard("LVCMOS33")
    ),
    # GB_Link y serial comparten RX/TX: pedir sólo uno de los dos.
    ("GB_Link", 0,
        Subsignal("serial_out", Pins("27")),
        Subsignal("serial_in", Pins("28")),
        Subsignal("clk", Pins("30")),
        Subsignal("clk_oe", Pins("29")),
        IOStandard("LVCMOS33")
    ),

    # SPIFlash.
    ("spiflash", 0,
        Subsignal("cs_n", Pins("94"), IOStandard("LVCMOS33")),
        Subsignal("clk",  Pins("93"), IOStandard("LVCMOS33")),
        Subsignal("miso", Pins("96"), IOStandard("LVCMOS33")),
        Subsignal("mosi", Pins("95"), IOStandard("LVCMOS33")),
    ),

    ("eeprom_i2c", 0,
        Subsignal("scl", Pins("24")),
        Subsignal("sda", Pins("23")),
        IOStandard("LVCMOS33")
    ),

    ("game_buttons_n", 0,
        Subsignal("a", Pins("51")), Subsignal("b", Pins("50")),
        Subsignal("start", Pins("97")), Subsignal("select", Pins("98")),
        Subsignal("right", Pins("99")), Subsignal("up", Pins("101")),
        Subsignal("down", Pins("100")), Subsignal("left", Pins("102")),
        IOStandard("LVCMOS33"), Misc("PULL_MODE=UP")
    ),
    ("volume_buttons_n", 0,
        Subsignal("up", Pins("119")), Subsignal("down", Pins("121")),
        IOStandard("LVCMOS25"), Misc("PULL_MODE=UP")
    ),
    # El pulsador de volumen es global_rst_n en FPGBC_digital_UN.
    ("reset_n", 0, Pins("120"), IOStandard("LVCMOS25"), Misc("PULL_MODE=UP")),

    # PSRAM SiP: nextpnr asigna estos 26 IOB internos por nombre.
    ("O_psram_ck",      0, Pins(2)),
    ("O_psram_ck_n",    0, Pins(2)),
    ("O_psram_cs_n",    0, Pins(2)),
    ("O_psram_reset_n", 0, Pins(2)),
    ("IO_psram_dq",     0, Pins(16)),
    ("IO_psram_rwds",   0, Pins(2)),

    ("panel_ctrl_out", 0, Pins("26"), IOStandard("LVCMOS33"),
        Misc("DRIVE=8"), Misc("SLEW_RATE=SLOW"), Misc("PULL_MODE=UP")),
    ("backlight", 0, Subsignal("en", Pins("46")), Subsignal("pwm", Pins("47")),
        IOStandard("LVCMOS33"), Misc("PULL_MODE=NONE")),

]

# MIPI: el RTL usa una salida explícita por pin. Los nombres en mayúsculas
# evitan que el generador CST de LiteX fusione P/N en una sola restricción.
MIPI_DSI_PINS = {
    "HS_D0_P": "117", "HS_D0_N": "116", "HS_D1_P": "115", "HS_D1_N": "114",
    "HS_CLK_P": "113", "HS_CLK_N": "112",
    "LP_D0_P": "122", "LP_D0_N": "123", "LP_D1_P": "124", "LP_D1_N": "125",
    "LP_CLK_P": "126", "LP_CLK_N": "128",
}

for name, pin in MIPI_DSI_PINS.items():
    lp = name.startswith("LP_")
    electrical = [IOStandard("LVCMOS12" if lp else "LVDS25"), Misc("PULL_MODE=NONE")]
    if lp:
        electrical += [Misc("DRIVE=8"), Misc("SLEW_RATE=FAST")]
    _io.append((name, 0, Pins(pin), *electrical))

# Connectors ---------------------------------------------------------------------------------------

_connectors = [
]

# Platform -----------------------------------------------------------------------------------------

class Platform(GowinPlatform):
    default_clk_name   = "clk40"
    default_clk_period = 1e9/40e6

    def __init__(self, dock="standard", toolchain="apicula"):

        GowinPlatform.__init__(self, "GW2AR-LV18EQ144PC8/I7", _io, _connectors, toolchain=toolchain, devicename="GW2AR-18C")

        self.toolchain.options["use_mspi_as_gpio"]  = 1
        self.toolchain.options["use_sspi_as_gpio"]  = 1
        self.toolchain.options["use_ready_as_gpio"] = 1
        self.toolchain.options["use_done_as_gpio"]  = 1
        self.toolchain.options["rw_check_on_ram"]   = 1

    def create_programmer(self, kit="openfpgaloader"):
        if kit == "openfpgaloader":
            return OpenFPGALoader(cable="ft2232")
        if kit == "ft232rl":
            programmer = OpenFPGALoader(cable="ft232RL")
            programmer.cmd += ["--pins", "TXD:CTS:RTS:RXD"]
            return programmer
        raise ValueError(f"Programmer not supported: {kit}")

    def do_finalize(self, fragment):
        GowinPlatform.do_finalize(self, fragment)
        self.add_period_constraint(self.lookup_request("clk40", loose=True), 1e9/40e6)
