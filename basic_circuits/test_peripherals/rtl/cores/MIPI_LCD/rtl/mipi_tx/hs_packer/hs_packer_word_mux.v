module hs_packer_word_mux (
    input [1:0] SEL_WORD,
    input [15:0] HDR_WORD,
    input [15:0] VID_WORD,
    input [15:0] CRC_WORD,
    input [5:0] PREFIX_IDX,
    input [1:0] BURST_KIND,
    input EOTP, EOTP_SECOND,

    output reg [15:0] WORD
);
  always @(*) begin
    case (SEL_WORD)
      2'b00: WORD = HDR_WORD;
      2'b01: WORD = VID_WORD;
      2'b10: WORD = CRC_WORD;
      default: WORD = 16'h0000;
    endcase
    if (EOTP) WORD = EOTP_SECOND ? 16'h010f : 16'h0f08;
    else if (BURST_KIND != 2'b10 || PREFIX_IDX < 39) begin
      // D0 es el byte bajo. En líneas activas: 26 píxeles de HSA+HBP,
      // equivalentes a 39 palabras: HSS (2) + Blanking (2 + 34 + 1).
      case (PREFIX_IDX)
        0: WORD = (BURST_KIND == 2'b00) ? 16'h0001 : 16'h0021;
        1: WORD = (BURST_KIND == 2'b00) ? 16'h0700 : 16'h1200;
        2: WORD = (BURST_KIND == 2'b10) ? 16'h4419 : 16'h0031;
        3: WORD = (BURST_KIND == 2'b10) ? 16'h1300 : 16'h0100;
        4: WORD = (BURST_KIND == 2'b10) ? 16'h0000 : 16'h0f08;
        5: WORD = (BURST_KIND == 2'b10) ? 16'h0000 : 16'h010f;
        38: WORD = 16'hf3b4;  // CRC de 68 ceros.
        default: WORD = 16'h0000;
      endcase
    end
  end
endmodule
