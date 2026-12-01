module phy_ctrl_outputs (
    input CLK_BYTE,
    input RST_CTRL,
    input [1:0] LP_DAT_MODE_D,
    input [1:0] LP_CLK_MODE_D,
    input [1:0] LP_CLK_PN_D,
    input HS_EN_D,
    input CLK_EN_D,
    input CLK_TOGGLE_D,
    output reg [1:0] LP_DAT_MODE,
    output reg [1:0] LP_CLK_MODE,
    output reg [1:0] LP_CLK_PN,
    output reg HS_EN,
    output reg CLK_EN,
    output reg CLK_TOGGLE
);
  always @(negedge CLK_BYTE) begin
    if (RST_CTRL) begin
      LP_DAT_MODE <= 2'd0;
      LP_CLK_MODE <= 2'd0;
      LP_CLK_PN <= 2'b11;
      HS_EN <= 1'b0;
      CLK_EN <= 1'b0;
      CLK_TOGGLE <= 1'b0;
    end else begin
      LP_DAT_MODE <= LP_DAT_MODE_D;
      LP_CLK_MODE <= LP_CLK_MODE_D;
      LP_CLK_PN <= LP_CLK_PN_D;
      HS_EN <= HS_EN_D;
      CLK_EN <= CLK_EN_D;
      CLK_TOGGLE <= CLK_TOGGLE_D;
    end
  end
endmodule
