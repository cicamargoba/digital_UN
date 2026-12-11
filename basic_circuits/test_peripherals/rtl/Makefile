#   run make TOP=SOC or make TOP=SOC_flash
#   minicom -b 1000000 -D /dev/ttyACM0    #PARA la ICESugar-Pro corriendo Linux 
EFINITY_HOME  = /home/carlos/Embedded/efinity/2023.2/
EFXPT_HOME    = $(EFINITY_HOME)/pt

TARGET=SOC
TOP=SOC

ECP5_SIM_CELLS  = $(shell yosys-config --datdir/ecp5/cells_sim.v)
ECP5_SIM_CELLS += $(shell yosys-config --datdir/ecp5/cells_bb.v)
#ECP5_SIM_CELLS += $(shell yosys-config --datdir/ecp5/cells_map.v)

EFINIX_SIM_CELLS   = sim_models_efx/efx_ff.v  sim_models_efx/efx_dpram_5k.v sim_models_efx/efx_ram_5k.v sim_models_efx/efx_lut4.v sim_models_efx/efx_add.v sim_models_efx/efx_gbufce.v 
ICE40_SIM_CELLS=$(shell yosys-config --datdir/ice40/cells_sim.v)


GOWIN_BOARD=primer_25k


ifeq ($(GOWIN_BOARD),nano_20k)
    DEVICE = GW2AR-LV18QN88C8/I7
    FAMILY = GW2AR-18C
else ifeq ($(GOWIN_BOARD),primer_25k)
    DEVICE = GW5A-LV25MG121NC1/I0
    FAMILY = GW5A-25A
else
    $(error GOWIN_BOARD=$(GOWIN_BOARD) no válido. Usa: nano_20k o primer_25k)
endif

TCL_SCRIPT = auto_generated.tcl

#COMM_OBJS+= cores/cpu/femtorv32_quark_V2.v

#COMM_OBJS+= cores/cpu/femtorv32_quark_V2.v
#COMM_OBJS+= cores/cpu/femtorv32_quark_un.v
COMM_OBJS+= cores/cpu/femtorv32_quark_un_irq.v
COMM_OBJS+= cores/uart/perip_uart.v
COMM_OBJS+= cores/uart/uart.v

COMM_OBJS+=cores/bin2bcd/add_sub_c2.v
COMM_OBJS+=cores/bin2bcd/bin2bcd.v
COMM_OBJS+=cores/bin2bcd/mux2.v
COMM_OBJS+=cores/bin2bcd/count.v
COMM_OBJS+=cores/bin2bcd/ctrl_b2b.v  
COMM_OBJS+=cores/bin2bcd/perip_bin2bcd.v
COMM_OBJS+=cores/bin2bcd/lsr4.v
COMM_OBJS+=cores/bin2bcd/reg_msb.v

COMM_OBJS+=cores/bcd2bin/bcd2bin.v
COMM_OBJS+=cores/bcd2bin/perip_bcd2bin.v
COMM_OBJS+=cores/bcd2bin/rsr4.v
COMM_OBJS += cores/bram/bram.v

# --------------------------------------------------------------#
# --------------------------------------------------------------#
# Incluir los archivos que hacen parte del periférico a probar--#
# --------------------------------------------------------------#
# --------------------------------------------------------------#

COMM_OBJS+= cores/test/perip_test.v
COMM_OBJS+= cores/test/mult/mult_32.v
COMM_OBJS+= cores/test/mult/acc.v
COMM_OBJS+= cores/test/mult/comp.v
COMM_OBJS+= cores/test/mult/lsr_mult.v
COMM_OBJS+= cores/test/mult/control_mult2.v
COMM_OBJS+= cores/test/mult/rsr.v

PS2_DIR = cores/ps2
PS2_OBJS = perip_ps2.v
PS2_OBJS += PS2_flujo_verilog/PS2_FLUJO.v
PS2_OBJS += PS2_flujo_verilog/controlPS2_FLUJO.v
PS2_OBJS += PS2_flujo_verilog/datapathPS2_FLUJO.v
PS2_OBJS += Recepcion_verilog/RX_PS2.v
PS2_OBJS += Recepcion_verilog/controlRX_PS2.v
PS2_OBJS += Recepcion_verilog/datapathRX_PS2.v
PS2_OBJS += IdentificarTrama_verilog/ID_trama.v
PS2_OBJS += salida_nes_verilog/salida_nes.v
COMM_OBJS += $(addprefix $(PS2_DIR)/,$(PS2_OBJS))

LED_PANEL_DIR = cores/Led_panel_AI_12bpp
LED_PANEL_OBJS = perip_led_panel.v led_panel_4k.v ctrl_lp4k.v count.v memory_V2.v comp.v lsr_led.v mux_led.v
LED_PANEL_OBJS += text_ram.v font_rom.v text_palette.v text_color.v text_memory.v text_mix.v text_overlay.v
LED_PANEL_OBJS += sprite_demo.v sprite_table.v sprite_detector.v sprite_select.v sprite_half.v sprite_rom.v sprite_collision.v sprite_engine.v
COMM_OBJS += $(addprefix $(LED_PANEL_DIR)/,$(LED_PANEL_OBJS))
LED_PANEL_MEM_FILES = image0.hex image1.hex font8x8.mem pal16.mem text_demo_top.mem sprite_demo_patterns.mem sprite_demo_palette.mem

COMM_OBJS +=  SOC.v

OBJS += $(COMM_OBJS)

FLASH_OBJS =  $(COMM_OBJS)
FLASH_OBJS += cores/spi_flash/MappedSPIFlash.v
FLASH_OBJS += SOC_flash.v
SIM_OBJS   = cores/sim_spi_flash/spiflash.v



BUILD_DIR = build
SIM_QUARK_BUILD_DIR ?= $(BUILD_DIR)/sim_quark
GTKWAVE ?= gtkwave

all: sim_quark

sim_quark:
	mkdir -p "$(SIM_QUARK_BUILD_DIR)"
	iverilog -g2012 -DBENCH -s bench -o "$(SIM_QUARK_BUILD_DIR)/sim_quark" bench_quark.v $(OBJS)
	vvp "$(SIM_QUARK_BUILD_DIR)/sim_quark" +VCD=$(SIM_QUARK_BUILD_DIR)/bench.vcd
	$(GTKWAVE) "$(SIM_QUARK_BUILD_DIR)/bench.vcd"

sim_irq:
	rm -f a.out *.vcd
	iverilog -DBENCH  bench_quark_irq.v $(OBJS)
	vvp a.out
	gtkwave bench.vcd

sim_quark_flash:
	rm -f a.out *.vcd
	iverilog -DBENCH -DSIM -DPASSTHROUGH_PLL -DBOARD_FREQ=27 -DCPU_FREQ=27 bench_quark_flash.v $(FLASH_OBJS) $(SIM_OBJS)
	vvp a.out
	gtkwave bench.vcd

sim_verilator: 
	verilator -CFLAGS '-I../libfemtorv32/ -DSTANDALONE_FEMTOELF' -DBENCH -DBOARD_FREQ=10 -DCPU_FREQ=10 -DPASSTHROUGH_PLL -Wno-fatal \
	--top-module SOC -cc -exe sim_main.cpp libfemtorv32/femto_elf.c soc_femto.v
	cd obj_dir; make -f VSOC.mk 
	obj_dir/VSOC

## ---------------------
## post-synth simulation
## ---------------------
sim_post_syn_quark:  $(OBJS)
	rm -f *vpp

#	         yosys -v3 -p  'abc -dff; read_verilog $(OBJS); abc -keepff ;  synth_ecp5  -top $(TARGET); write_verilog $(TOP)_synth.v' -l ${TARGET}.rpt
	yosys -v3 -l synth.log -p ' synth_ecp5 -top $(TOP) -json $(TOP).json; write_verilog -attr2comment $(TOP)_synth.v' ${OBJS}
	iverilog -g2012 -DSYNTH -o $@_PS.vpp -s bench  bench_quark.v $(TOP)_synth.v $(ECP5_SIM_CELLS)
#	yosys -v3  -p ' read_verilog $(OBJS);  synth_ice40  -top $(TARGET); write_verilog $(TOP)_synth.v' -l ${TARGET}.rpt
#	iverilog -g2012 -DSYNTH -o $@_PS.vpp -s bench  bench_quark.v $(TOP)_synth.v $(ICE40_SIM_CELLS)

	vvp $@_PS.vpp
	gtkwave bench.vcd &

sim_post_syn_quark_efx:  $(OBJS)
	rm -f *vpp *.vcd
	yosys -v3 -l synth.log -p ' synth_efinix -top SOC -json $(TOP).json; write_verilog -attr2comment $(TOP)_synth.v' ${OBJS}
	iverilog -DSYNTH -o $@_PS.vpp -s $(TARGET)_TB $(TARGET)_TB.v $(TOP)_synth.v $(EFINIX_SIM_CELLS) 
	vvp $@_PS.vpp
	gtkwave $(TARGET)_TB.vcd
  	
svg: $(OBJS)
	yosys -p "prep -top ${TARGET}; write_json ${TARGET}.json" -DPASSTHROUGH_PLL -DBOARD_FREQ=27 -DCPU_FREQ=27  ${OBJS}
	netlist2svg ${TARGET}.json -o ${TARGET}.svg  #--skin default.svg
	yosys -p "prep -top ${TARGET} -flatten; write_json ${TARGET}_flat.json" ${OBJS}
	netlist2svg ${TARGET}_flat.json -o ${TARGET}_flat.svg  #--skin default.svg



configure: ${TARGET}.fs
	sudo openFPGALoader -b tangprimer20k -m impl/pnr/project.fs
########################
#  LATTICE COLORLIGHT 5A
########################
$(TARGET)_out.config: $(TARGET).json
	nextpnr-ecp5 --json $(BUILD_DIR)/$< --lpf $(TARGET).lpf --textcfg $(BUILD_DIR)/$@ --25k --package CABGA256 --speed 6  --timing-allow-fail --seed 1 --lpf-allow-unconstrained  --log $(TARGET)_pnr.log 
#	nextpnr-ecp5 --json $< --lpf $(TARGET).lpf --textcfg $@ --25k --package CABGA381 --speed 6  --timing-allow-fail --seed 1 --lpf-allow-unconstrained
$(TARGET).json: $(OBJS)
	mkdir -p $(BUILD_DIR)
#	yosys -p 'verilog_defaults -push; verilog_defaults -add -defer; read_verilog -formal $(OBJS); verilog_defaults -pop; attrmap -tocase keep -imap keep="true" keep=1 -imap keep="false" keep=1 -remove keep=0; synth_ecp5 -top $(TARGET); write_json $(BUILD_DIR)/$@' -l $(BUILD_DIR)/${TARGET}.rpt
	yosys -v3 -l synth.log -p 'attrmap -tocase keep -imap keep="true" keep=1  ; synth_ecp5 -top $(TARGET);  write_json  $(BUILD_DIR)/$@' ${OBJS} -l $(BUILD_DIR)/${TARGET}.rpt

$(TARGET).bit: $(TARGET)_out.config
	ecppack --bootaddr 0 --compress $(BUILD_DIR)/$< --svf $(BUILD_DIR)/${TARGET}.svf --bit $(BUILD_DIR)/$@

configure_lattice: ${TARGET}.bit   # TDI:TDO:TCK:TMS TXD:CTS:DTR:RXD
#	sudo openFPGALoader -c ft232RL --pins=0:3:4:1 -m $(BUILD_DIR)/${TARGET}.bit 	
#	sudo openFPGALoader -c ft232RL --pins=RXD:RTS:TXD:CTS -m $(BUILD_DIR)/${TARGET}.bit 	
	sudo openFPGALoader -c ft232RL --pins=TXD:CTS:DTR:RXD -m $(BUILD_DIR)/${TARGET}.bit	
########################
#  LATTICE COLORLIGHT I5
########################
$(TARGET)_i5.json: $(OBJS)
	mkdir -p $(BUILD_DIR)
	yosys -p 'verilog_defaults -push; verilog_defaults -add -defer; read_verilog -formal $(OBJS); verilog_defaults -pop; attrmap -tocase keep -imap keep="true" keep=1 -imap keep="false" keep=0 -remove keep=0; synth_ecp5 -top $(TARGET); write_json $(BUILD_DIR)/$@' -l $(BUILD_DIR)/${TARGET}.rpt

$(TARGET)_i5_out.config: $(TARGET)_i5.json
	nextpnr-ecp5 --json $(BUILD_DIR)/$< --lpf $(TARGET)_i5.lpf --textcfg $(BUILD_DIR)/$@ --25k --package CABGA381 --speed 6  --timing-allow-fail --seed 1 --lpf-allow-unconstrained

$(TARGET)_i5.bit: $(TARGET)_i5_out.config
	ecppack --bootaddr 0 --compress $(BUILD_DIR)/$< --svf $(BUILD_DIR)/${TARGET}.svf --bit $(BUILD_DIR)/$@

configure_i5: ${TARGET}_i5.bit   # TDI:TDO:TCK:TMS
	sudo openFPGALoader -b colorlight-i5 -m $(BUILD_DIR)/${TARGET}_i5.bit 

.PHONY: clean

########################
#  LATTICE SUGAR-PRO v1.3
########################
$(TARGET)_sugar.json: $(OBJS)
	mkdir -p $(BUILD_DIR)
	yosys -p 'verilog_defaults -push; verilog_defaults -add -defer; read_verilog -formal $(OBJS); verilog_defaults -pop; attrmap -tocase keep -imap keep="true" keep=1 -imap keep="false" keep=0 -remove keep=0; synth_ecp5 -top $(TARGET); write_json $(BUILD_DIR)/$@' -l $(BUILD_DIR)/${TARGET}.rpt

$(TARGET)_sugar_out.config: $(TARGET)_sugar.json
	nextpnr-ecp5 --json $(BUILD_DIR)/$< --lpf $(TARGET)_sugar.lpf --textcfg $(BUILD_DIR)/$@ --25k --package CABGA256 --speed 6  --timing-allow-fail --seed 1 --lpf-allow-unconstrained

$(TARGET)_sugar.bit: $(TARGET)_sugar_out.config
	ecppack --bootaddr 0 --compress $(BUILD_DIR)/$< --svf $(BUILD_DIR)/${TARGET}.svf --bit $(BUILD_DIR)/$@

configure_sugar: ${TARGET}_sugar.bit   # TDI:TDO:TCK:TMS
	sudo openFPGALoader -b colorlight-i5 -m $(BUILD_DIR)/${TARGET}_sugar.bit 



########################
#  LATTICE COLORLIGHT I9
########################
$(TARGET)_i9.json: $(OBJS)
	mkdir -p $(BUILD_DIR)
	yosys -p 'verilog_defaults -push; verilog_defaults -add -defer; read_verilog -formal $(OBJS); verilog_defaults -pop; attrmap -tocase keep -imap keep="true" keep=1 -imap keep="false" keep=0 -remove keep=0; synth_ecp5 -top $(TARGET); write_json $(BUILD_DIR)/$@' -l $(BUILD_DIR)/${TARGET}.rpt

$(TARGET)_i9_out.config: $(TARGET)_i9.json
	nextpnr-ecp5 --json $(BUILD_DIR)/$< --lpf $(TARGET)_i9.lpf --textcfg $(BUILD_DIR)/$@ --45k --package CABGA381 --speed 6  --timing-allow-fail --seed 1 --lpf-allow-unconstrained

$(TARGET)_i9.bit: $(TARGET)_i9_out.config
	ecppack --bootaddr 0 --compress $(BUILD_DIR)/$< --svf $(BUILD_DIR)/${TARGET}.svf --bit $(BUILD_DIR)/$@

configure_i9: ${TARGET}_i9.bit   # TDI:TDO:TCK:TMS
	sudo openFPGALoader -b colorlight-i9 -m $(BUILD_DIR)/${TARGET}_i9.bit 


.PHONY: clean

##########################
#    ICEBREAKER
##########################
# minicom -D /dev/tty.usbserial-ibIkUv2U1 -b57600. en macOS
configure_icebreaker: 
#set -e
	yosys -l icebreaker.rpt -p 'verilog_defaults -push; verilog_defaults -add -defer; read_verilog  $(OBJS); verilog_defaults -pop; attrmap -tocase keep -imap keep="true" keep=1 -imap keep="false" keep=0 -remove keep=0; synth_ice40 -dsp -top ${TOP}; write_json  ${TOP}.json'
	nextpnr-ice40 --json ${TOP}.json --pcf SOC_icebreaker.pcf --asc icebreaker.asc  --pre-pack icebreaker_pre_pack.py  --up5k --package sg48 --timing-allow-fail --seed 1 
	icepack -s icebreaker.asc icebreaker.bin 
	iceprog -d i:0x0403:0x6010 icebreaker.bin

##########################
#    EFINIX ECB_T20_T113
#    Files:
#    SOC_peri.xml   pines
#    SOC.xml        source code
##########################
EFINITY_HOME=/Work/CAD/efinity/2024.2/
EFXPT_HOME=$(EFINITY_HOME)/pt
create_files:
#	export EFINITY_HOME=/Work/CAD/efinity/2024.2/
#	export PATH=$$PATH:/Work/CAD/efinity/2024.2/bin
#	export EFXPT_HOME=$(EFINITY_HOME)/pt
	$(EFINITY_HOME)/bin/python3  femtorv32.py
synth_efinix: create_files
	efx_map --project "$(TOP)" --root "$(TOP)" --write-efx-verilog "outflow/$(TOP).map.v" --write-premap-module "outflow/$(TOP).elab.vdb" --binary-db "outflow/$(TOP).vdb" --device "T20Q144" --family "Trion" --veri_option "verilog_mode=verilog_2k,vhdl_mode=vhdl_2008" --work-dir "work_syn" --output-dir "outflow" --project-xml "$(TOP).xml" --I "."
place_and_route_efinix: synth_efinix
#	efx_run_pt.py  "$(TOP)"  "Trion"  "T20Q144"
	efx_pnr --circuit "$(TOP)" --family "Trion" --device "T20Q144" --operating_conditions "C3" --pack --place --vdb_file "outflow/$(TOP).vdb" --use_vdb_file "on" --place_file "outflow/$(TOP).place" --route_file "outflow/$(TOP).route" --sdc_file "$(TOP).sdc" --sync_file "outflow/$(TOP).interface.csv" --seed "1" --placer_effort_level "2" --max_threads "-1" --print_critical_path "10" --work_dir "work_pnr" --output_dir "outflow" --timing_analysis "on" --load_delay_matrix
	efx_pnr --circuit "$(TOP)" --family "Trion" --device "T20Q144" --operating_conditions "C3" --route --vdb_file "outflow/$(TOP).vdb" --use_vdb_file "on" --place_file "outflow/$(TOP).place" --route_file "outflow/$(TOP).route" --sdc_file "$(TOP).sdc" --sync_file "outflow/$(TOP).interface.csv" --seed "1" --placer_effort_level "2" --max_threads "-1" --print_critical_path "10" --work_dir "work_pnr" --output_dir "outflow" --timing_analysis "on" --load_delay_matrix
bitstream_efinix: place_and_route_efinix
	$(EFINITY_HOME)/bin/efx_pgm --source "work_pnr/$(TOP).lbf" --dest "outflow/$(TOP).hex" --device "T20Q144" --family "Trion" --periph "outflow/$(TOP).lpf" --interface_designer_settings "outflow/$(TOP)_or.ini" --enable_external_master_clock "off" --oscillator_clock_divider "DIV8" --active_capture_clk_edge "posedge" --spi_low_power_mode "on" --io_weak_pullup "on" --enable_roms "smart" --mode "active" --width "1" --release_tri_then_reset "on"
configure_efinix: bitstream_efinix
	openFPGALoader -b trion_t120_bga576  outflow/$(TOP).bit
clean_efinix:
	rm -rf work_pnr work_pt work_syn outflow $(TOP).peri.xml

##########################
#    EFINIX TI60
##########################

#EFINITY_HOME=/home/carlos/Embedded/efinity/2023.2/
#EFXPT_HOME=$(EFINITY_HOME)/pt

svg_flash: $(FLASH_OBJS)
	yosys -p "prep -top ${TARGET}; write_json ${TARGET}.json" -DPASSTHROUGH_PLL -DBOARD_FREQ=27 -DCPU_FREQ=27  ${FLASH_OBJS}
	netlistsvg ${TARGET}.json -o ${TARGET}_flash.svg  #--skin default.svg
	yosys -p "prep -top ${TARGET} -flatten; write_json ${TARGET}_flat.json" ${FLASH_OBJS}
	netlistsvg ${TARGET}_flat.json -o ${TARGET}_flat_flash.svg  #--skin default.svg

create_files_flash:
	$(EFINITY_HOME)/bin/python3  femtorv32_flash.py
synth_flash: create_files_flash
	$(EFINITY_HOME)/bin/efx_map --project "$(TOP)" --root "$(TOP)" --write-efx-verilog "outflow/$(TOP).map.v" --write-premap-module "outflow/$(TOP).elab.vdb" --binary-db "outflow/$(TOP).vdb" --device "T20Q144" --family "Trion" --veri_option "verilog_mode=verilog_2k,vhdl_mode=vhdl_2008" --work-dir "work_syn" --output-dir "outflow" --project-xml "$(TOP).xml" --I "."
place_and_route_flash: synth_flash
	$(EFINITY_HOME)/bin/python3  "/home/carlos/Embedded/efinity/2023.2/scripts/efx_run_pt.py"  "$(TOP)"  "Trion"  "T20Q144"
	$(EFINITY_HOME)/bin/efx_pnr --circuit "$(TOP)" --family "Trion" --device "T20Q144" --operating_conditions "C3" --pack --place --vdb_file "outflow/$(TOP).vdb" --use_vdb_file "on" --place_file "outflow/$(TOP).place" --route_file "outflow/$(TOP).route" --sdc_file "$(TOP).sdc" --sync_file "outflow/$(TOP).interface.csv" --seed "1" --placer_effort_level "2" --max_threads "-1" --print_critical_path "10" --work_dir "work_pnr" --output_dir "outflow" --timing_analysis "on" --load_delay_matrix
	$(EFINITY_HOME)/bin/efx_pnr --circuit "$(TOP)" --family "Trion" --device "T20Q144" --operating_conditions "C3" --route --vdb_file "outflow/$(TOP).vdb" --use_vdb_file "on" --place_file "outflow/$(TOP).place" --route_file "outflow/$(TOP).route" --sdc_file "$(TOP).sdc" --sync_file "outflow/$(TOP).interface.csv" --seed "1" --placer_effort_level "2" --max_threads "-1" --print_critical_path "10" --work_dir "work_pnr" --output_dir "outflow" --timing_analysis "on" --load_delay_matrix
bitstream_flash: place_and_route_flash
	$(EFINITY_HOME)/bin/efx_pgm --source "work_pnr/$(TOP).lbf" --dest "outflow/$(TOP).hex" --device "T20Q144" --family "Trion" --periph "outflow/$(TOP).lpf" --interface_designer_settings "outflow/$(TOP)_or.ini" --enable_external_master_clock "off" --oscillator_clock_divider "DIV8" --active_capture_clk_edge "posedge" --spi_low_power_mode "on" --io_weak_pullup "on" --enable_roms "smart" --mode "active" --width "1" --release_tri_then_reset "on"
configure_efinix_flash: outflow/$(TOP).bit
	openFPGALoader -b trion_t120_bga576  outflow/$(TOP).bit
clean_efinix_flash:
	rm -rf work_pnr work_pt work_syn outflow $(TOP).peri.xml

clean: clean_efinix_flash  clean_efinix clean_gowin
	rm -rf impl obj_dir *svg a.out *.vcd *.json *.bit build


########################################################
##                      GOWIN                         ##
##           
########################################################


#  GOWIN TANG NANO
del_tcl_script:
#   GOWIN TANG NANO 20K
	rm -rf $(TCL_SCRIPT)
$(TCL_SCRIPT):del_tcl_script
	@echo "# Script TCL generado automáticamente desde Makefile" > $@
	@echo "# Fecha: $$(date)" >> $@
	@echo "" >> $@
	@echo "# Configurar dispositivo" >> $@
	@echo "set_device -name $(FAMILY) $(DEVICE)" >> $@
	@echo "" >> $@


ifeq ($(GOWIN_BOARD),nano_20k)
	@echo "add_file sipeed_tang_nano_20k.cst" >> $@
	@echo "add_file sipeed_tang_nano_20k.sdc" >> $@
else ifeq ($(GOWIN_BOARD),primer_25k)
	@echo "add_file sipeed_tang_primer_25k.cst" >> $@
	@echo "add_file sipeed_tang_primer_25k.sdc" >> $@
else
    $(error GOWIN_BOARD=$(GOWIN_BOARD) no válido. Usa: nano_20k o primer_25k)
endif

	@echo "# Agregar archivos fuente" >> $@
	@for file in $(COMM_OBJS); do \
		echo "add_file -type verilog $$file" >> $@; \
	done
	@echo "" >> $@
	@echo "# Configurar opciones del proyecto" >> $@

	@echo "set_option -use_mspi_as_gpio 1" >> $@
ifeq ($(GOWIN_BOARD),nano_20k)
	@echo "set_option -use_sspi_as_gpio 1" >> $@
else ifeq ($(GOWIN_BOARD),primer_25k)
	@echo "set_option -use_i2c_as_gpio 1" >> $@
else
    $(error GOWIN_BOARD=$(GOWIN_BOARD) no válido. Usa: nano_20k o primer_25k)
endif

	@echo "set_option -use_ready_as_gpio 1" >> $@
	@echo "set_option -use_done_as_gpio 1" >> $@
ifeq ($(GOWIN_BOARD),primer_25k)
	@echo "set_option -use_cpu_as_gpio 1" >> $@
endif

	@echo "set_option -rw_check_on_ram 1" >> $@
	@echo "run all" >> $@

configure_tang_nano_20k: clean_gowin $(TCL_SCRIPT)
	gw_sh  $(TCL_SCRIPT)
	openFPGALoader --cable ft2232 --bitstream ./impl/pnr/project.fs

clean_gowin:
	rm -rf impl

PRIMER_OPEN_BIN ?= /Work/CAD/gowin-open/bin
PRIMER_YOSYS ?= yosys
PRIMER_NEXTPNR ?= $(PRIMER_OPEN_BIN)/nextpnr-himbaechel
PRIMER_PACK ?= $(PRIMER_OPEN_BIN)/gowin_pack
PRIMER_BUILD_DIR ?= $(BUILD_DIR)/primer25k_open
PRIMER_FTDI_SERIAL ?= 2025030317

.PHONY: build_tang_primer_25k configure_tang_primer_25k

build_tang_primer_25k: $(COMM_OBJS) sipeed_tang_primer_25k.cst sipeed_tang_primer_25k.sdc
	mkdir -p "$(PRIMER_BUILD_DIR)"
	"$(PRIMER_YOSYS)" -Q -T -q -l $(PRIMER_BUILD_DIR)/$(TOP)_synth.log -p 'read_verilog $(COMM_OBJS); synth_gowin -family gw5a -strict-gw5a-dffs -nolutram -top $(TOP) -json $(PRIMER_BUILD_DIR)/$(TOP)_synth.json; check -assert'
	"$(PRIMER_NEXTPNR)" --device GW5A-LV25MG121NC1/I0 --top $(TOP) --json $(PRIMER_BUILD_DIR)/$(TOP)_synth.json --write $(PRIMER_BUILD_DIR)/$(TOP)_pnr.json --sdc sipeed_tang_primer_25k.sdc --freq 50 --vopt cst=sipeed_tang_primer_25k.cst --vopt i2c_as_gpio --vopt sspi_as_gpio --seed 1 --report $(PRIMER_BUILD_DIR)/$(TOP)_report.json --log $(PRIMER_BUILD_DIR)/$(TOP)_pnr.log
	"$(PRIMER_PACK)" -d GW5A-25A --cpu_as_gpio --i2c_as_gpio --sspi_as_gpio --mspi_as_gpio --ready_as_gpio --done_as_gpio -o $(PRIMER_BUILD_DIR)/$(TOP).fs $(PRIMER_BUILD_DIR)/$(TOP)_pnr.json

configure_tang_primer_25k: build_tang_primer_25k
	openFPGALoader --board tangprimer25k --ftdi-serial "$(PRIMER_FTDI_SERIAL)" --bitstream $(PRIMER_BUILD_DIR)/$(TOP).fs

EQ144_OPEN_BIN ?= $(PRIMER_OPEN_BIN)
NANO9K_OPEN_BIN ?= /Work/CAD/oss-cad-suite/bin
NANO9K_YOSYS ?= $(NANO9K_OPEN_BIN)/yosys
NANO9K_NEXTPNR ?= $(NANO9K_OPEN_BIN)/nextpnr-himbaechel
NANO9K_PACK ?= $(NANO9K_OPEN_BIN)/gowin_pack
NANO9K_BUILD_DIR ?= $(BUILD_DIR)/nano9k_ps2
NANO9K_TOP = soc_ps2_tang_nano_9k
NANO9K_DEVICE = GW1NR-LV9QN88PC6/I5
NANO9K_FAMILY = GW1N-9C
NANO9K_CST = ps2_tang_nano_9k.cst
NANO9K_SOURCES = $(abspath $(COMM_OBJS) $(NANO9K_TOP).v)
NANO9K_FW_DIR = $(abspath $(NANO9K_BUILD_DIR)/firmware)

.PHONY: build_tang_nano_9k_ps2 configure_tang_nano_9k_ps2

build_tang_nano_9k_ps2: $(COMM_OBJS) $(NANO9K_TOP).v $(NANO9K_CST)
	mkdir -p "$(NANO9K_BUILD_DIR)"
	$(MAKE) -C ../firmware/c ps2_firmware PS2_BUILD_DIR="$(NANO9K_FW_DIR)"
	cp firmware.hex "$(NANO9K_BUILD_DIR)/firmware.hex"
	@for file in $(LED_PANEL_MEM_FILES); do cp "$(LED_PANEL_DIR)/$$file" "$(NANO9K_BUILD_DIR)/$$file"; done
	cd "$(NANO9K_BUILD_DIR)" && "$(NANO9K_YOSYS)" -Q -T -q -l $(NANO9K_TOP)_synth.log -p 'read_verilog $(NANO9K_SOURCES); synth_gowin -top $(NANO9K_TOP) -json $(NANO9K_TOP)_synth.json; check -assert'
	"$(NANO9K_NEXTPNR)" --device $(NANO9K_DEVICE) --top $(NANO9K_TOP) --json $(NANO9K_BUILD_DIR)/$(NANO9K_TOP)_synth.json --write $(NANO9K_BUILD_DIR)/$(NANO9K_TOP)_pnr.json --freq 27 --vopt family=$(NANO9K_FAMILY) --vopt cst=$(NANO9K_CST) --seed 1 --report $(NANO9K_BUILD_DIR)/$(NANO9K_TOP)_report.json --log $(NANO9K_BUILD_DIR)/$(NANO9K_TOP)_pnr.log
	"$(NANO9K_PACK)" -d $(NANO9K_FAMILY) -o $(NANO9K_BUILD_DIR)/$(NANO9K_TOP).fs $(NANO9K_BUILD_DIR)/$(NANO9K_TOP)_pnr.json

configure_tang_nano_9k_ps2: build_tang_nano_9k_ps2

	openFPGALoader --board tangnano9k --write-sram --bitstream $(NANO9K_BUILD_DIR)/$(NANO9K_TOP).fs

EQ144_YOSYS ?= yosys
EQ144_NEXTPNR ?= $(EQ144_OPEN_BIN)/nextpnr-himbaechel
EQ144_PACK ?= $(EQ144_OPEN_BIN)/gowin_pack
EQ144_BUILD_DIR ?= $(BUILD_DIR)/gw2ar_eq144_open
EQ144_FTDI_SERIAL ?=
EQ144_JTAG_FREQ ?= 1000000

.PHONY: build_gw2ar_eq144 configure_gw2ar_eq144

build_gw2ar_eq144: $(COMM_OBJS) firmware.hex gw2ar_eq144.cst gw2ar_eq144.sdc
	mkdir -p "$(EQ144_BUILD_DIR)"
	"$(EQ144_YOSYS)" -Q -T -q -l $(EQ144_BUILD_DIR)/$(TOP)_synth.log -p 'read_verilog $(COMM_OBJS); synth_gowin -family gw2a -top $(TOP) -json $(EQ144_BUILD_DIR)/$(TOP)_synth.json; check -assert'
	"$(EQ144_NEXTPNR)" --device GW2AR-LV18EQ144PC8/I7 --top $(TOP) --json $(EQ144_BUILD_DIR)/$(TOP)_synth.json --write $(EQ144_BUILD_DIR)/$(TOP)_pnr.json --sdc gw2ar_eq144.sdc --freq 25 --vopt family=GW2A-18C --vopt cst=gw2ar_eq144.cst --seed 1 --report $(EQ144_BUILD_DIR)/$(TOP)_report.json --log $(EQ144_BUILD_DIR)/$(TOP)_pnr.log
	"$(EQ144_PACK)" -d GW2A-18C -o $(EQ144_BUILD_DIR)/$(TOP).fs $(EQ144_BUILD_DIR)/$(TOP)_pnr.json

configure_gw2ar_eq144: build_gw2ar_eq144
	openFPGALoader --cable ft232RL --pins TXD:CTS:DTR:RXD --freq $(EQ144_JTAG_FREQ) $(if $(strip $(EQ144_FTDI_SERIAL)),--ftdi-serial "$(EQ144_FTDI_SERIAL)") --write-sram --bitstream $(EQ144_BUILD_DIR)/$(TOP).fs





########################################################
##                      ALTERA                         ##
##           
########################################################
#export PATH=$PATH:/home/carlos/altera_lite/25.1std/quartus/bin/
top        := SOC
B          := build
Q          := /home/carlos/altera_lite/25.1std/quartus/bin
PINS_FILE  := altera.tcl
CONF_DEV   := EPCS16
FLASH_LOADER := EP4CE10
INDEX_DEV  := 1


syn_altera: $(top).qpf
	$Q/quartus_sh --flow compile $(top).qpf

$(top).qpf: $(PINS_FILE) $(OBJS)
	@printf '%s\n' \
	    'package require ::quartus::project' \
	    'project_new -overwrite $(top)' \
	    'set_global_assignment -name FAMILY {Cyclone IV E}' \
	    'set_global_assignment -name DEVICE EP4CE10E22C8' \
	    'set_global_assignment -name TOP_LEVEL_ENTITY $(top)' \
	    'set_global_assignment -name PROJECT_OUTPUT_DIRECTORY $(B)' \
	    'set_global_assignment -name VERILOG_INPUT_VERSION VERILOG_2001' \
	    $(foreach f,$(OBJS),'set_global_assignment -name VERILOG_FILE $(f)') \
	    'source $(PINS_FILE)' \
	    'export_assignments' \
	    'project_close' \
	    > .init.tcl
	$Q/quartus_sh -t .init.tcl
	@rm -f .init.tcl

configure_altera:
	$Q/quartus_pgm -m JTAG -o "p;$B/$(top).sof@$(INDEX_DEV)"

clean_altera:
	rm -rf db incremental_db $(B) *.qpf *.qsf *.pin *.smsg *.done .init.tcl



#Install netlistsvg for svg generation



#export PATH=$PATH:/Work/CAD/IDE/bin/
#export QT_QPA_PLATFORM_PLUGIN_PATH=/Work/CAD/IDE/Programmer/bin/PyQt5/qt-plugins
#export QT_QPA_PLATFORM=xcb
#export QT_XCB_GL_INTEGRATION=none

.PHONY: led_panel_assets

led_panel_assets: $(LED_PANEL_MEM_FILES)

$(LED_PANEL_MEM_FILES): %: $(LED_PANEL_DIR)/%
	cp "$<" "$@"

sim_quark sim_irq sim_quark_flash sim_post_syn_quark sim_post_syn_quark_efx svg svg_flash configure_icebreaker: | led_panel_assets
$(TARGET).json $(TARGET)_i5.json $(TARGET)_sugar.json $(TARGET)_i9.json: | led_panel_assets
build_tang_primer_25k build_gw2ar_eq144 $(TCL_SCRIPT) $(top).qpf create_files create_files_flash: | led_panel_assets
