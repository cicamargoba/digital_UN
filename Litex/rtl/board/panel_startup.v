// Prearranque del LCD. PANEL_CTRL es el pulso de arranque activo alto;
// el TOP lo conecta al pin 26. No presupone la función en el LCD.
module panel_startup #(
    parameter integer INITIAL_TICKS = 15_474_682, // 281,358 ms a 55 MHz
    parameter integer FINAL_TICKS = 5_500_000     // 100 ms a 55 MHz
) (
    input CLK_REF, CLK_BYTE, CUT,
    input LP_DRIVEN, READY, LOCK,
    output reg [5:0] PRE_LP_PN, // {CLK_PN, D1_PN, D0_PN}, P primero en cada par
    output reg PRE_LP_ACTIVE, INIT_ENABLE,
    output reg PANEL_CTRL
);
  localparam [2:0] WAIT_LP = 0, INITIAL_IDLE = 1, EARLY_LP = 2, GUARD = 3,
                   WAIT_RECOVERY = 4, PREAMBLE = 5, FINAL_IDLE = 6, HANDOFF = 7;
  localparam [1:0] WAIT_REQUEST = 0, PULSE = 1, RECOVER = 2, RELEASED = 3;

  wire RST_REF;
  reg [2:0] BYTE_STATE, SYMBOL_INDEX;
  reg [23:0] BYTE_LEFT;
  reg [1:0] REF_STATE;
  reg [12:0] REF_LEFT;
  reg PULSE_REQ, PRE_LP_REQ;
  reg INIT_GRANT;
  (* async_reg = "true" *) reg [1:0] PULSE_SYNC, PRE_LP_SYNC;

  phy_supervisor_reset_sync ref_reset (
      .CLK(CLK_REF), .RESET_IN(CUT), .RESET_OUT(RST_REF)
  );

  // CUT se afirma sin relojes. El supervisor y el PHY Gowin lo liberan
  // después del rearme de byte en ↓, antes del siguiente ↑ de esta FSM.
  always @(posedge CLK_BYTE or posedge CUT) begin
    if (CUT) PRE_LP_SYNC <= 0;
    else PRE_LP_SYNC <= {PRE_LP_SYNC[0], PRE_LP_REQ};
  end

  always @(posedge CLK_REF or posedge RST_REF) begin
    if (RST_REF) PULSE_SYNC <= 0;
    else PULSE_SYNC <= {PULSE_SYNC[0], PULSE_REQ};
  end

  function [5:0] symbol_ticks(input [2:0] index);
    case (index)
      0, 2, 4: symbol_ticks = 6;
      1:       symbol_ticks = 5;
      3:       symbol_ticks = 33;
      default: symbol_ticks = 1;
    endcase
  endfunction

  reg [2:0] NEXT_BYTE_STATE;
  reg [1:0] NEXT_REF_STATE;
  always_comb begin
    NEXT_BYTE_STATE = BYTE_STATE;
    if (BYTE_LEFT == 0) begin
      case (BYTE_STATE)
        WAIT_LP: if (LP_DRIVEN) NEXT_BYTE_STATE = INITIAL_IDLE;
        INITIAL_IDLE: if (READY && LOCK) NEXT_BYTE_STATE = EARLY_LP;
        EARLY_LP: NEXT_BYTE_STATE = GUARD;
        GUARD: NEXT_BYTE_STATE = WAIT_RECOVERY;
        WAIT_RECOVERY: if (PRE_LP_SYNC[1] && READY && LOCK) NEXT_BYTE_STATE = PREAMBLE;
        PREAMBLE: if (SYMBOL_INDEX == 4) NEXT_BYTE_STATE = FINAL_IDLE;
        FINAL_IDLE: if (READY && LOCK) NEXT_BYTE_STATE = HANDOFF;
        HANDOFF: NEXT_BYTE_STATE = HANDOFF;
        default: NEXT_BYTE_STATE = WAIT_LP;
      endcase
    end
  end
  always @(posedge CLK_BYTE or posedge CUT) begin
    if (CUT) BYTE_STATE <= WAIT_LP;
    else BYTE_STATE <= NEXT_BYTE_STATE;
  end
  always @(posedge CLK_BYTE or posedge CUT) begin
    if (CUT) begin
      SYMBOL_INDEX <= 0;
      BYTE_LEFT <= 0;
    end else if (BYTE_LEFT != 0) BYTE_LEFT <= BYTE_LEFT - 1'b1;
    else begin
      case (BYTE_STATE)
        WAIT_LP: if (LP_DRIVEN) BYTE_LEFT <= INITIAL_TICKS - 2;
        INITIAL_IDLE: if (READY && LOCK) BYTE_LEFT <= 24'd420;
        EARLY_LP: BYTE_LEFT <= 24'd20280;
        WAIT_RECOVERY: if (PRE_LP_SYNC[1] && READY && LOCK) begin
          SYMBOL_INDEX <= 0;
          BYTE_LEFT <= symbol_ticks(0) - 1'b1;
        end
        PREAMBLE: begin
          if (SYMBOL_INDEX == 4) BYTE_LEFT <= FINAL_TICKS - 1;
          else begin
            SYMBOL_INDEX <= SYMBOL_INDEX + 1'b1;
            BYTE_LEFT <= symbol_ticks(SYMBOL_INDEX + 1'b1) - 1'b1;
          end
        end
        default: begin end
      endcase
    end
  end
  always @(negedge CLK_BYTE) INIT_GRANT <= BYTE_STATE == HANDOFF;
  always_comb begin
    case (BYTE_STATE)
      WAIT_LP: begin
        PRE_LP_ACTIVE = !CUT;
        INIT_ENABLE = 1'b0;
        PRE_LP_PN = 6'b11_11_11;
        PULSE_REQ = 1'b0;
      end
      INITIAL_IDLE: begin
        PRE_LP_ACTIVE = !CUT;
        INIT_ENABLE = 1'b0;
        PRE_LP_PN = 6'b11_11_11;
        PULSE_REQ = 1'b0;
      end
      EARLY_LP: begin
        PRE_LP_ACTIVE = !CUT;
        INIT_ENABLE = 1'b0;
        PRE_LP_PN = 6'b01_01_01;
        PULSE_REQ = 1'b0;
      end
      GUARD: begin
        PRE_LP_ACTIVE = !CUT;
        INIT_ENABLE = 1'b0;
        PRE_LP_PN = 6'b11_11_11;
        PULSE_REQ = 1'b0;
      end
      WAIT_RECOVERY: begin
        PRE_LP_ACTIVE = !CUT;
        INIT_ENABLE = 1'b0;
        PRE_LP_PN = 6'b11_11_11;
        PULSE_REQ = !CUT;
      end
      PREAMBLE: begin
        PRE_LP_ACTIVE = !CUT;
        INIT_ENABLE = 1'b0;
        PRE_LP_PN = (SYMBOL_INDEX == 0 || SYMBOL_INDEX == 4) ? 6'b11_11_10 : SYMBOL_INDEX == 2 ? 6'b11_11_01 : 6'b11_11_00;
        PULSE_REQ = !CUT;
      end
      FINAL_IDLE: begin
        PRE_LP_ACTIVE = !CUT;
        INIT_ENABLE = 1'b0;
        PRE_LP_PN = 6'b11_11_11;
        PULSE_REQ = !CUT;
      end
      HANDOFF: begin
        PRE_LP_ACTIVE = 1'b0;
        INIT_ENABLE = !CUT && INIT_GRANT;
        PRE_LP_PN = 6'b11_11_11;
        PULSE_REQ = !CUT;
      end
      default: begin
        PRE_LP_ACTIVE = !CUT;
        INIT_ENABLE = 1'b0;
        PRE_LP_PN = 6'b11_11_11;
        PULSE_REQ = 1'b0;
      end
    endcase
  end
  always_comb begin
    NEXT_REF_STATE = REF_STATE;
    if (REF_LEFT == 0) begin
      case (REF_STATE)
        WAIT_REQUEST: if (PULSE_SYNC[1]) NEXT_REF_STATE = PULSE;
        PULSE: NEXT_REF_STATE = RECOVER;
        RECOVER: NEXT_REF_STATE = RELEASED;
        RELEASED: NEXT_REF_STATE = RELEASED;
        default: NEXT_REF_STATE = WAIT_REQUEST;
      endcase
    end
  end
  always @(posedge CLK_REF or posedge RST_REF) begin
    if (RST_REF) REF_STATE <= WAIT_REQUEST;
    else REF_STATE <= NEXT_REF_STATE;
  end
  always @(posedge CLK_REF or posedge RST_REF) begin
    if (RST_REF) REF_LEFT <= 0;
    else if (REF_LEFT != 0) REF_LEFT <= REF_LEFT - 1'b1;
    else begin
      case (REF_STATE)
        WAIT_REQUEST: if (PULSE_SYNC[1]) REF_LEFT <= 13'd7999;
        PULSE: REF_LEFT <= 13'd8011;
        default: begin end
      endcase
    end
  end
  always_comb begin
    case (REF_STATE)
      WAIT_REQUEST: begin
        PANEL_CTRL = 1'b0;
        PRE_LP_REQ = 1'b0;
      end
      PULSE: begin
        PANEL_CTRL = !RST_REF;
        PRE_LP_REQ = 1'b0;
      end
      RECOVER: begin
        PANEL_CTRL = 1'b0;
        PRE_LP_REQ = 1'b0;
      end
      RELEASED: begin
        PANEL_CTRL = 1'b0;
        PRE_LP_REQ = !RST_REF;
      end
      default: begin
        PANEL_CTRL = 1'b0;
        PRE_LP_REQ = 1'b0;
      end
    endcase
  end

`ifndef SYNTHESIS
  initial if (INITIAL_TICKS < 2 || INITIAL_TICKS > 16_777_216 ||
              FINAL_TICKS < 1 || FINAL_TICKS > 16_777_216)
    $fatal(1, "PANEL_STARTUP: las esperas deben caber en el contador de byte");
`endif
endmodule
