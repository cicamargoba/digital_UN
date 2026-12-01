from pathlib import Path
from shutil import copyfile

from migen import Instance, Module
from litex.build.yosys_wrapper import YosysWrapper

from board.fpgbc_plat import MIPI_DSI_PINS


RTL_DIR = Path(__file__).resolve().parent
MIPI_DIRS = ("board", "init_sequencer", "mipi_tx", "phy", "video_source")
IMAGE_ROM = Path("video_source/tux_144_rgb565.hex")
CLOCKS_SDC = "fpgbc_mipi_clocks.sdc"


class FPGBCMIPI(Module):
    """Use the corrected MIPI transmitter and ROM as an autonomous LiteX peripheral."""

    def __init__(self, platform, clk40, reset_n):
        if not (RTL_DIR / "fpgbc.v").is_file():
            raise FileNotFoundError(f"Missing FPGBC MIPI RTL: {RTL_DIR}")

        sources = [RTL_DIR / "fpgbc.v"]
        for directory in MIPI_DIRS:
            sources.extend((RTL_DIR / directory).rglob("*.v"))
        for source in sorted(sources):
            platform.add_source(str(source), language="systemverilog")
        platform.add_verilog_include_path(str(RTL_DIR / "init_sequencer"))

        backlight = platform.request("backlight")
        self.specials += Instance("fpgbc", name="mipi_lcd",
            i_clk40=clk40,
            i_global_rst_n=reset_n,
            o_panel_ctrl_out=platform.request("panel_ctrl_out"),
            o_backlight_en=backlight.en,
            o_backlight_pwm=backlight.pwm,
            **{f"o_{name}": platform.request(name) for name in MIPI_DSI_PINS},
        )

    @staticmethod
    def prepare_build(toolchain, build_dir, sys_clk_freq):
        build_dir = Path(build_dir)
        # image_rom.v uses a path relative to the synthesis working directory.
        destination = build_dir / "rtl" / IMAGE_ROM
        destination.parent.mkdir(parents=True, exist_ok=True)
        copyfile(RTL_DIR / IMAGE_ROM, destination)

        (build_dir / CLOCKS_SDC).write_text(
            "create_clock -period 25 [get_ports clk40]\n"
            "create_clock -period 25 [get_nets crg_clk40]\n"
            f"create_clock -period {1e9/sys_clk_freq:.6f} [get_nets crg_clkout]\n"
            "create_clock -period 18.181818 [get_nets mipi_lcd.clk_byte]\n"
            "create_clock -period 4.545455 [get_nets mipi_lcd.link.CLK_HS]\n"
            "create_clock -period 9.090909 [get_nets mipi_lcd.link.forwarded.PCLK_110]\n"
            "create_clock -period 32.258064 [get_nets mipi_lcd.supervisor.CLK_WD]\n",
            encoding="ascii",
        )
        # Two wrappers refer to the same pads. Merge only identical IBUFs
        # after flattening. Let the Gowin HCLK placer assign the two PLLs.
        template = YosysWrapper._default_template
        toolchain._yosys_template = [*template[:-1],
            "opt_merge -share_all t:IBUF",
            template[-1],
        ]
        toolchain._pnr_opts += f" --vopt disable_gp_clock_routing --sdc {CLOCKS_SDC} "
