// Datapath de encuadre: cuenta ráfagas ya admitidas, no ciclos de línea.
module frame_timing #(
    parameter integer V_FRONT_PORCH = 15
) (
    input CLK_BYTE,
    input RST_BYTE,  // Síncrono activo en 1, consumido en negedge.
    input BURST_START,
    output [1:0] BURST_KIND
);
  wire [9:0] NEXT_PERIOD;

  // 8 líneas iniciales, 720 RGB y V_FRONT_PORCH líneas finales.
  localparam [9:0] LAST_PERIOD = 10'd727 + V_FRONT_PORCH[9:0];
  frame_timing_count #(.LAST_PERIOD(LAST_PERIOD)) count (
      .CLK_BYTE(CLK_BYTE), .RST_BYTE(RST_BYTE), .BURST_START(BURST_START),
      .NEXT_PERIOD(NEXT_PERIOD)
  );

  frame_timing_kind kind (
      .CLK_BYTE(CLK_BYTE), .RST_BYTE(RST_BYTE), .BURST_START(BURST_START),
      .NEXT_PERIOD(NEXT_PERIOD), .BURST_KIND(BURST_KIND)
  );
`ifndef SYNTHESIS
  initial if (V_FRONT_PORCH < 0 || V_FRONT_PORCH > 296)
    $fatal(1, "V_FRONT_PORCH fuera del rango de cuadro de 10 bits");
`endif
endmodule
