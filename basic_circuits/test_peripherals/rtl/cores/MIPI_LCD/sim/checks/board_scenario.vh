`include "board_startup.vh"

  always @(BL_EN or BL_PWM or INIT_DONE or RST_BYTE) begin
    #(SETTLE);
    if ((RST_BYTE || !INIT_DONE) && {BL_EN, BL_PWM} !== BACKLIGHT_OFF)
      $fatal(1, "Backlight encendido antes de END o durante reset");
    if (BL_PWM !== !BL_EN) $fatal(1, "Pin 47 no conserva su polaridad");
  end

  always @(negedge BL_EN) begin
    #(SETTLE);
    if (INIT_DONE && !board.rst_sup && !RST_BYTE && !board.iso)
      $fatal(1, "EN cayó con el enlace sano entre ráfagas");
  end

  task automatic check_backlight;
    @(posedge BL_EN);
    #(SETTLE);
    if (!INIT_DONE || {BL_EN, BL_PWM} !== 2'b10)
      $fatal(1, "Brillo máximo no habilitado");
    $display("PASS TOP: EN alto y pin 47 bajo sostenido tras END");
  endtask

  `include "frame_target_checks.vh"

  task automatic check_start(input string stage);
    realtime final_idle_at;
    check_pre_startup(final_idle_at);
    fork
      check_init(stage);
      check_first_escape(final_idle_at);
    join
  endtask

  initial begin : scenario
    string init_hex;
    if (!$value$plusargs("init_hex=%s", init_hex)) $fatal(1, "Falta ROM de referencia");
    $readmemh(init_hex, reference_rom);
    if (reference_rom[ROM_WORDS-1] !== ROM_END) $fatal(1, "Falta END en la ROM de referencia");
    if ($test$plusargs("short_waits"))
      $display("Pausas LP acortadas solo en el banco");

    #500 GLOBAL_RST_N = 1;
    #10000;
    expect_isolated();
    if (RESET !== 1'b1) $fatal(1, "La PLL salió de reset sin referencia");
    REF_ENABLED = 1;
    wait (LOCK_RAW === 1'b1);
    check_rearm($realtime);
    check_start("TOP desde el arranque");
    if ($test$plusargs("waves")) $dumpon;
    fork
      check_backlight();
      begin
        if (!$test$plusargs("full_frames")) check_first_rgb();
        else check_frames();
      end
    join
    $display("PASS TOP: trafico desde pads y control de backlight");

    if (captured_words != 777600) $fatal(1, "Cuadro RGB incompleto");
    $fclose(capture_fd);
    $display("RESTORE_CAPTURE_PASS: %0d palabras desde D0/D1/CLK", captured_words);
    $finish;
  end

  initial begin
    if ($test$plusargs("waves")) begin
      $dumpfile("build/mipi_tux/pads.vcd");
      $dumpvars(0, D0_HS, D1_HS, CLK_HS_PAD, D0_LP, D1_LP, CLK_LP, VID_RD, HS_BYTE0, HS_BYTE1);
      $dumpoff;
    end
    #900_000_000;
    $fatal(1, "Tiempo agotado en el banco del TOP");
  end
