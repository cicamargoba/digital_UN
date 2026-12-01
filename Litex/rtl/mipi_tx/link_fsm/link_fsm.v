// Control lógico de un paquete LPDT o una línea HS. No habilita los drivers físicos.
module link_fsm #(
    parameter integer T_LPX = 4,
    parameter integer T_PREP = 3,
    parameter integer T_ZERO = 7,
    parameter integer T_TRAIL = 4,
    parameter integer C_LINE = 1166,
    parameter integer T_CLK_START = 27,
    parameter integer V_FRONT_PORCH = 15
) (
    input CLK_BYTE,
    input RST_BYTE,  // Síncrono activo en 1: cubrir un ↑ y el ↓ siguiente.
    input INIT_REQ,
    input VID_REQ,
    input VID_LINE_RDY,
    input READY,
    input LOCK,
    input LP_DONE,
    input PK_DONE,

    output reg INIT_READY,
    output reg INIT_DONE_TX,
    output reg LP_START,
    output reg PK_START,
    output reg HS_REQ,
    output reg CLK_REQ,
    output reg [1:0] SEL_OUT,
    output reg [1:0] LP_FORCE,
    output reg SOT_EN,
    output [1:0] BURST_KIND
);
  localparam [1:0] REPOSO = 2'b00, LPDT = 2'b01, FORZADO = 2'b10, HS = 2'b11;

  localparam [3:0] LINE_WAIT = 4'd0, LP_BEGIN = 4'd1, LP_RUN = 4'd2, LP_ACK = 4'd3,
                   LP01 = 4'd4, LP00_PREP = 4'd5, LP00_ZERO = 4'd6, SOT = 4'd7,
                   DATA0 = 4'd8, DATA = 4'd9, EOT = 4'd10, LP11 = 4'd11, CLK_PRE = 4'd12;

  localparam integer N_DRAIN = 1;  // Última palabra registrada en PHY_IF.
  localparam integer N_EOT = N_DRAIN + T_TRAIL;
  localparam integer ACTIVE_WORDS = 39 + 1083 + 2;  // Prefijo, RGB con CRC y EoTp.
  localparam integer BLANK_WORDS = 6;
  localparam integer SOT_DATA_DRAIN = 1 + ACTIVE_WORDS + N_DRAIN;
  // La preparación inicial queda fuera del periodo LP01→LP01.
  // La suma ancha permite detectar un presupuesto inviable antes de recortar.
  localparam [34:0] C_ACTIVE = {3'b0, T_LPX} + {3'b0, T_PREP} + {3'b0, T_ZERO}
                            + {3'b0, SOT_DATA_DRAIN} + {3'b0, T_TRAIL};
  localparam integer T_GAP = C_LINE - C_ACTIVE[31:0] - 1;  // Un ciclo para LINE_WAIT.
  localparam integer T_GAP_SYNC = T_GAP + ACTIVE_WORDS - BLANK_WORDS;

  function integer max_ticks(input integer a, b);
    max_ticks = (a > b) ? a : b;
  endfunction

  localparam integer N_MAX = max_ticks(max_ticks(T_CLK_START, max_ticks(T_LPX, T_PREP)),
                              max_ticks(T_ZERO, max_ticks(N_EOT, T_GAP_SYNC)));
  localparam integer W = (N_MAX > 1) ? $clog2(N_MAX + 1) : 1;

  wire PHY_AVAILABLE = READY && LOCK;
  reg [3:0] STATE;
  reg VIDEO_STARTED;
  reg ENTER_T;
  reg LOAD_T, CNT_EN;
  reg [W-1:0] N;
  wire TIMER_DONE;

  wire BURST_START = !RST_BYTE && ENTER_T && STATE == LP01;
  frame_timing #(.V_FRONT_PORCH(V_FRONT_PORCH)) timing (
      .CLK_BYTE(CLK_BYTE), .RST_BYTE(RST_BYTE), .BURST_START(BURST_START),
      .BURST_KIND(BURST_KIND)
  );

  link_fsm_timer #(.W(W)) timer (
      .CLK_BYTE(CLK_BYTE),
      .RST_BYTE(RST_BYTE),
      .LOAD_T(LOAD_T),
      .CNT_EN(CNT_EN),
      .N(N),
      .TIMER_DONE(TIMER_DONE)
  );

  // ENTER_T pertenece al estado: marca la carga en el primer ↓ de la fase.
  // TIMER_DONE se lee después de ese ↓, incluso si la fase dura un ciclo.
  reg [3:0] NEXT_STATE;
  reg NEXT_ENTER_T, NEXT_VIDEO_STARTED;
  always_comb begin
    NEXT_STATE = STATE;
    NEXT_VIDEO_STARTED = VIDEO_STARTED;
    NEXT_ENTER_T = 1'b0;
    if (RST_BYTE) begin
      NEXT_STATE = LINE_WAIT;
      NEXT_VIDEO_STARTED = 1'b0;
    end
    else begin
      case (STATE)
        LINE_WAIT: if (PHY_AVAILABLE) begin
          if (INIT_REQ) NEXT_STATE = LP_BEGIN;
          else if (VID_REQ && VID_LINE_RDY) begin
            NEXT_STATE = VIDEO_STARTED ? LP01 : CLK_PRE;
            NEXT_ENTER_T = 1'b1;
          end
        end
        LP_BEGIN: NEXT_STATE = LP_RUN;
        LP_RUN: if (LP_DONE) NEXT_STATE = LP_ACK;
        LP_ACK: NEXT_STATE = LINE_WAIT;
        CLK_PRE: if (TIMER_DONE) begin
          NEXT_STATE = LP01;
          NEXT_VIDEO_STARTED = 1'b1;
          NEXT_ENTER_T = 1'b1;
        end
        LP01: if (TIMER_DONE) begin
          NEXT_STATE = LP00_PREP;
          NEXT_ENTER_T = 1'b1;
        end
        LP00_PREP: if (TIMER_DONE) begin
          NEXT_STATE = LP00_ZERO;
          NEXT_ENTER_T = 1'b1;
        end
        LP00_ZERO: if (TIMER_DONE) NEXT_STATE = SOT;
        SOT: NEXT_STATE = DATA0;
        DATA0: NEXT_STATE = DATA;
        DATA: if (PK_DONE) begin
          // El último EoTp ya está registrado en PHY_IF; falta drenarlo.
          NEXT_STATE = EOT;
          NEXT_ENTER_T = 1'b1;
        end
        EOT: if (TIMER_DONE) begin
          NEXT_STATE = LP11;
          NEXT_ENTER_T = 1'b1;
        end
        LP11: if (TIMER_DONE) NEXT_STATE = LINE_WAIT;
        default: NEXT_STATE = LINE_WAIT;
      endcase
    end
  end

  always @(posedge CLK_BYTE) begin
    if (RST_BYTE) STATE <= LINE_WAIT;
    else STATE <= NEXT_STATE;
  end
  always @(posedge CLK_BYTE) begin
    ENTER_T <= NEXT_ENTER_T;
    VIDEO_STARTED <= NEXT_VIDEO_STARTED;
  end
  always_comb begin
    if (RST_BYTE) begin
      INIT_READY = 1'b0;
      INIT_DONE_TX = 1'b0;
      LP_START = 1'b0;
      PK_START = 1'b0;
      HS_REQ = 1'b0;
      CLK_REQ = 1'b0;
      SEL_OUT = REPOSO;
      LP_FORCE = 2'b11;
      SOT_EN = 1'b0;
      CNT_EN = 1'b0;
      N = 0;
      LOAD_T = 1'b0;
    end else begin
      case (STATE)
        LINE_WAIT: begin
          INIT_READY = PHY_AVAILABLE;
          INIT_DONE_TX = 1'b0;
          LP_START = 1'b0;
          PK_START = 1'b0;
          HS_REQ = 1'b0;
          CLK_REQ = 1'b0;
          SEL_OUT = REPOSO;
          LP_FORCE = 2'b11;
          SOT_EN = 1'b0;
          CNT_EN = 1'b0;
          N = 0;
          LOAD_T = 1'b0;
        end
        LP_BEGIN: begin
          INIT_READY = 1'b0;
          INIT_DONE_TX = 1'b0;
          LP_START = 1'b1;
          PK_START = 1'b0;
          HS_REQ = 1'b0;
          CLK_REQ = 1'b0;
          SEL_OUT = LPDT;
          LP_FORCE = 2'b11;
          SOT_EN = 1'b0;
          CNT_EN = 1'b0;
          N = 0;
          LOAD_T = 1'b0;
        end
        LP_RUN: begin
          INIT_READY = 1'b0;
          INIT_DONE_TX = 1'b0;
          LP_START = 1'b0;
          PK_START = 1'b0;
          HS_REQ = 1'b0;
          CLK_REQ = 1'b0;
          SEL_OUT = LPDT;
          LP_FORCE = 2'b11;
          SOT_EN = 1'b0;
          CNT_EN = 1'b0;
          N = 0;
          LOAD_T = 1'b0;
        end
        LP_ACK: begin
          INIT_READY = 1'b0;
          INIT_DONE_TX = 1'b1;
          LP_START = 1'b0;
          PK_START = 1'b0;
          HS_REQ = 1'b0;
          CLK_REQ = 1'b0;
          SEL_OUT = REPOSO;
          LP_FORCE = 2'b11;
          SOT_EN = 1'b0;
          CNT_EN = 1'b0;
          N = 0;
          LOAD_T = 1'b0;
        end
        CLK_PRE: begin
          INIT_READY = 1'b0;
          INIT_DONE_TX = 1'b0;
          LP_START = 1'b0;
          PK_START = 1'b0;
          HS_REQ = 1'b0;
          CLK_REQ = 1'b1;
          SEL_OUT = REPOSO;
          LP_FORCE = 2'b11;
          SOT_EN = 1'b0;
          CNT_EN = 1'b1;
          N = T_CLK_START[W-1:0];
          LOAD_T = ENTER_T;
        end
        LP01: begin
          INIT_READY = 1'b0;
          INIT_DONE_TX = 1'b0;
          LP_START = 1'b0;
          PK_START = 1'b0;
          HS_REQ = 1'b0;
          CLK_REQ = 1'b1;
          SEL_OUT = FORZADO;
          LP_FORCE = 2'b01;
          SOT_EN = 1'b0;
          CNT_EN = 1'b1;
          N = T_LPX[W-1:0];
          LOAD_T = ENTER_T;
        end
        LP00_PREP: begin
          INIT_READY = 1'b0;
          INIT_DONE_TX = 1'b0;
          LP_START = 1'b0;
          PK_START = 1'b0;
          HS_REQ = 1'b0;
          CLK_REQ = 1'b1;
          SEL_OUT = FORZADO;
          LP_FORCE = 2'b00;
          SOT_EN = 1'b0;
          CNT_EN = 1'b1;
          N = T_PREP[W-1:0];
          LOAD_T = ENTER_T;
        end
        LP00_ZERO: begin
          INIT_READY = 1'b0;
          INIT_DONE_TX = 1'b0;
          LP_START = 1'b0;
          PK_START = 1'b0;
          HS_REQ = 1'b1;
          CLK_REQ = 1'b1;
          SEL_OUT = FORZADO;
          LP_FORCE = 2'b00;
          SOT_EN = 1'b0;
          CNT_EN = 1'b1;
          N = T_ZERO[W-1:0];
          LOAD_T = ENTER_T;
        end
        SOT: begin
          INIT_READY = 1'b0;
          INIT_DONE_TX = 1'b0;
          LP_START = 1'b0;
          PK_START = 1'b0;
          HS_REQ = 1'b1;
          CLK_REQ = 1'b1;
          SEL_OUT = HS;
          LP_FORCE = 2'b11;
          SOT_EN = 1'b1;
          CNT_EN = 1'b0;
          N = 0;
          LOAD_T = 1'b0;
        end
        DATA0: begin
          INIT_READY = 1'b0;
          INIT_DONE_TX = 1'b0;
          LP_START = 1'b0;
          PK_START = 1'b1;
          HS_REQ = 1'b1;
          CLK_REQ = 1'b1;
          SEL_OUT = HS;
          LP_FORCE = 2'b11;
          SOT_EN = 1'b0;
          CNT_EN = 1'b0;
          N = 0;
          LOAD_T = 1'b0;
        end
        DATA: begin
          INIT_READY = 1'b0;
          INIT_DONE_TX = 1'b0;
          LP_START = 1'b0;
          PK_START = 1'b0;
          HS_REQ = 1'b1;
          CLK_REQ = 1'b1;
          SEL_OUT = HS;
          LP_FORCE = 2'b11;
          SOT_EN = 1'b0;
          CNT_EN = 1'b0;
          N = 0;
          LOAD_T = 1'b0;
        end
        EOT: begin
          INIT_READY = 1'b0;
          INIT_DONE_TX = 1'b0;
          LP_START = 1'b0;
          PK_START = 1'b0;
          HS_REQ = 1'b0;
          CLK_REQ = 1'b1;
          SEL_OUT = FORZADO;
          LP_FORCE = 2'b00;
          SOT_EN = 1'b0;
          CNT_EN = 1'b1;
          N = N_EOT[W-1:0];
          LOAD_T = ENTER_T;
        end
        LP11: begin
          INIT_READY = 1'b0;
          INIT_DONE_TX = 1'b0;
          LP_START = 1'b0;
          PK_START = 1'b0;
          HS_REQ = 1'b0;
          CLK_REQ = 1'b0;
          SEL_OUT = REPOSO;
          LP_FORCE = 2'b11;
          SOT_EN = 1'b0;
          CNT_EN = 1'b1;
          N = BURST_KIND != 2'b10 ? T_GAP_SYNC[W-1:0] : T_GAP[W-1:0];
          LOAD_T = ENTER_T;
        end
        default: begin
          INIT_READY = 1'b0;
          INIT_DONE_TX = 1'b0;
          LP_START = 1'b0;
          PK_START = 1'b0;
          HS_REQ = 1'b0;
          CLK_REQ = 1'b0;
          SEL_OUT = REPOSO;
          LP_FORCE = 2'b11;
          SOT_EN = 1'b0;
          CNT_EN = 1'b0;
          N = 0;
          LOAD_T = 1'b0;
        end
      endcase
    end
  end

`ifndef SYNTHESIS
  initial begin
    if (T_CLK_START < 1) $fatal(1, "T_CLK_START debe ser >= 1");
    if (T_LPX < 1 || T_PREP < 1 || T_ZERO < 1 || T_TRAIL < 1)
      $fatal(1, "T_LPX, T_PREP, T_ZERO y T_TRAIL deben ser >= 1");
    if (C_LINE < 1 || {3'b0, C_LINE} < C_ACTIVE + 35'd2)
      $fatal(1, "C_LINE=%0d no cubre %0d ciclos activos + LP11 y LINE_WAIT", C_LINE, C_ACTIVE);
  end
`endif
endmodule
