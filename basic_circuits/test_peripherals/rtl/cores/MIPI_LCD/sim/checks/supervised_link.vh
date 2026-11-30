wire [11:0] all_pads = {D0_LP, D1_LP, CLK_LP, D0_HS, D1_HS, CLK_HS_PAD};
  integer byte_edges = 0, hs_edges = 0;
  realtime last_ref_edge, last_byte_edge;

  always @(CLK_REF) last_ref_edge = $realtime;
  always @(CLK_BYTE) begin
    byte_edges = byte_edges + 1;
    last_byte_edge = $realtime;
  end
  always @(`TB_PHY.CLK_HS) hs_edges = hs_edges + 1;

  task automatic expect_isolated;
    if ({RST_BYTE, READY, all_pads} !== {2'b10, {12{1'bz}}})
      $fatal(1, "Corte incompleto: RST_BYTE=%b, READY=%b, pads=%b", RST_BYTE, READY, all_pads);
    if ({BL_EN, BL_PWM} !== BACKLIGHT_OFF) $fatal(1, "Backlight activo durante aislamiento");
  endtask

  always @(all_pads or RST_BYTE or READY) begin
    #(SETTLE);
    if (RST_BYTE) expect_isolated();
  end

  task automatic check_rearm(input realtime stable_since);
    wait (`TB_SUPERVISOR.ALLOW === 1'b1);
    if ($realtime - stable_since < 2_000_000 || RESET !== 1'b0)
      $fatal(1, "Permiso antes de 2 ms continuos: %0.3f ns", $realtime - stable_since);

    // P2 ya pasó; estos son el par explícito P3 ↑/↓ y el ↑ P4 de salida.
    @(posedge `TB_SUPERVISOR.rearm.PERMIT[1]);
    @(posedge CLK_BYTE);
    if ({RST_BYTE, LOCK_RAW} !== 2'b11) $fatal(1, "No hubo reset y lock en P3 ↑");
    @(negedge CLK_BYTE);
    if ({RST_BYTE, LOCK_RAW} !== 2'b11) $fatal(1, "No hubo reset y lock en P3 ↓");
    #(SETTLE);
    if (`TB_SEQ.ADDR !== 8'd0 || `TB_VIDEO.ADDR !== 11'd0 || registered_word !== 16'd0)
      $fatal(1, "El par de rearme no descartó la posición o el paquete anterior");
    if (board.tx.link.timing.NEXT_PERIOD !== 0 ||
        board.tx.BURST_KIND !== 2'b00)
      $fatal(1, "El rearme no reinicio el encuadre desde el periodo 0");
    @(posedge CLK_BYTE);
    if (RST_BYTE !== 1'b1) $fatal(1, "RST_BYTE se anticipó a P4 ↑");
    #(SETTLE);
    if (RST_BYTE !== 1'b0 || READY !== 1'b0)
      $fatal(1, "Liberación incorrecta: RST_BYTE debe caer tras P4 sin esperar a READY");
  endtask

  task automatic active_payload;
    integer reads_before;
    // Los primeros periodos son sincronismos. Esperar lecturas reales, no
    // interpretar como RGB la primera reserva de reloj del cuadro.
    wait (VID_RD === 1'b0);
    @(posedge VID_RD);
    reads_before = total_reads;
    repeat (ABORT_READS) begin @(negedge CLK_BYTE); #(SETTLE); end
    if (total_reads - reads_before < ABORT_READS || !LOCK_RAW || !VID_RD ||
        D0_HS === PAD_Z || D1_HS === PAD_Z || CLK_HS_PAD === PAD_Z)
      $fatal(1, "Se requiere tráfico HS real en curso antes del fallo de prueba");
  endtask

  task automatic stop_clock(input bit stop_byte);
    integer other_before, byte_before;
    realtime last_edge;
    @(negedge CLK_BYTE);
    #1;
    `TB_PHY.clocks.pll.HOLD_LOCK_HIGH = 1'b1;
    byte_before = byte_edges;
    if (stop_byte) begin
      `TB_PHY.clocks.pll.PAUSE_BYTE = 1'b1;
      other_before = hs_edges;
      last_edge = last_byte_edge;
    end else begin
      REF_ENABLED = 1'b0;
      other_before = byte_edges;
      last_edge = last_ref_edge;
    end
    #(2 * BYTE_PERIOD);
    if (!LOCK_RAW || RST_BYTE || !hs_activity ||
        (stop_byte ? (byte_edges != byte_before || hs_edges == other_before)
                   : byte_edges == other_before))
      $fatal(1, "Fallo mal inyectado: el reloj restante y LOCK_RAW deben seguir activos");

    @(posedge RESET);
    if (LOCK_RAW !== 1'b1 || (stop_byte ? `TB_SUPERVISOR.BYTE_OK : `TB_SUPERVISOR.REF_OK) !== 1'b0 ||
        (stop_byte ? `TB_SUPERVISOR.REF_OK : `TB_SUPERVISOR.BYTE_OK) !== 1'b1)
      $fatal(1, "El watchdog debe detectar el reloj detenido por sí solo, con LOCK_RAW=1");
    #(SETTLE);
    expect_isolated();
    if (!LOCK_RAW || $realtime - last_edge > 3700.0 || (stop_byte && byte_edges != byte_before))
      $fatal(1, "Corte tardío o dependiente de CLK_BYTE: %0.3f ns", $realtime - last_edge);
    $display("PASS pérdida independiente de %s con LOCK_RAW alto: corte a %0.1f ns",
             stop_byte ? "CLK_BYTE" : "CLK_REF ", $realtime - last_edge);
    #500;
    expect_isolated();
    `TB_PHY.clocks.pll.HOLD_LOCK_HIGH = 1'b0;
    #(SETTLE);
    if (stop_byte) `TB_PHY.clocks.pll.PAUSE_BYTE = 1'b0;
    else REF_ENABLED = 1'b1;
    wait (LOCK_RAW === 1'b1);
    check_rearm($realtime);
  endtask

  `include "board_scenario.vh"
