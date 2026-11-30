ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/..)
OUT := $(ROOT)/build/mipi_tux
REF := $(ROOT)/Docs/FPGBC_pantalla
RTL := $(shell find $(ROOT)/rtl -name '*.v' | sort)
MODELS := $(REF)/sim/models/rpll_model.v $(REF)/sim/models/clock_ddr/primitives_model.v \
 $(REF)/sim/models/oser8_model.v $(REF)/sim/models/dphy_pads/primitives_model.v \
 $(REF)/sim/models/osc_model.v $(REF)/sim/models/gowin_pad_models.v

.PHONY: capture restore memory
$(OUT)/mipi_tx.vvp: $(RTL) $(ROOT)/sim/mipi_tx_TB.v $(wildcard $(ROOT)/sim/checks/*.vh) $(MODELS)
	@mkdir -p $(OUT)
	cd $(ROOT) && iverilog -g2012 -Wall -Wno-timescale -Irtl/init_sequencer -Isim/checks \
	 -s mipi_tx_TB -o $@ sim/mipi_tx_TB.v $(RTL) $(MODELS)
capture: $(OUT)/mipi_tx.vvp
	cd $(ROOT) && vvp -N $< +short_waits +check_eye +full_frames +waves \
	 +init_hex=rtl/init_sequencer/init_mem.hex > $(OUT)/capture.log 2>&1
	@tail -12 $(OUT)/capture.log
restore:
	cd $(ROOT) && python3 tools/restore_from_pads.py
memory:
	@mkdir -p $(OUT)
	cd $(ROOT) && yosys -Q -T -p 'read_verilog rtl/video_source/*.v; synth_gowin -family gw2a -top video_source; stat; write_json $(OUT)/video_source.json' > $(OUT)/memory-synthesis.log 2>&1
	@tail -20 $(OUT)/memory-synthesis.log
