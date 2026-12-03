`timescale 1ns/1ps

module perip_ps2_TB;

  reg clk = 1'b0;
  reg reset = 1'b1;
  reg [15:0] d_in = 16'b0;
  reg cs = 1'b0;
  reg [4:0] addr = 5'b0;
  reg rd = 1'b0;
  reg wr = 1'b0;
  reg data_ps2 = 1'b1;
  reg clk_ps2 = 1'b1;
  wire [31:0] d_out;
  wire interrupt_request;

  integer pulses = 0;
  integer width = 0;
  reg previous_irq = 1'b0;

  peripheral_ps2 uut(
    .clk(clk),
    .reset(reset),
    .d_in(d_in),
    .cs(cs),
    .addr(addr),
    .rd(rd),
    .wr(wr),
    .d_out(d_out),
    .data_ps2(data_ps2),
    .clk_ps2(clk_ps2),
    .interrupt_request(interrupt_request)
  );

  always #5 clk = ~clk;

  always @(posedge clk) begin
    #1;
    if (reset) begin
      width = 0;
      previous_irq = 1'b0;
    end else begin
      if (interrupt_request) begin
        width = width + 1;
      end
      if (previous_irq && !interrupt_request) begin
        if (width != 30) begin
          $fatal(1, "DONE: esperado 30 ciclos, recibido %0d", width);
        end
        pulses = pulses + 1;
        width = 0;
      end
      previous_irq = interrupt_request;
    end
  end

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

  task enviar_byte;
    input [7:0] dato;
    reg [10:0] trama;
    integer k;
    begin
      trama = {1'b1, ~^dato, dato, 1'b0};
      for (k = 0; k < 11; k = k + 1) begin
        enviar_bit(trama[k]);
      end
      data_ps2 = 1'b1;
    end
  endtask

  task leer_registro;
    input [4:0] direccion;
    input [31:0] esperado;
    begin
      @(negedge clk);
      cs = 1'b1;
      rd = 1'b1;
      addr = direccion;
      @(posedge clk);
      #2;
      if (d_out !== esperado) begin
        $fatal(1, "Direccion %h: esperado %h, recibido %h", direccion, esperado, d_out);
      end
      @(negedge clk);
      cs = 1'b0;
      rd = 1'b0;
    end
  endtask

  initial begin
    $dumpfile("perip_ps2_TB.vcd");
    $dumpvars(0, perip_ps2_TB);

    repeat (5) @(negedge clk);
    if (d_out !== 32'b0 || interrupt_request !== 1'b0) begin
      $fatal(1, "Reset inicial incorrecto");
    end
    reset = 1'b0;
    repeat (20) @(negedge clk);
    leer_registro(5'h10, 32'h00000000);

    fork
      enviar_byte(8'h3B);
      begin
        wait (interrupt_request === 1'b1);
        if (cs !== 1'b0) begin
          $fatal(1, "La interrupcion debe generarse sin CS");
        end
        leer_registro(5'h14, 32'h00000001);
      end
    join

    repeat (60) @(negedge clk);
    leer_registro(5'h10, 32'h00000001);
    leer_registro(5'h14, 32'h00000000);

    enviar_byte(8'h42);
    repeat (60) @(negedge clk);
    leer_registro(5'h10, 32'h00000003);

    addr = 5'h14;
    repeat (5) @(negedge clk);
    if (d_out !== 32'h00000003) begin
      $fatal(1, "CS=0 debe conservar d_out");
    end
    leer_registro(5'h00, 32'h00000000);

    cs = 1'b1;
    wr = 1'b1;
    addr = 5'h10;
    d_in = 16'hFFFF;
    repeat (4) @(negedge clk);
    wr = 1'b0;
    cs = 1'b0;
    leer_registro(5'h10, 32'h00000003);

    enviar_byte(8'hF0);
    repeat (60) @(negedge clk);
    if (pulses != 2) begin
      $fatal(1, "El prefijo F0 no debe generar interrupcion");
    end
    enviar_byte(8'h3B);
    repeat (60) @(negedge clk);
    leer_registro(5'h10, 32'h00000002);
    if (pulses != 3) begin
      $fatal(1, "Esperadas tres interrupciones, recibidas %0d", pulses);
    end

    reset = 1'b1;
    repeat (5) @(negedge clk);
    if (d_out !== 32'b0 || interrupt_request !== 1'b0) begin
      $fatal(1, "Reset final incorrecto");
    end
    reset = 1'b0;
    repeat (20) @(negedge clk);
    leer_registro(5'h10, 32'h00000000);

    $display("PASS: peripheral_ps2, registros, botones, reset e interrupcion DONE");
    $finish;
  end

  initial begin
    #100000;
    $fatal(1, "Tiempo de simulacion agotado");
  end

endmodule
