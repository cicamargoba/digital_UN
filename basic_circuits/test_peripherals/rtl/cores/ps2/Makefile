TARGET = PS2_FLUJO
TOP = $(TARGET)
PER_TOP = peripheral_ps2
PER_TB = perip_ps2_TB

IVERILOG ?= iverilog
VVP ?= vvp
YOSYS ?= yosys
GTKWAVE ?= gtkwave
NETLISTSVG ?= netlistsvg
YOSYS_DATDIR ?= $(shell yosys-config --datdir)
ECP5_SIM_DIR ?= $(YOSYS_DATDIR)/ecp5
ECP5_SIM_CELLS ?= $(ECP5_SIM_DIR)/common_sim.vh $(ECP5_SIM_DIR)/ccu2c_sim.vh

FLOW_DIR = PS2_flujo_verilog
RX_DIR = Recepcion_verilog
ID_DIR = IdentificarTrama_verilog
NES_DIR = salida_nes_verilog

OBJS = $(FLOW_DIR)/$(TARGET).v \
       $(FLOW_DIR)/controlPS2_FLUJO.v \
       $(FLOW_DIR)/datapathPS2_FLUJO.v \
       $(RX_DIR)/RX_PS2.v \
       $(RX_DIR)/controlRX_PS2.v \
       $(RX_DIR)/datapathRX_PS2.v \
       $(ID_DIR)/ID_trama.v \
       $(NES_DIR)/salida_nes.v

PER_OBJS = perip_ps2.v $(OBJS)
CORE_TB = $(FLOW_DIR)/$(TARGET)_TB.v
SIM_FLAGS = -g2012 -DBENCH -DSIM -DPASSTHROUGH_PLL -DBOARD_FREQ=27 -DCPU_FREQ=27
BUILD_DIR = build
WAVES ?= 1

.PHONY: all sim sim_per synth synth_per sim_post_syn sim_post_syn_per wave wave_per svg svg_per clean

all: sim

$(BUILD_DIR):
	mkdir -p $@

$(BUILD_DIR)/$(TARGET).vvp: $(CORE_TB) $(OBJS) Makefile | $(BUILD_DIR)
	$(IVERILOG) $(SIM_FLAGS) -s $(TARGET)_TB -o $@ $(CORE_TB) $(OBJS)

$(BUILD_DIR)/$(PER_TB).vvp: $(PER_TB).v $(PER_OBJS) Makefile | $(BUILD_DIR)
	$(IVERILOG) $(SIM_FLAGS) -s $(PER_TB) -o $@ $(PER_TB).v $(PER_OBJS)

sim: $(BUILD_DIR)/$(TARGET).vvp
	cd $(BUILD_DIR) && $(VVP) $(TARGET).vvp
	@if [ "$(WAVES)" = "1" ]; then $(GTKWAVE) $(BUILD_DIR)/$(TARGET)_TB.vcd & fi

sim_per: $(BUILD_DIR)/$(PER_TB).vvp
	cd $(BUILD_DIR) && $(VVP) $(PER_TB).vvp
	@if [ "$(WAVES)" = "1" ]; then $(GTKWAVE) $(BUILD_DIR)/$(PER_TB).vcd & fi

$(BUILD_DIR)/$(TOP).json $(BUILD_DIR)/$(TOP)_synth.v &: $(OBJS) Makefile | $(BUILD_DIR)
	$(YOSYS) -v3 -l $(BUILD_DIR)/$(TOP)_synth.log -p 'synth_ecp5 -top $(TOP) -json $(BUILD_DIR)/$(TOP).json; write_verilog -attr2comment $(BUILD_DIR)/$(TOP)_synth.v' $(OBJS)

$(BUILD_DIR)/$(PER_TOP).json $(BUILD_DIR)/$(PER_TOP)_synth.v &: $(PER_OBJS) Makefile | $(BUILD_DIR)
	$(YOSYS) -v3 -l $(BUILD_DIR)/$(PER_TOP)_synth.log -p 'synth_ecp5 -top $(PER_TOP) -json $(BUILD_DIR)/$(PER_TOP).json; write_verilog -attr2comment $(BUILD_DIR)/$(PER_TOP)_synth.v' $(PER_OBJS)

synth: $(BUILD_DIR)/$(TOP).json

synth_per: $(BUILD_DIR)/$(PER_TOP).json

$(BUILD_DIR)/$(PER_TOP)_PS.vvp: $(PER_TB).v $(BUILD_DIR)/$(PER_TOP)_synth.v $(ECP5_SIM_CELLS) Makefile
	$(IVERILOG) -g2012 -I $(ECP5_SIM_DIR) -s $(PER_TB) -o $@ $(PER_TB).v $(BUILD_DIR)/$(PER_TOP)_synth.v $(ECP5_SIM_CELLS)

sim_post_syn: sim_post_syn_per

sim_post_syn_per: $(BUILD_DIR)/$(PER_TOP)_PS.vvp
	cd $(BUILD_DIR) && $(VVP) $(PER_TOP)_PS.vvp
	@if [ "$(WAVES)" = "1" ]; then $(GTKWAVE) $(BUILD_DIR)/$(PER_TB).vcd & fi

wave:
	$(GTKWAVE) $(BUILD_DIR)/$(TARGET)_TB.vcd &

wave_per:
	$(GTKWAVE) $(BUILD_DIR)/$(PER_TB).vcd &

svg: $(OBJS) | $(BUILD_DIR)
	$(YOSYS) -p 'prep -top $(TOP); write_json $(BUILD_DIR)/$(TOP)_rtl.json' $(OBJS)
	$(NETLISTSVG) $(BUILD_DIR)/$(TOP)_rtl.json -o $(BUILD_DIR)/$(TOP).svg
	$(YOSYS) -p 'prep -top $(TOP) -flatten; write_json $(BUILD_DIR)/$(TOP)_flat.json' $(OBJS)
	$(NETLISTSVG) $(BUILD_DIR)/$(TOP)_flat.json -o $(BUILD_DIR)/$(TOP)_flat.svg

svg_per: $(PER_OBJS) | $(BUILD_DIR)
	$(YOSYS) -p 'prep -top $(PER_TOP); write_json $(BUILD_DIR)/$(PER_TOP)_rtl.json' $(PER_OBJS)
	$(NETLISTSVG) $(BUILD_DIR)/$(PER_TOP)_rtl.json -o $(BUILD_DIR)/$(PER_TOP).svg
	$(YOSYS) -p 'prep -top $(PER_TOP) -flatten; write_json $(BUILD_DIR)/$(PER_TOP)_flat.json' $(PER_OBJS)
	$(NETLISTSVG) $(BUILD_DIR)/$(PER_TOP)_flat.json -o $(BUILD_DIR)/$(PER_TOP)_flat.svg

clean:
	rm -f $(BUILD_DIR)/$(TARGET).vvp $(BUILD_DIR)/$(PER_TB).vvp \
	      $(BUILD_DIR)/$(TARGET)_TB.vcd $(BUILD_DIR)/$(PER_TB).vcd \
	      $(BUILD_DIR)/$(TOP).json $(BUILD_DIR)/$(PER_TOP).json \
	      $(BUILD_DIR)/$(TOP)_synth.v $(BUILD_DIR)/$(PER_TOP)_synth.v \
	      $(BUILD_DIR)/$(TOP)_synth.log $(BUILD_DIR)/$(PER_TOP)_synth.log \
	      $(BUILD_DIR)/$(TOP)_PS.vvp $(BUILD_DIR)/$(PER_TOP)_PS.vvp \
	      $(BUILD_DIR)/$(TOP)_rtl.json $(BUILD_DIR)/$(PER_TOP)_rtl.json \
	      $(BUILD_DIR)/$(TOP)_flat.json $(BUILD_DIR)/$(PER_TOP)_flat.json \
	      $(BUILD_DIR)/$(TOP).svg $(BUILD_DIR)/$(PER_TOP).svg \
	      $(BUILD_DIR)/$(TOP)_flat.svg $(BUILD_DIR)/$(PER_TOP)_flat.svg
