module init_sequencer_ctrl (
    input CLK_BYTE,
    input RST_BYTE,
    input [1:0] OP,
    input LAST,
    input INIT_READY,
    input INIT_NEXT,
    input INIT_DONE_TX,
    input DONE_DELAY,

    output reg INIT_REQ,
    output reg INIT_DONE,
    output reg INC_A,
    output reg START_DELAY,
    output reg COUNT_DELAY
);
  localparam [2:0] READ = 3'd0, REQUEST = 3'd1, TX = 3'd2, LOAD_DELAY = 3'd3,
                   DELAY = 3'd4, ADV_WAIT = 3'd5, DONE = 3'd6;

  wire IS_BYTE = (OP == 2'b00) && !LAST;
  wire IS_WAIT = (OP == 2'b01) && LAST;
  wire IS_END  = (OP == 2'b10) && !LAST;
  reg [2:0] STATE;
  reg ADV_BYTE;

  reg [2:0] NEXT_STATE;
  always_comb begin
    NEXT_STATE = STATE;
    case (STATE)
      READ: if (IS_BYTE) NEXT_STATE = REQUEST;
      REQUEST: if (INIT_REQ && INIT_READY) NEXT_STATE = TX;
      TX: if (IS_WAIT && INIT_DONE_TX) NEXT_STATE = LOAD_DELAY;
      LOAD_DELAY: NEXT_STATE = DONE_DELAY ? ADV_WAIT : DELAY;
      DELAY: if (DONE_DELAY) NEXT_STATE = ADV_WAIT;
      ADV_WAIT: begin
        if (IS_BYTE) NEXT_STATE = REQUEST;
        else if (IS_END) NEXT_STATE = DONE;
        else NEXT_STATE = READ;
      end
      DONE: NEXT_STATE = DONE;
      default: NEXT_STATE = READ;
    endcase
  end
  always @(posedge CLK_BYTE) begin
    if (RST_BYTE) STATE <= READ;
    else STATE <= NEXT_STATE;
  end
  always @(posedge CLK_BYTE) begin
    ADV_BYTE <= !RST_BYTE && STATE == TX && IS_BYTE && INIT_NEXT;
  end
  always_comb begin
    if (RST_BYTE) begin
      INIT_REQ = 1'b0;
      INIT_DONE = 1'b0;
      INC_A = 1'b0;
      START_DELAY = 1'b0;
      COUNT_DELAY = 1'b0;
    end else begin
      case (STATE)
        READ: begin
          INIT_REQ = 1'b0;
          INIT_DONE = 1'b0;
          INC_A = 1'b0;
          START_DELAY = 1'b0;
          COUNT_DELAY = 1'b0;
        end
        REQUEST: begin
          INIT_REQ = 1'b1;
          INIT_DONE = 1'b0;
          INC_A = 1'b0;
          START_DELAY = 1'b0;
          COUNT_DELAY = 1'b0;
        end
        TX: begin
          INIT_REQ = 1'b0;
          INIT_DONE = 1'b0;
          INC_A = ADV_BYTE;
          START_DELAY = 1'b0;
          COUNT_DELAY = 1'b0;
        end
        LOAD_DELAY: begin
          INIT_REQ = 1'b0;
          INIT_DONE = 1'b0;
          INC_A = 1'b0;
          START_DELAY = 1'b1;
          COUNT_DELAY = 1'b0;
        end
        DELAY: begin
          INIT_REQ = 1'b0;
          INIT_DONE = 1'b0;
          INC_A = 1'b0;
          START_DELAY = 1'b0;
          COUNT_DELAY = 1'b1;
        end
        ADV_WAIT: begin
          INIT_REQ = 1'b0;
          INIT_DONE = 1'b0;
          INC_A = 1'b1;
          START_DELAY = 1'b0;
          COUNT_DELAY = 1'b0;
        end
        DONE: begin
          INIT_REQ = 1'b0;
          INIT_DONE = 1'b1;
          INC_A = 1'b0;
          START_DELAY = 1'b0;
          COUNT_DELAY = 1'b0;
        end
        default: begin
          INIT_REQ = 1'b0;
          INIT_DONE = 1'b0;
          INC_A = 1'b0;
          START_DELAY = 1'b0;
          COUNT_DELAY = 1'b0;
        end
      endcase
    end
  end
endmodule
