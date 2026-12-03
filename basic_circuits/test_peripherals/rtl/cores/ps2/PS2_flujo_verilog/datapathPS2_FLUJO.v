// Bloques del datapath: RX_TECLADO, COMP_ERR, ID_TRAMA, VALID_i,
// SALIDA_NES y COMP_DONE.
module datapathPS2_FLUJO(
  input        clk,
  input        rst,
  input        data_ps2,
  input        clk_ps2,
  input        load_rx,
  input        load_i,
  input        salida_start,
  input        count_done,
  input        clear_done,

  output       rx_done,
  output reg   comp_err,
  output       is_f0,
  output       idx_valid,
  output       valid_i,
  output       comp_done,
  output [7:0] out_RX
);

  localparam [3:0] I_INVALIDO = 4'hF;  // -1 en complemento a dos.

  // Lleva las lineas asincronas al reloj del sistema. El filtro de CLK
  // replica el acondicionamiento del demo de LEDs.
  reg [1:0] clk_sync, data_sync;
  reg [2:0] clk_filter;
  reg       clk_ps2_f;

  always @(posedge clk) begin
    if (rst) begin
      clk_sync   <= 2'b11;
      data_sync  <= 2'b11;
      clk_filter <= 3'b111;
      clk_ps2_f  <= 1'b1;
    end else begin
      clk_sync   <= {clk_sync[0], clk_ps2};
      data_sync  <= {data_sync[0], data_ps2};
      clk_filter <= {clk_filter[1:0], clk_sync[1]};
      if (clk_filter == 3'b000)      clk_ps2_f <= 1'b0;
      else if (clk_filter == 3'b111) clk_ps2_f <= 1'b1;
    end
  end

  // RX_TECLADO y COMP_ERR: el byte y el error se guardan juntos con rx_done.
  wire [7:0] rx_byte;
  wire       rx_error;
  reg  [7:0] data_rx;

  RX_PS2 u_rx(
    .clk(clk), .rst(rst), .data_ps2(data_sync[1]), .clk_ps2(clk_ps2_f),
    .data_rx(rx_byte), .error(rx_error), .done(rx_done)
  );

  always @(posedge clk) begin
    if (rst) begin
      data_rx  <= 8'h00;
      comp_err <= 1'b0;
    end else if (load_rx) begin
      data_rx  <= rx_byte;
      comp_err <= rx_error;
    end
  end

  // ID_TRAMA carga i solo para un scancode reconocido; F0 y los codigos
  // desconocidos conservan el valor que ya tenia el registro.
  wire [2:0] indice;
  reg  [3:0] i;

  ID_trama u_id(
    .data_rx(data_rx), .is_f0(is_f0), .indice(indice), .idx_valid(idx_valid)
  );

  always @(posedge clk) begin
    if (rst || clear_done) begin
      i <= I_INVALIDO;
    end else if (load_i && idx_valid) begin
      i <= {1'b0, indice};
    end
  end

  assign valid_i = (i != I_INVALIDO);

  // SALIDA_NES conserva out_RX y F0 entre bytes. En la etapa ID_TRAMA
  // solo se procesa el prefijo o un codigo desconocido.
  salida_nes u_salida(
    .clk(clk), .rst(rst), .start(salida_start), .is_f0(is_f0),
    .clear_f0(clear_done),
    .idx(i[2:0]), .idx_valid(valid_i && !load_i),
    .out_RX(out_RX), .F0(), .done()
  );

  // COMP_DONE: 30 incrementos de clk despues de actualizar out_RX.
  reg [4:0] done_t;

  always @(posedge clk) begin
    if (rst || clear_done) begin
      done_t <= 5'd0;
    end else if (count_done) begin
      done_t <= done_t + 5'd1;
    end
  end

  assign comp_done = (done_t == 5'd30);

endmodule
