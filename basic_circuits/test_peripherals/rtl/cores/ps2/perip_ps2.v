module peripheral_ps2(
  input clk,
  input reset,
  input [15:0] d_in,
  input cs,
  input [4:0] addr,
  input rd,
  input wr,
  output reg [31:0] d_out,
  input data_ps2,
  input clk_ps2,
  output interrupt_request
);

  reg [1:0] s;
  wire [7:0] out_RX;
  wire done;

  always @(*) begin
    if (cs) begin
      case (addr)
        5'h10: s = 2'b01;
        5'h14: s = 2'b10;
        default: s = 2'b00;
      endcase
    end else begin
      s = 2'b00;
    end
  end

  always @(posedge clk) begin
    if (reset) begin
      d_out <= 32'b0;
    end else if (cs) begin
      case (s)
        2'b01: d_out <= {24'b0, out_RX};
        2'b10: d_out <= {31'b0, done};
        default: d_out <= 32'b0;
      endcase
    end
  end

  assign interrupt_request = done;

  PS2_FLUJO ps2_0(
    .clk(clk),
    .rst(reset),
    .data_ps2(data_ps2),
    .clk_ps2(clk_ps2),
    .out_RX(out_RX),
    .count_done(done)
  );

endmodule
