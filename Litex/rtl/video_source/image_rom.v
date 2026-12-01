module image_rom #(
    parameter INIT_FILE = "rtl/video_source/tux_144_rgb565.hex"
) (
    input CLK_BYTE,
    input [14:0] ADDR0,
    input [14:0] ADDR1,
    output reg [15:0] PIXEL0,
    output reg [15:0] PIXEL1
);
  (* ram_style = "block" *) reg [15:0] MEM [0:20735];
  initial $readmemh(INIT_FILE, MEM);
  always @(posedge CLK_BYTE) begin
    PIXEL0 <= MEM[ADDR0];
    PIXEL1 <= MEM[ADDR1];
  end
endmodule
