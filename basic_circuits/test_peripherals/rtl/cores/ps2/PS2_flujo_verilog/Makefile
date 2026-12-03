#============================================================================
# Makefile : PS2_FLUJO (recepcion PS/2 -> identificacion -> botones NES)
#
#   make sim    -> compila y simula PS2_FLUJO con su testbench (iverilog + vvp)
#   make wave   -> abre las ondas en gtkwave
#   make synth  -> sintetiza, place&route y genera bitstream (.fs) Gowin
#   make load   -> carga el bitstream a la placa (SRAM) con openFPGALoader
#   make flash  -> graba el bitstream en la flash de la placa
#
# PS2_FLUJO tiene puertos genericos (clk, rst, data_ps2, clk_ps2, out_RX) que
# no mapean a pines fisicos. Para cargarlo a la Tang Nano 9K se sintetiza el
# wrapper top_ps2_leds, que conecta el flujo al reloj de 27 MHz, al boton de
# reset, a las lineas PS/2 y muestra out_RX en los LEDs de la placa.
#
# Requiere la OSS CAD Suite:  source digital-logic-design activate
#============================================================================
TOP    = PS2_FLUJO

RX_DIR  = ../Recepcion_verilog
ID_DIR  = ../IdentificarTrama_verilog
NES_DIR = ../salida_nes_verilog
FPGA_DIR = ../fpga_leds_verilog

# Fuentes del flujo PS/2 (modulos reutilizados de otras carpetas)
SRCS = $(TOP).v controlPS2_FLUJO.v datapathPS2_FLUJO.v \
       $(RX_DIR)/RX_PS2.v $(RX_DIR)/controlRX_PS2.v $(RX_DIR)/datapathRX_PS2.v \
       $(ID_DIR)/ID_trama.v $(NES_DIR)/salida_nes.v

# Fuentes y restricciones para la FPGA (wrapper cargable a la placa)
FPGA_TOP  = top_ps2_leds
DEVICE    = GW1NR-LV9QN88PC6/I5
FAMILY    = GW1N-9C
CST       = $(FPGA_DIR)/tangnano9k.cst
FPGA_SRCS = $(FPGA_DIR)/top_ps2_leds.v $(FPGA_DIR)/leds_ctrl.v $(SRCS)

.PHONY: sim wave synth load flash clean

#--------------------------- Simulacion ------------------------------------
sim:
	iverilog -g2012 -s $(TOP)_TB -o a.out $(TOP)_TB.v $(SRCS)
	vvp a.out

wave:
	gtkwave $(TOP)_TB.vcd &

#--------------------------- Sintesis Gowin (flujo himbaechel) -------------
# OSS CAD Suite reciente usa nextpnr-himbaechel con backend Gowin
# (ya no existe nextpnr-gowin). El CST se pasa a nextpnr via --vopt cst=...
synth: $(FPGA_TOP).fs

$(FPGA_TOP).json: $(FPGA_SRCS) Makefile
	yosys -p "read_verilog $(FPGA_SRCS); synth_gowin -top $(FPGA_TOP) -json $@"

$(FPGA_TOP)_pnr.json: $(FPGA_TOP).json $(CST)
	nextpnr-himbaechel --json $(FPGA_TOP).json --write $@ \
		--device $(DEVICE) --freq 27 --vopt family=$(FAMILY) --vopt cst=$(CST)

$(FPGA_TOP).fs: $(FPGA_TOP)_pnr.json
	gowin_pack -d $(FAMILY) -o $@ $(FPGA_TOP)_pnr.json

#--------------------------- Carga a la placa ------------------------------
load: $(FPGA_TOP).fs
	openFPGALoader -b tangnano9k $(FPGA_TOP).fs

flash: $(FPGA_TOP).fs
	openFPGALoader -b tangnano9k -f $(FPGA_TOP).fs

clean:
	rm -f a.out *.vcd *.json *.fs
