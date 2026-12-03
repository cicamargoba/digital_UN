`timescale 1ns / 1ps

module PS2_FLUJO_TB;

  reg clk = 1'b0;
  reg rst = 1'b1;
  reg data_ps2 = 1'b1;
  reg clk_ps2 = 1'b1;
  wire [7:0] out_RX;

  PS2_FLUJO uut(
    .clk(clk), .rst(rst), .data_ps2(data_ps2), .clk_ps2(clk_ps2),
    .out_RX(out_RX)
  );

  always #5 clk = ~clk;

  task enviar_bit;
    input bit_ps2;
    begin
      data_ps2 = bit_ps2;
      repeat (12) @(negedge clk);
      clk_ps2 = 1'b0;
      repeat (12) @(negedge clk);
      clk_ps2 = 1'b1;
      repeat (12) @(negedge clk);
    end
  endtask

  task enviar_trama;
    input [7:0] dato;
    input inicio;
    input error_paridad;
    input parada;
    reg [10:0] trama;
    integer k;
    begin
      trama = {parada, ((~^dato) ^ error_paridad), dato, inicio};
      for (k = 0; k < 11; k = k + 1)
        enviar_bit(trama[k]);
      data_ps2 = 1'b1;
    end
  endtask

  task enviar_byte;
    input [7:0] dato;
    begin
      enviar_trama(dato, 1'b0, 1'b0, 1'b1);
    end
  endtask

  task verificar;
    input [7:0] esperado;
    input [8*40-1:0] caso;
    begin
      repeat (40) @(negedge clk);
      if (out_RX !== esperado)
        $fatal(1, "%0s: esperado %02h, recibido %02h", caso, esperado, out_RX);
    end
  endtask

  task verificar_alias;
    input [7:0] dato;
    input [7:0] mascara;
    begin
      enviar_byte(dato);
      verificar(mascara, "Scancode alternativo: make");
      enviar_byte(8'hF0);
      enviar_byte(dato);
      verificar(8'h00, "Scancode alternativo: break");
    end
  endtask

  integer ciclos_done = 0;
  wire F0 = uut.u_datapath.u_salida.F0;
  reg f0_aplicado;

  always @(posedge clk) begin
    if (rst) begin
      ciclos_done = 0;
      f0_aplicado = 1'b0;
    end else if (uut.salida_start && uut.valid_i && !uut.load_i) begin
      f0_aplicado = F0;
    end else if (uut.count_done) begin
      if (F0 !== f0_aplicado)
        $fatal(1, "F0 debe conservarse durante DONE");
      ciclos_done = ciclos_done + 1;
    end else if (uut.clear_done) begin
      if (ciclos_done != 30)
        $fatal(1, "DONE: se esperaban 30 incrementos, hubo %0d", ciclos_done);
      ciclos_done = 0;
      #1;
      if (F0 !== 1'b0 || uut.u_datapath.done_t !== 5'd0 || uut.valid_i !== 1'b0)
        $fatal(1, "Al finalizar DONE deben limpiarse F0, done_t e i");
    end
  end

  initial begin
    $dumpfile("PS2_FLUJO_TB.vcd");
    $dumpvars(0, uut);

    repeat (4) @(negedge clk);
    rst = 1'b0;
    verificar(8'h00, "Reset");

    // Todos los botones y acumulacion de pulsaciones.
    enviar_byte(8'h3B);
    verificar(8'h01, "Indice cero");
    enviar_byte(8'h42);
    enviar_byte(8'h29);
    enviar_byte(8'h5A);
    enviar_byte(8'h1D);
    enviar_byte(8'h1B);
    enviar_byte(8'h1C);
    enviar_byte(8'h23);
    verificar(8'hFF, "Ocho teclas presionadas");

    enviar_byte(8'hF0);
    verificar(8'hFF, "F0 solo conserva la salida");
    enviar_byte(8'h3B);
    verificar(8'hFE, "F0 y scancode: suelta solo A");
    enviar_byte(8'hF0);
    enviar_byte(8'h00);
    enviar_byte(8'h3B);
    verificar(8'hFF, "Codigo desconocido consume F0");

    // Solo la paridad invalida descarta un byte.
    enviar_byte(8'hF0);
    enviar_trama(8'h42, 1'b0, 1'b1, 1'b1);
    verificar(8'hFF, "Paridad invalida: B sigue presionado");
    enviar_trama(8'h42, 1'b0, 1'b0, 1'b0);
    verificar(8'hFD, "Paridad valida con parada en cero: B se suelta");
    enviar_trama(8'h42, 1'b1, 1'b0, 1'b1);
    verificar(8'hFF, "Paridad valida con inicio en uno: B se presiona");

    rst = 1'b1;
    repeat (4) @(negedge clk);
    rst = 1'b0;
    verificar(8'h00, "Reset con botones activos");

    verificar_alias(8'h75, 8'h01);
    verificar_alias(8'h06, 8'h02);
    verificar_alias(8'h70, 8'h04);
    verificar_alias(8'h72, 8'h10);
    verificar_alias(8'h7A, 8'h20);
    verificar_alias(8'h71, 8'h40);
    verificar_alias(8'h74, 8'h80);

    $display("PASS: flujo completo PS/2 -> NES");
    $finish;
  end

  initial begin
    #300000;
    $fatal(1, "Tiempo de simulacion agotado");
  end

endmodule
