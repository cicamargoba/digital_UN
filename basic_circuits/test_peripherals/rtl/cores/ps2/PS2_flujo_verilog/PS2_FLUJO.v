//============================================================================
// PS2_FLUJO : recepcion PS/2 -> identificacion -> registro de botones NES.
//
//   clk      : reloj del sistema.
//   rst      : reset sincrono activo en alto.
//   data_ps2 : linea DATA del teclado.
//   clk_ps2  : linea CLK del teclado.
//   out_RX   : bit 0=A, 1=B, 2=Select, 3=Start, 4=Up, 5=Down,
//              6=Left, 7=Right. 1=presionado, 0=soltado.
//============================================================================
module PS2_FLUJO(
  input        clk,
  input        rst,
  input        data_ps2,
  input        clk_ps2,

  output [7:0] out_RX,
  output count_done
);

  wire rst_dp;
  wire rx_done;
  wire comp_err;
  wire is_f0;
  wire idx_valid;
  wire valid_i;
  wire comp_done;
  wire load_rx;
  wire load_i;
  wire salida_start;
  wire clear_done;

  controlPS2_FLUJO u_control(
    .clk(clk), .rst(rst), .rx_done(rx_done), .comp_err(comp_err),
    .is_f0(is_f0), .idx_valid(idx_valid), .valid_i(valid_i), .comp_done(comp_done),
    .rst_dp(rst_dp), .load_rx(load_rx), .load_i(load_i),
    .salida_start(salida_start), .count_done(count_done), .clear_done(clear_done)
  );

  datapathPS2_FLUJO u_datapath(
    .clk(clk), .rst(rst_dp), .data_ps2(data_ps2), .clk_ps2(clk_ps2),
    .load_rx(load_rx), .load_i(load_i), .salida_start(salida_start),
    .count_done(count_done), .clear_done(clear_done),
    .rx_done(rx_done), .comp_err(comp_err), .is_f0(is_f0), .idx_valid(idx_valid),
    .valid_i(valid_i), .comp_done(comp_done), .out_RX(out_RX)
  );

endmodule