module init_mem (
    input [7:0] ADDR,

    output [1:0] OP,
    output LAST,
    output [7:0] INIT_BYTE,
    output [7:0] DELAY_MS,
    output LAST_WAIT
);
  wire [10:0] WORD = read_word(ADDR);

  function [10:0] read_word(input [7:0] index);
    reg [10:0] WORD;
    begin
      case (index)
`include "init_mem_table.vh"
        default: WORD = 11'h600;  // OP reservado; no es una entrada de la ROM.
      endcase
      read_word = WORD;
    end
  endfunction

  assign {OP, LAST, INIT_BYTE} = WORD;
  assign DELAY_MS = WORD[7:0];
  assign LAST_WAIT = ADDR != 8'hff && WORD[10:8] == 3'b011 &&
                     read_word(ADDR + 8'd1) == 11'h400;
endmodule
