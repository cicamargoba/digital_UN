`timescale 1ns / 1ps
module SOC #(
    parameter UART_CLK_FREQ = 27000000
) (
    input        clk,    // system clock 
    input        resetn, // reset button
    output wire  LEDS,   // system LEDs
    input        RXD,    // UART receive
    output       TXD,     // UART transmit
    input        interrupt_request,
    output       LP_CLK,
    output       LATCH,
    output       NOE,
    output [4:0] ROW,
    output [2:0] RGB0,
    output [2:0] RGB1,
    input        data_ps2,
    input        clk_ps2
);

   wire [31:0] mem_addr;
   reg  [31:0] mem_rdata;
   wire mem_rstrb;
   wire [31:0] mem_wdata;
   wire [3:0]  mem_wmask;
   wire ps2_interrupt_request;
   wire cpu_interrupt_request;

   assign cpu_interrupt_request = interrupt_request | ps2_interrupt_request;

  // ============== Chip_Select (Addres decoder) ======================== 
  // se hace con los 8 bits mas significativos de mem_addr
  // Se asigna el rango de la memoria de programa 0x00000000 - 0x003FFFFF
  // ====================================================================
  reg [9:0]cs;  // CHIP-SELECT

   FemtoRV32 CPU(
      .clk(clk),
      .reset(resetn),
      .mem_addr(mem_addr),
      .mem_rdata(mem_rdata),
      .mem_rstrb(mem_rstrb),
      .mem_wdata(mem_wdata),
      .mem_wmask(mem_wmask),
      .mem_rbusy(1'b0),
      .mem_wbusy(1'b0),
      .interrupt_request(cpu_interrupt_request)
   );
   wire [31:0] RAM_rdata;
   wire  wr = |mem_wmask;
   wire  rd = mem_rstrb;

   bram RAM(
      .clk(clk),
      .mem_addr(mem_addr),
      .mem_rdata(RAM_rdata),
      .mem_rstrb(cs[0] & rd),
      .mem_wdata(mem_wdata),
      .mem_wmask({4{cs[0]}}&mem_wmask)
   );

   wire [31:0] uart_dout;
   wire [31:0] test_dout;
   wire [31:0] div_dout;
   wire [31:0] sqrt_dout;
   wire [31:0] bin2bcd_dout;
   wire [31:0] bcd2bin_dout;
   wire [31:0] led_panel_dout;
   wire [31:0] ps2_dout;

  peripheral_uart #(
//     .clk_freq(50000000),  // for primer 25k
//     .clk_freq(33333333),  // for efinix
//     .clk_freq(27000000),  // for nano_20k
     .clk_freq(UART_CLK_FREQ),
//     .clk_freq(12000000),    // for icebreaker
     .baud(57600)            // 57600 for gowin
   ) per_uart(
     .clk(clk),
     .rst(!resetn),
     .d_in(mem_wdata),
     .cs(cs[5]),
     .addr(mem_addr[4:0]),
     .rd(rd),
     .wr(wr),
     .d_out(uart_dout),
     .uart_tx(TXD),
     .uart_rx(RXD),
     .ledout(LEDS)
   );
/*
   peripheral_bin2bcd bin2bcd0 (
      .clk(clk),
      .reset(!resetn),
      .d_in(mem_wdata[15:0]),
      .cs(cs[1]),
      .addr(mem_addr[4:0]), // 4 LSB from j1_io_addr
      .rd(rd),
      .wr(wr),
      .d_out(bin2bcd_dout)
   );

   peripheral_bcd2bin bcd2bin0 (
      .clk(clk),
      .reset(!resetn),
      .d_in(mem_wdata[19:0]),
      .cs(cs[7]),
      .addr(mem_addr[4:0]), // 4 LSB from j1_io_addr
      .rd(rd),
      .wr(wr),
      .d_out(bcd2bin_dout)
   );
*/

// --------------------------------------------------------------#
// --------------------------------------------------------------#
// --------Instanciacion del periferico a probar ----------------#
// --------------------------------------------------------------#
// --------------------------------------------------------------#

/*
   peripheral_test mult1 (
      .clk(clk),
      .reset(!resetn),
      .d_in(mem_wdata[15:0]),
      .cs(cs[3]),
      .addr(mem_addr[4:0]),
      .rd(rd),
      .wr(wr),
      .d_out(test_dout)
   );
*/
   peripheral_led_panel led_panel0 (
      .clk(clk),
      .reset(!resetn),
      .d_in(mem_wdata),
      .cs(cs[8]),
      .addr(mem_addr[4:0]),
      .rd(rd),
      .wr(wr),
      .d_out(led_panel_dout),
      .LP_CLK(LP_CLK),
      .LATCH(LATCH),
      .NOE(NOE),
      .ROW(ROW),
      .RGB0(RGB0),
      .RGB1(RGB1)
   );

   peripheral_ps2 ps2_0 (
      .clk(clk),
      .reset(!resetn),
      .d_in(mem_wdata[15:0]),
      .cs(cs[9]),
      .addr(mem_addr[4:0]),
      .rd(rd),
      .wr(wr),
      .d_out(ps2_dout),
      .data_ps2(data_ps2),
      .clk_ps2(clk_ps2),
      .interrupt_request(ps2_interrupt_request)
   );

  always @*
  begin
      case (mem_addr[31:16])	// direcciones - chip_select
        16'h0040: cs= 10'b0000100000; //uart
        16'h0041: cs= 10'b0000010000; //sqrt
        16'h0042: cs= 10'b0000001000; //mult
        16'h0043: cs= 10'b0000000100; //div
        16'h0044: cs= 10'b0000000010; //bin_to_bcd
        16'h0045: cs= 10'b0001000000; //dpRAM
        16'h0046: cs= 10'b0010000000; //bcd_to_bin
        16'h0047: cs= 10'b0100000000;
        16'h0048: cs= 10'b1000000000;
        16'h0000: cs= 10'b0000000001; //RAM
        default:  cs= 10'b0000000001;
      endcase
  end
  // ============== MUX ========================  // se encarga de lecturas del RV32
  always @*
  begin
      case (cs)
//        7'b1000000: mem_rdata = dpram_dout;
        10'b1000000000: mem_rdata = ps2_dout;
        10'b0100000000: mem_rdata = led_panel_dout;
        10'b0010000000: mem_rdata = bcd2bin_dout;
        10'b0000100000: mem_rdata = uart_dout;
        10'b0000010000: mem_rdata = sqrt_dout;
        10'b0000001000: mem_rdata = test_dout;
        10'b0000000100: mem_rdata = div_dout;
        10'b0000000010: mem_rdata = bin2bcd_dout;
        10'b0000000001: mem_rdata = RAM_rdata;
        default:  mem_rdata = RAM_rdata;
      endcase
  end
 // ============== MUX ========================  // 

`ifdef BENCH
   always @(posedge clk) begin
      if(cs[5] & wr ) begin
	 $write("%c", mem_wdata[7:0] );
	 $fflush(32'h8000_0001);
      end
   end
`endif

endmodule
