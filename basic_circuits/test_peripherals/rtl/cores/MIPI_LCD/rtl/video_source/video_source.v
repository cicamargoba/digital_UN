// Fuente de payload RGB888 en CLK_BYTE; no arma paquetes DSI.
module video_source (
    input CLK_BYTE,
    input RST_BYTE,  // Síncrono en ↓ para el datapath; común con los vecinos.
    input INIT_DONE,
    input VID_RD,

    output VID_REQ,
    output VID_LINE_RDY,
    output [15:0] VID_WORD
);
  wire ADV, AT_START;
  wire [10:0] ADDR;
  wire [1:0] RGB_PHASE;

  video_timing timing (
      .RST_BYTE(RST_BYTE), .INIT_DONE(INIT_DONE), .AT_START(AT_START), .VID_RD(VID_RD),
      .VID_REQ(VID_REQ), .VID_LINE_RDY(VID_LINE_RDY), .ADV(ADV)
  );

  v_count count (
      .CLK_BYTE(CLK_BYTE), .RST_BYTE(RST_BYTE), .ADV(ADV),
      .ADDR(ADDR), .RGB_PHASE(RGB_PHASE), .AT_START(AT_START)
  );

  reg [9:0] X;
  reg [9:0] Y;
  reg [2:0] Y_REPEAT;
  reg [14:0] ROW_BASE;
  wire [9:0] X1 = X + 10'd1;
  wire [14:0] ROM_ADDR0 = ROW_BASE + X / 10'd5;
  wire [14:0] ROM_ADDR1 = ROW_BASE + X1 / 10'd5;
  wire [15:0] PIXEL0;
  wire [15:0] PIXEL1;
  wire [7:0] R0 = {PIXEL0[15:11], PIXEL0[15:13]};
  wire [7:0] G0 = {PIXEL0[10:5], PIXEL0[10:9]};
  wire [7:0] B0 = {PIXEL0[4:0], PIXEL0[4:2]};
  wire [7:0] R1 = {PIXEL1[15:11], PIXEL1[15:13]};
  wire [7:0] G1 = {PIXEL1[10:5], PIXEL1[10:9]};
  wire [7:0] B1 = {PIXEL1[4:0], PIXEL1[4:2]};

  image_rom image (
      .CLK_BYTE(CLK_BYTE), .ADDR0(ROM_ADDR0), .ADDR1(ROM_ADDR1),
      .PIXEL0(PIXEL0), .PIXEL1(PIXEL1)
  );

  assign VID_WORD = RGB_PHASE == 2'd0 ? {G0, R0} :
                    RGB_PHASE == 2'd1 ? {R1, B0} : {B1, G1};

  always @(negedge CLK_BYTE) begin
    if (RST_BYTE) begin
      X <= 10'd0;
      Y <= 10'd0;
      Y_REPEAT <= 3'd0;
      ROW_BASE <= 15'd0;
    end else if (ADV) begin
      if (ADDR == 11'd1079) begin
        X <= 10'd0;
        if (Y == 10'd719) begin
          Y <= 10'd0;
          Y_REPEAT <= 3'd0;
          ROW_BASE <= 15'd0;
        end else begin
          Y <= Y + 10'd1;
          if (Y_REPEAT == 3'd4) begin
            Y_REPEAT <= 3'd0;
            ROW_BASE <= ROW_BASE + 15'd144;
          end else Y_REPEAT <= Y_REPEAT + 3'd1;
        end
      end else if (RGB_PHASE == 2'd2) X <= X + 10'd2;
    end
  end
endmodule
