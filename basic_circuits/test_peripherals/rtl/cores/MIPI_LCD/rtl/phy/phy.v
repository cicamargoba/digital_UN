// Conexiones internas del PHY. RESET reinicia la PLL; RST_BYTE es externo.
module phy #(
    parameter integer STATIC_DELAY_TAPS = 32
) (
    input CLK_REF, RESET, RST_BYTE,
    input HS_REQ, CLK_REQ, PREPARE_CLK,
    input [1:0] LP_P, LP_N,
    input [7:0] HS_BYTE0, HS_BYTE1,
    output CLK_BYTE, LOCK, READY,
    output LP_D0_P, LP_D0_N, LP_D1_P, LP_D1_N, LP_CLK_P, LP_CLK_N,
    output HS_D0_P, HS_D0_N, HS_D1_P, HS_D1_N,
    output HS_CLK_P, HS_CLK_N,
    output LOCK_RAW,
    (* keep *) output ISO,
    // Concesión de arranque en LP, estable antes de ↓. El PHY sigue
    // controlando los OEN; el override solo se aplica en modo SYMBOL.
    input PRE_LP_ACTIVE,
    input [5:0] PRE_LP_PN,
    output LP_DRIVEN
);
  wire CLK_HS;
  wire HS_D0, HS_D1, HS_CLK;
  wire HS_EN, CLK_EN, CLK_TOGGLE;
  wire [1:0] LP_DAT_MODE, LP_CLK_MODE, LP_CLK_PN, SER_MODE;
  reg PRE_LP_Q;
  reg [5:0] PRE_PN_Q;
  wire SYMBOL_MODE = LP_DAT_MODE == 2'b01 && LP_CLK_MODE == 2'b01;
  wire [5:0] PAD_LP_PN = PRE_LP_Q && SYMBOL_MODE ? PRE_PN_Q :
      {LP_CLK_PN, LP_P[1], LP_N[1], LP_P[0], LP_N[0]};
  assign LP_DRIVEN = !ISO && SYMBOL_MODE && !HS_EN && !CLK_EN &&
                     PAD_LP_PN == 6'b11_11_11;

  always @(negedge CLK_BYTE) begin
    PRE_LP_Q <= !RST_BYTE && PRE_LP_ACTIVE;
    PRE_PN_Q <= PRE_LP_PN;
  end
  clock_gen clocks (
      .CLK_REF(CLK_REF), .RESET(RESET), .CLK_BYTE(CLK_BYTE), .CLK_HS(CLK_HS),
      .LOCK_RAW(LOCK_RAW)
  );
  phy_ctrl_gowin control (
      .CLK_BYTE(CLK_BYTE), .RST_BYTE(RST_BYTE), .LOCK_RAW(LOCK_RAW),
      .HS_REQ(HS_REQ), .CLK_REQ(CLK_REQ), .PREPARE_CLK(PREPARE_CLK),
      .LOCK(LOCK), .READY(READY), .ISO(ISO),
      .LP_DAT_MODE(LP_DAT_MODE), .LP_CLK_MODE(LP_CLK_MODE), .LP_CLK_PN(LP_CLK_PN),
      .HS_EN(HS_EN), .CLK_EN(CLK_EN), .CLK_TOGGLE(CLK_TOGGLE), .SER_MODE(SER_MODE)
  );
  hs_serializer d0 (
      .CLK_BYTE(CLK_BYTE), .CLK_HS(CLK_HS), .RST_BYTE(RST_BYTE), .ISO(ISO),
      .SER_MODE(SER_MODE), .HS_BYTE(HS_BYTE0), .HS_D(HS_D0)
  );
  hs_serializer d1 (
      .CLK_BYTE(CLK_BYTE), .CLK_HS(CLK_HS), .RST_BYTE(RST_BYTE), .ISO(ISO),
      .SER_MODE(SER_MODE), .HS_BYTE(HS_BYTE1), .HS_D(HS_D1)
  );
  clock_ddr #(.STATIC_DELAY_TAPS(STATIC_DELAY_TAPS)) forwarded (
      .CLK_HS(CLK_HS), .ISO(ISO), .CLK_TOGGLE(CLK_TOGGLE), .HS_CLK(HS_CLK)
  );
  dphy_pads pads (
      .LP_P({PAD_LP_PN[5], PAD_LP_PN[3], PAD_LP_PN[1]}),
      .LP_N({PAD_LP_PN[4], PAD_LP_PN[2], PAD_LP_PN[0]}),
      .HS_D0(HS_D0), .HS_D1(HS_D1), .HS_CLK(HS_CLK),
      .LP_DAT_MODE(LP_DAT_MODE), .LP_CLK_MODE(LP_CLK_MODE),
      .HS_EN(HS_EN), .CLK_EN(CLK_EN), .ISO(ISO),
      .LP_D0_P(LP_D0_P), .LP_D0_N(LP_D0_N), .LP_D1_P(LP_D1_P), .LP_D1_N(LP_D1_N),
      .LP_CLK_P(LP_CLK_P), .LP_CLK_N(LP_CLK_N),
      .HS_D0_P(HS_D0_P), .HS_D0_N(HS_D0_N), .HS_D1_P(HS_D1_P), .HS_D1_N(HS_D1_N),
      .HS_CLK_P(HS_CLK_P), .HS_CLK_N(HS_CLK_N)
  );
endmodule
