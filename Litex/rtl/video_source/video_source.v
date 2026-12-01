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
  reg PREFETCH_STARTED;
  reg PRIMED;

  video_timing timing (
      .RST_BYTE(RST_BYTE), .INIT_DONE(INIT_DONE && PRIMED), .AT_START(AT_START), .VID_RD(VID_RD),
      .VID_REQ(VID_REQ), .VID_LINE_RDY(VID_LINE_RDY), .ADV(ADV)
  );

  v_count count (
      .CLK_BYTE(CLK_BYTE), .RST_BYTE(RST_BYTE), .ADV(ADV),
      .ADDR(ADDR), .RGB_PHASE(RGB_PHASE), .AT_START(AT_START)
  );

  reg [9:0] Y;
  reg [2:0] X_REPEAT;
  reg [2:0] Y_REPEAT;
  reg [14:0] ROW_BASE;
  reg [14:0] ROW_NEXT;
  reg [14:0] COL;
  reg [14:0] COL_NEXT;
  wire LAST_PAIR = ADDR >= 11'd1077;
  wire LAST_LINE = Y == 10'd719;
  wire [14:0] NEXT_LINE_BASE = LAST_LINE ? 15'd0 :
                               Y_REPEAT == 3'd4 ? ROW_NEXT : ROW_BASE;
  reg [14:0] ROM_ADDR0;
  reg [14:0] ROM_ADDR1;
  wire [15:0] FETCH0;
  wire [15:0] FETCH1;
  reg [15:0] PIXEL0;
  reg [15:0] PIXEL1;
  wire [7:0] R0 = {PIXEL0[15:11], PIXEL0[15:13]};
  wire [7:0] G0 = {PIXEL0[10:5], PIXEL0[10:9]};
  wire [7:0] B0 = {PIXEL0[4:0], PIXEL0[4:2]};
  wire [7:0] R1 = {PIXEL1[15:11], PIXEL1[15:13]};
  wire [7:0] G1 = {PIXEL1[10:5], PIXEL1[10:9]};
  wire [7:0] B1 = {PIXEL1[4:0], PIXEL1[4:2]};

  image_rom image (
      .CLK_BYTE(CLK_BYTE), .ADDR0(ROM_ADDR0), .ADDR1(ROM_ADDR1),
      .PIXEL0(FETCH0), .PIXEL1(FETCH1)
  );

  always @(posedge CLK_BYTE) begin
    if (RST_BYTE || !PRIMED) begin
      ROM_ADDR0 <= 15'd0;
      ROM_ADDR1 <= 15'd0;
    end else if (LAST_PAIR) begin
      ROM_ADDR0 <= NEXT_LINE_BASE;
      ROM_ADDR1 <= NEXT_LINE_BASE;
    end else begin
      ROM_ADDR0 <= X_REPEAT >= 3'd3 ? COL_NEXT : COL;
      ROM_ADDR1 <= X_REPEAT >= 3'd2 ? COL_NEXT : COL;
    end
  end

  assign VID_WORD = RGB_PHASE == 2'd0 ? {G0, R0} :
                    RGB_PHASE == 2'd1 ? {R1, B0} : {B1, G1};

  always @(negedge CLK_BYTE) begin
    if (RST_BYTE) begin
      PREFETCH_STARTED <= 1'b0;
      PRIMED <= 1'b0;
      PIXEL0 <= 16'd0;
      PIXEL1 <= 16'd0;
    end else begin
      PREFETCH_STARTED <= 1'b1;
      if ((!PRIMED && PREFETCH_STARTED) || (ADV && RGB_PHASE == 2'd2)) begin
        PRIMED <= 1'b1;
        PIXEL0 <= FETCH0;
        PIXEL1 <= FETCH1;
      end
    end
  end

  always @(negedge CLK_BYTE) begin
    if (RST_BYTE) begin
      X_REPEAT <= 3'd0;
      Y <= 10'd0;
      Y_REPEAT <= 3'd0;
      ROW_BASE <= 15'd0;
      ROW_NEXT <= 15'd144;
      COL <= 15'd0;
      COL_NEXT <= 15'd1;
    end else if (ADV && RGB_PHASE == 2'd2) begin
      if (LAST_PAIR) begin
        X_REPEAT <= 3'd0;
        ROW_BASE <= NEXT_LINE_BASE;
        COL <= NEXT_LINE_BASE;
        COL_NEXT <= NEXT_LINE_BASE + 15'd1;
        if (LAST_LINE) begin
          Y <= 10'd0;
          Y_REPEAT <= 3'd0;
          ROW_NEXT <= 15'd144;
        end else begin
          Y <= Y + 10'd1;
          if (Y_REPEAT == 3'd4) begin
            Y_REPEAT <= 3'd0;
            ROW_NEXT <= ROW_NEXT + 15'd144;
          end else Y_REPEAT <= Y_REPEAT + 3'd1;
        end
      end else if (X_REPEAT >= 3'd3) begin
        X_REPEAT <= X_REPEAT - 3'd3;
        COL <= COL_NEXT;
        COL_NEXT <= COL_NEXT + 15'd1;
      end else X_REPEAT <= X_REPEAT + 3'd2;
    end
  end
endmodule
