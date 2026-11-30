module lp_tx_step_seq (
    input CLK_BYTE,
    input RST_BYTE,
    input LP_START,
    input INIT_LAST,
    input TICK,
    input MARK0,
    input SPACE_NEXT,

    output reg LP_DONE,
    output reg INIT_NEXT,
    output reg DIV_EN,
    output reg BIT_EN,
    output reg SEL_CMD,
    output reg LD_BYTE,
    output reg USE_MARK,
    output reg [1:0] FIX_CODE,
    output reg LP_WE
);
  localparam [2:0] IDLE  = 3'd0;
  localparam [2:0] ENTRY = 3'd1;
  localparam [2:0] CMD   = 3'd2;
  localparam [2:0] DATA  = 3'd3;
  localparam [2:0] EXIT  = 3'd4;
  localparam [2:0] ENTRY_END = 3'd4, EXIT_DONE = 3'd7;

  reg [2:0] STATE;
  reg [2:0] FIX_IDX;
  reg FIX_STEP;
  reg TAKEN;

  reg [2:0] NEXT_STATE;
  always_comb begin
    NEXT_STATE = STATE;
    case (STATE)
      IDLE: if (LP_START && !INIT_LAST) NEXT_STATE = ENTRY;
      ENTRY: if (TICK && FIX_IDX == ENTRY_END) NEXT_STATE = CMD;
      CMD: if (TICK && MARK0) NEXT_STATE = DATA;
      DATA: if (TICK && MARK0 && INIT_LAST) NEXT_STATE = EXIT;
      EXIT: if (FIX_IDX == EXIT_DONE) NEXT_STATE = IDLE;
      default: NEXT_STATE = IDLE;
    endcase
  end
  always @(posedge CLK_BYTE) begin
    if (RST_BYTE) STATE <= IDLE;
    else STATE <= NEXT_STATE;
  end
  always @(negedge CLK_BYTE) begin
    if (RST_BYTE) begin
      FIX_IDX <= 3'd0;
      TAKEN <= 1'b0;
    end else begin
      if (STATE == IDLE) FIX_IDX <= 3'd0;
      else if (FIX_STEP) FIX_IDX <= FIX_IDX + 3'd1;
      TAKEN <= LD_BYTE && (STATE == DATA);
    end
  end

  always_comb begin
    if (RST_BYTE) begin
      DIV_EN = 1'b0;
      BIT_EN = 1'b0;
      SEL_CMD = 1'b0;
      LD_BYTE = 1'b0;
      USE_MARK = 1'b0;
      FIX_CODE = 2'b00;
      LP_WE = 1'b0;
      FIX_STEP = 1'b0;
      INIT_NEXT = 1'b0;
      LP_DONE = 1'b0;
    end else begin
      case (STATE)
        IDLE: begin
          DIV_EN = 1'b0;
          BIT_EN = 1'b0;
          SEL_CMD = 1'b0;
          LD_BYTE = 1'b0;
          USE_MARK = 1'b0;
          FIX_CODE = 2'b00;
          LP_WE = 1'b0;
          FIX_STEP = 1'b0;
          INIT_NEXT = TAKEN;
          LP_DONE = (FIX_IDX == EXIT_DONE);
        end
        ENTRY: begin
          DIV_EN = 1'b1;
          BIT_EN = 1'b0;
          SEL_CMD = 1'b0;
          LD_BYTE = 1'b0;
          USE_MARK = 1'b0;
          FIX_CODE = FIX_IDX == 3'd0 ? 2'b10 : FIX_IDX == 3'd2 ? 2'b01 : 2'b00;
          LP_WE = TICK && (FIX_IDX < ENTRY_END);
          FIX_STEP = TICK && (FIX_IDX < ENTRY_END);
          INIT_NEXT = TAKEN;
          LP_DONE = (FIX_IDX == EXIT_DONE);
        end
        CMD: begin
          DIV_EN = 1'b1;
          BIT_EN = TICK;
          SEL_CMD = 1'b1;
          LD_BYTE = (TICK) && MARK0;
          USE_MARK = (TICK) && !SPACE_NEXT;
          FIX_CODE = 2'b00;
          LP_WE = TICK;
          FIX_STEP = 1'b0;
          INIT_NEXT = TAKEN;
          LP_DONE = (FIX_IDX == EXIT_DONE);
        end
        DATA: begin
          DIV_EN = 1'b1;
          BIT_EN = TICK && (!MARK0 || !INIT_LAST);
          SEL_CMD = 1'b0;
          LD_BYTE = (TICK && (!MARK0 || !INIT_LAST)) && MARK0;
          USE_MARK = (TICK && (!MARK0 || !INIT_LAST)) && !SPACE_NEXT;
          FIX_CODE = 2'b00;
          LP_WE = TICK && (!MARK0 || !INIT_LAST);
          FIX_STEP = 1'b0;
          INIT_NEXT = TAKEN;
          LP_DONE = (FIX_IDX == EXIT_DONE);
        end
        EXIT: begin
          DIV_EN = 1'b1;
          BIT_EN = 1'b0;
          SEL_CMD = 1'b0;
          LD_BYTE = 1'b0;
          USE_MARK = 1'b0;
          FIX_CODE = FIX_IDX == ENTRY_END ? 2'b10 : 2'b11;
          LP_WE = TICK && (FIX_IDX < EXIT_DONE);
          FIX_STEP = TICK && (FIX_IDX < EXIT_DONE);
          INIT_NEXT = TAKEN;
          LP_DONE = (FIX_IDX == EXIT_DONE);
        end
        default: begin
          DIV_EN = 1'b0;
          BIT_EN = 1'b0;
          SEL_CMD = 1'b0;
          LD_BYTE = 1'b0;
          USE_MARK = 1'b0;
          FIX_CODE = 2'b00;
          LP_WE = 1'b0;
          FIX_STEP = 1'b0;
          INIT_NEXT = 1'b0;
          LP_DONE = 1'b0;
        end
      endcase
    end
  end
endmodule
