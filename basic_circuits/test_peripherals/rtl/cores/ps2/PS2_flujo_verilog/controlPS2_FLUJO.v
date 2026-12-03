// Control del flujo final PS/2. Todos los estados usan clk del sistema.
module controlPS2_FLUJO(
  input  clk,
  input  rst,
  input  rx_done,
  input  comp_err,
  input  is_f0,
  input  idx_valid,
  input  valid_i,
  input  comp_done,

  output rst_dp,
  output load_rx,
  output load_i,
  output salida_start,
  output count_done,
  output clear_done
);

  localparam START      = 3'd0;
  localparam RX         = 3'd1;
  localparam COMP_ERR   = 3'd2;
  localparam ID_TRAMA   = 3'd3;
  localparam VALID_i    = 3'd4;
  localparam SALIDA_NES = 3'd5;
  localparam DONE       = 3'd6;

  reg [2:0] state;

  assign rst_dp       = rst || (state == START);
  assign load_rx      = (state == RX) && rx_done;
  assign load_i       = (state == ID_TRAMA);
  // En ID_TRAMA se guarda el prefijo F0 o se limpia tras un codigo desconocido.
  // Solo SALIDA_NES actualiza el bit de un boton.
  assign salida_start = ((state == ID_TRAMA) && !idx_valid) || (state == SALIDA_NES);
  assign count_done   = (state == DONE) && !comp_done;
  assign clear_done   = (state == DONE) && comp_done;

  always @(posedge clk) begin
    if (rst) begin
      state <= START;
    end else begin
      case (state)
        START:      state <= RX;
        RX:         if (rx_done) state <= COMP_ERR;
        COMP_ERR:   if (comp_err) state <= RX;
                    else          state <= ID_TRAMA;
        ID_TRAMA:   if (is_f0) state <= RX;
                    else       state <= VALID_i;
        VALID_i:    if (valid_i) state <= SALIDA_NES;
                    else         state <= RX;
        SALIDA_NES: state <= DONE;
        DONE:       if (comp_done) state <= VALID_i;
        default:    state <= START;
      endcase
    end
  end

endmodule
