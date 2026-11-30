`timescale 1ns / 1fs

  `define TB_SEQ board.seq
  `define TB_VIDEO board.video
  `define TB_PHY board.link
  `define TB_SUPERVISOR board.supervisor

module mipi_tx_TB #(
    parameter integer INIT_HZ = 55_000_000,
    parameter integer OSC_HZ = 25_000_000
);
  localparam integer P = INIT_HZ / 1000;
  localparam realtime BYTE_PERIOD = 1000.0 / 55.0;
  localparam integer LP_DIV = 6, C_LINE = 1166;
  reg CLK_REF = 0;
  wire CLK_BYTE;
  reg REF_ENABLED = 0;
  wire RESET, RST_BYTE, LOCK_RAW;
  always #12.5 if (REF_ENABLED) CLK_REF = !CLK_REF;

  localparam integer PACKETS = 18, DSI_BYTES = 204,
                     ROM_WORDS = PACKETS + DSI_BYTES + 1;
  localparam [2:0] ROM_BYTE = 3'b000, ROM_WAIT = 3'b011;  // {OP, LAST}.
  localparam [10:0] ROM_END = 11'h400;
  localparam integer ABORT_READS = 17;

  integer capture_fd;
  integer captured_words = 0;
  initial begin
    capture_fd = $fopen("build/mipi_tux/pads_rgb_words.hex", "w");
    if (!capture_fd) $fatal(1, "No se pudo abrir captura RGB");
  end
  integer cycle = 0;
  initial begin
    #10499;
    $display("STARTUP_DIAG ready=%b leaf=%b rst=%b iso=%b state=%h", READY,
      board.link.control.READY, RST_BYTE, board.iso, board.link.control.DAT_STATE);
  end
  always @(negedge CLK_BYTE) cycle <= cycle + 1;

  wire INIT_REQ, INIT_READY, INIT_LAST, INIT_NEXT, INIT_DONE_TX, INIT_DONE;
  wire [7:0] INIT_BYTE;
  wire VID_REQ, VID_LINE_RDY, VID_RD;
  wire HS_REQ, CLK_REQ, READY, LOCK;
  wire [7:0] HS_BYTE0, HS_BYTE1;

  wire [1:0] D0_LP, D1_LP, CLK_LP;
  wire hs_activity;
  bit early_clk_allowed = 0;
  wire unexpected_init_hs = early_clk_allowed ? {D0_HS, D1_HS} !== 4'bzzzz : hs_activity;
  wire [15:0] registered_word = {HS_BYTE1, HS_BYTE0};

  // Referencia del comparador: HEX capturado del enlace original.
  reg [10:0] reference_rom [0:ROM_WORDS-1];
  integer init_next_count;
  reg vid_rd_sample;

  `include "board_link.vh"

  always @(posedge CLK_BYTE) begin
    if (RST_BYTE) init_next_count <= 0;
    else if (INIT_NEXT !== 1'b0) begin
      if ({INIT_NEXT, INIT_LAST, INIT_DONE} !== 3'b100)
        $fatal(1, "ciclo %0d: INIT_NEXT inválido o fuera de BYTE", cycle);
      init_next_count <= init_next_count + 1;
    end
  end

  // VID_RD se usa en el flanco, no tras el avance del packer. Para los
  // niveles de salida y el consumo del modelo esperamos las actualizaciones.
  task automatic sample_negedge;
    @(negedge CLK_BYTE);
    vid_rd_sample = VID_RD;
    #1;
  endtask


  // LP: se decodifican las salidas del PHY (pads en la prueba Gowin).
  task automatic check_lp_idle_lanes;
    if (D1_LP !== 2'b11 || (!early_clk_allowed && CLK_LP !== 2'b11))
      $fatal(1, "ciclo %0d: LPDT debe mantener D1 y CLK en LP11", cycle);
    if ({INIT_DONE, VID_REQ, VID_LINE_RDY, vid_rd_sample, VID_RD, HS_REQ, CLK_REQ,
         unexpected_init_hs} !== 0 || registered_word !== 16'h0000)
      $fatal(1, "ciclo %0d: actividad de vídeo antes del WAIT final y END", cycle);
  endtask

  task automatic sample_lp;
    sample_negedge();
    check_lp_idle_lanes();
  endtask

  task automatic expect_d0(input [1:0] pn);
    if (D0_LP !== pn)
      $fatal(1, "ciclo %0d: D0 registrado=%b, esperado %b (dir. de init %0d)",
             cycle, D0_LP, pn, `TB_SEQ.ADDR);
  endtask

  // Empieza con el primer ↓ muestreado de una fase y deja muestreado
  // el primer ↓ de la siguiente. Así se comprueba también LP_DIV.
  task automatic take_lp_phase(input [1:0] pn);
    repeat (LP_DIV) begin
      expect_d0(pn);
      sample_lp();
    end
  endtask

  task automatic decode_lp_byte(output reg [7:0] data);
    for (integer b = 0; b < 8; b = b + 1) begin
      case (D0_LP)
        2'b01: data[b] = 0;
        2'b10: data[b] = 1;
        default: $fatal(1, "ciclo %0d: marca LP inválida en bit %0d: %b", cycle, b, D0_LP);
      endcase
      take_lp_phase(data[b] ? 2'b10 : 2'b01);
      take_lp_phase(2'b00);
    end
  endtask

  task automatic expect_rom_entry(input integer addr);
    if (`TB_SEQ.ADDR !== addr[7:0] || {`TB_SEQ.OP, INIT_LAST, INIT_BYTE} !== reference_rom[addr])
      $fatal(1, "ciclo %0d: ROM dir. %0d=%03h; esperada dir. %0d=%03h",
             cycle, `TB_SEQ.ADDR, {`TB_SEQ.OP, INIT_LAST, INIT_BYTE}, addr, reference_rom[addr]);
  endtask

  // Se entra tras el ↑ que presenta INIT_REQ y se sale en LP11,
  // un ↓ antes del ↑ en que el secuenciador lee INIT_DONE_TX.
  task automatic receive_lp_packet(input integer packet, inout integer addr, bytes_seen);
    reg [7:0] data;
    // Para el primer paquete, ya estamos después del ↓ de entrega.
    if (packet != 1) sample_negedge();
    else vid_rd_sample = VID_RD;
    while (packet == 1 && !READY) sample_negedge();
    check_lp_idle_lanes();
    expect_d0(2'b11);
    @(posedge CLK_BYTE);
    if ({INIT_REQ, INIT_READY} !== 2'b11 || reference_rom[addr][10:8] !== ROM_BYTE)
      $fatal(1, "ciclo %0d: paquete %0d sin admisión con primer BYTE", cycle, packet);
    expect_rom_entry(addr);
    #1;
    if ({INIT_REQ, INIT_READY} !== 2'b00)
      $fatal(1, "ciclo %0d: no se cerró la admisión LP tras ↑", cycle);
    repeat (2) begin
      sample_lp();
      expect_d0(2'b11);  // LP_START se lee en el siguiente ↑; LP10 tarda otro ↓ en registrarse.
    end
    sample_lp();
    take_lp_phase(2'b10);
    take_lp_phase(2'b00);
    take_lp_phase(2'b01);
    take_lp_phase(2'b00);
    decode_lp_byte(data);
    if (data !== 8'h87) $fatal(1, "paquete %0d: selector %02h, esperado 87", packet, data);

    while (addr < ROM_WORDS && (reference_rom[addr][10:8] === ROM_BYTE)) begin
      decode_lp_byte(data);
      if (data !== reference_rom[addr][7:0])
        $fatal(1, "paquete %0d, BYTE dir. %0d: D0 reconstruye %02h, esperado %02h",
               packet, addr, data, reference_rom[addr][7:0]);
      addr = addr + 1;
      bytes_seen = bytes_seen + 1;
    end
    // Si el WAIT se hubiera emitido como otro byte, no se vería 10→11 aquí.
    take_lp_phase(2'b10);
    expect_d0(2'b11);
    repeat (LP_DIV) begin
      @(posedge CLK_BYTE);
      if (INIT_DONE_TX !== 1'b0) $fatal(1, "paquete %0d: INIT_DONE_TX adelantado", packet);
      sample_lp();
      expect_d0(2'b11);
    end
    if (init_next_count !== bytes_seen)
      $fatal(1, "paquete %0d: %0d INIT_NEXT para %0d bytes DSI", packet, init_next_count, bytes_seen);
  endtask

  task automatic expect_wait_idle;
    if ({INIT_REQ, INIT_NEXT, INIT_DONE_TX, INIT_DONE} !== 4'b0000)
      $fatal(1, "ciclo %0d: actividad de init durante WAIT o antes de leer el siguiente OP", cycle);
  endtask

  task automatic check_wait(input integer packet, addr);
    integer ms, wait_cycles, cycles_per_ms;
    realtime ack, expected_ns;
    bit final_packet;
    final_packet = packet == PACKETS;
    ms = int'(reference_rom[addr][7:0]);
    cycles_per_ms = P;
    if (!final_packet && $test$plusargs("short_waits")) cycles_per_ms = 5;
    // WAIT 0 delimita el paquete; la carga aún ocupa un ciclo de control.
    wait_cycles = (ms == 0) ? 1 : ms * cycles_per_ms;
    if (reference_rom[addr][10:8] !== ROM_WAIT ||
        (final_packet ? (ms != 7) : (ms != 9 && ms != 65)))
      $fatal(1, "paquete %0d: esperaba WAIT válido en dir. %0d", packet, addr);

    @(posedge CLK_BYTE);
    ack = $realtime;
    expected_ns = wait_cycles * BYTE_PERIOD;
    if ({INIT_DONE_TX, INIT_REQ, INIT_NEXT, INIT_DONE} !== 4'b1000)
      $fatal(1, "ciclo %0d: falta el fin de paquete %0d antes del WAIT", cycle, packet);
    expect_rom_entry(addr);
    #1;
    if (`TB_SEQ.START_DELAY !== 1'b1)
      $fatal(1, "ciclo %0d: el ↑ de INIT_DONE_TX no armó la carga del WAIT", cycle);
    expect_wait_idle();
    for (integer t = 1; t <= wait_cycles; t = t + 1) begin
       // Atajo del banco: adelantar el tick sin cambiar su número ni la ROM.
      if (cycles_per_ms != P && t % cycles_per_ms == 0)
        $deposit(`TB_SEQ.d_count.PHASE, P - 1);
      if (final_packet && t == wait_cycles - P + 1) begin
        early_clk_allowed = 1;
        first_clock = 0;
        last_clock = 0;
        track_clock = 1;
      end
      sample_lp();
      expect_d0(2'b11);
      expect_rom_entry(addr);
      expect_wait_idle();
      @(posedge CLK_BYTE);
      if (`TB_SEQ.DONE_DELAY !== (t == wait_cycles))
        $fatal(1, "paquete %0d: fin de WAIT %0d ms incorrecto a %0d/%0d ciclos de INIT_DONE_TX",
               packet, ms, t, wait_cycles);
      if (t == wait_cycles &&
          ($realtime - ack < expected_ns - BYTE_PERIOD || $realtime - ack > expected_ns + BYTE_PERIOD))
        $fatal(1, "paquete %0d: WAIT de %0d ms no coincide con el reloj del banco", packet, ms);
      #1;
      expect_wait_idle();
    end

    sample_lp();
    expect_d0(2'b11);
    expect_rom_entry(addr + 1);
    expect_wait_idle();  // El nuevo BYTE o END ya está, aún no se leyó en ↑.
    @(posedge CLK_BYTE); #1;
    if ({INIT_REQ, INIT_DONE} !== {!final_packet, final_packet})
      $fatal(1, "paquete %0d: no se publicó el siguiente INIT_REQ o INIT_DONE tras WAIT", packet);
    if (early_clk_allowed) begin
      if (first_clock - ack < (ms - 1) * 1_000_000.0 ||
          first_clock - ack > (ms - 1) * 1_000_000.0 + 1000.0 ||
          $realtime - last_clock > UI + SETTLE)
        $fatal(1, "CLK no arrancó en el último ms del WAIT final");
      early_clk_allowed = 0;
    end
  endtask

  task automatic check_init(input string etapa);
    integer addr, bytes_seen, long_waits;
    addr = 0;
    bytes_seen = 0;
    long_waits = 0;
    // El ↓ de entrega acaba de publicar INIT_ENABLE; la admisión es en el siguiente ↑.
    #1;
    expect_rom_entry(0);
    for (integer packet = 1; packet <= PACKETS; packet = packet + 1) begin
      receive_lp_packet(packet, addr, bytes_seen);
      check_wait(packet, addr);
      if (reference_rom[addr][7:0] == 8'd65) long_waits = long_waits + 1;
      addr = addr + 1;
    end
    if (addr != ROM_WORDS - 1 || bytes_seen != DSI_BYTES || long_waits != 2)
      $fatal(1, "Totales LP incorrectos: %0d bytes, %0d WAIT largos, dir. final %0d",
             bytes_seen, long_waits, addr);
    $display("PASS LP (%s): %0d paquetes y selectores 87, %0d bytes DSI, %0d WAIT y END",
             etapa, PACKETS, bytes_seen, PACKETS);
  endtask

  // Referencia por píxel y componente, no por fase de palabra del RTL.


  // Referencia bit a bit en representación MSB (0x1021), entrada LSB
  // primero y reflexión al final; no llama a la lógica 0x8408 del DUT.
  function automatic [15:0] crc_msb_byte(input [15:0] crc, input [7:0] data);
    reg [15:0] remnant;
    reg feedback;
    remnant = crc;
    for (integer b = 0; b < 8; b = b + 1) begin
      feedback = remnant[15] ^ data[b];
      remnant = remnant << 1;
      if (feedback) remnant = remnant ^ 16'h1021;
    end
    crc_msb_byte = remnant;
  endfunction

  function automatic [15:0] reflect16(input [15:0] crc);
    for (integer b = 0; b < 16; b = b + 1) reflect16[b] = crc[15-b];
  endfunction

  `include "check_hs_pads.vh"
endmodule

`undef TB_SEQ
`undef TB_VIDEO
`undef TB_PHY
`undef TB_SUPERVISOR
