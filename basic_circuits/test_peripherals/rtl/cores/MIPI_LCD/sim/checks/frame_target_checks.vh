// El banco predice los paquetes sin consultar el índice interno del TX.
  localparam integer FRAME_LINES = 743;
  localparam integer FIRST_RGB_LINE = 8;
  localparam integer RGB_PREFIX_WORDS = 39;

  function automatic integer frame_kind(input integer period);
    if (period == 0) frame_kind = 0;
    else if (period >= FIRST_RGB_LINE && period < FIRST_RGB_LINE + 720) frame_kind = 2;
    else frame_kind = 1;
  endfunction

  task automatic trace_frame_slots(input bit rgb, initial_burst, clock_was_running, input integer delta,
                                   output integer first_lp01);
    reg [1:0] want_dat, want_clk;
    bit dat_on, clk_on, want_ready;
    bit sampled_rd;
    // Indexar desde d27 (=LP01) si ya no hay preparación por línea.
    for (integer d = initial_burst ? 0 : 27; d <= 1144 + delta; d = d + 1) begin
      @(negedge CLK_BYTE);
      sampled_rd = VID_RD;
      #1;
      if (sampled_rd !== (rgb && d >= 44 + RGB_PREFIX_WORDS && d < 1124 + RGB_PREFIX_WORDS))
        $fatal(1, "d%0d delta=%0d: lectura fuera del flanco RGB aprobado", d, delta);
      if (board.tx.PK_DONE !== (d == 1124 + delta))
        $fatal(1, "d%0d: fin anterior/posterior al ultimo WORD registrado", d);
      if (d == 27) first_lp01 = cycle;
      if (d < 27 || d >= 1135 + delta) want_dat = 2'b11;
      else if (d < 31) want_dat = 2'b01;
      else if (d == 32 || d == 1134 + delta) want_dat = PAD_Z;
      else want_dat = 2'b00;
      if (clock_was_running || d >= 7) want_clk = 2'b00;
      else if (d == 0) want_clk = 2'b11;
      else if (d < 5) want_clk = 2'b01;
      else if (d == 6) want_clk = PAD_Z;
      else want_clk = 2'b00;
      dat_on = d >= 35 && d < 1133 + delta;
      clk_on = clock_was_running || d >= 8;
      want_ready = d >= 1136 + delta;
      if ({D0_LP, D1_LP, CLK_LP} !== {want_dat, want_dat, want_clk} ||
          (D0_HS !== PAD_Z) != dat_on || (D1_HS !== PAD_Z) != dat_on ||
          (CLK_HS_PAD !== PAD_Z) != clk_on || READY !== want_ready)
        $fatal(1, "d%0d delta=%0d: pads/READY fuera del presupuesto de cuadro", d, delta);
      if (d == 27 && (first_clock == 0 || $realtime - 1.0 - first_clock < 8 * UI))
        $fatal(1, "CLK-PRE insuficiente");
      if (d >= 35 && d <= 42 && {D0_HS, D1_HS} !== 4'b0101)
        $fatal(1, "Entrada HS sin ZERO");
      if (d == 25 && (first_clock == 0 || last_clock - first_clock < 2 * UI - SETTLE))
        $fatal(1, "CLK no arranco antes de datos");
      if (d >= 25 && $realtime - last_clock > UI + SETTLE)
        $fatal(1, "CLK dejo de oscilar durante el video");
      if (initial_burst && d == 31) begin
        if ($realtime - first_clock < 999_000 || $realtime - first_clock > 1_001_000)
          $fatal(1, "Adelanto de CLK respecto a D0_N distinto de 1 ms");
        $display("PASS adelanto de CLK antes de D0_N: %0.3f ns", $realtime - 1.0 - first_clock);
      end
    end
  endtask


  task automatic decode_frame_words(input integer kind);
    integer words, zero_bits, offset, rgb_header, rgb_crc;
    reg [1:0] bits, trail;
    reg [15:0] actual, expected, reference_crc, blank_crc;
    rgb_header = 1 + RGB_PREFIX_WORDS;  // Incluye SoT.
    rgb_crc = rgb_header + 1082;
    words = (kind == 2) ? rgb_crc + 3 : 7;
    zero_bits = 0;
    wait (D0_HS !== PAD_Z);
    do begin
      sample_bit(bits);
      if (bits === 2'b00) zero_bits = zero_bits + 1;
    end while (bits === 2'b00);
    if (zero_bits * UI < 145.0 - SETTLE || bits !== 2'b11)
      $fatal(1, "SoT sin ZERO suficiente o carriles desalineados");
    eye_active = 1;
    reference_crc = 16'hffff;
    blank_crc = 16'hffff;
    for (integer n = 0; n < words; n = n + 1) begin
      actual = (n == 0) ? 16'h0808 : 16'h0000;
      for (integer b = (n == 0) ? 4 : 0; b < 8; b = b + 1) begin
        sample_bit(bits);
        {actual[8+b], actual[b]} = bits;
      end
      if (n == 0) expected = 16'hb8b8;
      else if (n == 1) expected = (kind == 0) ? 16'h0001 : 16'h0021;
      else if (n == 2) expected = (kind == 0) ? 16'h0700 : 16'h1200;
      else if (kind != 2) begin
        case (n)
          3: expected = 16'h0031;
          4: expected = 16'h0100;
          5: expected = 16'h0f08;
          6: expected = 16'h010f;
          default: $fatal(1, "Palabra inesperada en blanking vertical");
        endcase
      end else if (n == 3) expected = 16'h4419;
      else if (n == 4) expected = 16'h1300;
      else if (n < rgb_header - 1) begin
        expected = 0;
        blank_crc = crc_msb_byte(crc_msb_byte(blank_crc, actual[7:0]), actual[15:8]);
      end else if (n == rgb_header - 1) expected = reflect16(blank_crc);
      else if (n == rgb_header) expected = 16'h703e;
      else if (n == rgb_header + 1) expected = 16'h1308;
      else if (n == rgb_crc) expected = reflect16(reference_crc);
      else if (n == rgb_crc + 1) expected = 16'h0f08;
      else if (n == rgb_crc + 2) expected = 16'h010f;
      else begin
        offset = 2 * (n - rgb_header - 2);
        expected = actual;
        if (captured_words < 777600) begin
          $fwrite(capture_fd, "%04h\n", actual);
          captured_words = captured_words + 1;
          if (captured_words == 6480 && $test$plusargs("waves")) $dumpoff;
        end
        reference_crc = crc_msb_byte(crc_msb_byte(reference_crc, actual[7:0]), actual[15:8]);
      end
      if (actual !== expected)
        $fatal(1, "tipo %0d palabra %0d: pads %04h, esperado %04h", kind, n, actual, expected);
    end
    eye_active = 0;
    // sample_bit vuelve tras la guarda cuando se verifica el ojo; referir
    // los tiempos de cierre al flanco real de muestreo, no al retorno.
    last_crc = $realtime - ($test$plusargs("check_eye") ? (EYE_GUARD - SETTLE) : 0);
    trail = ~{actual[15], actual[7]};
    fork
      begin
        do begin
          sample_bit(bits);
          if (bits !== trail && bits !== 2'bzz)
            $fatal(1, "Trail incorrecto despues del ultimo bit de paquete");
        end while (bits !== 2'bzz);
      end
      begin
        wait ({D1_HS, D0_HS} === 4'bzzzz);
        data_off = $realtime;
      end
    join
    if (data_off - last_crc - UI < 60.0 + 4.0 * UI)
      $fatal(1, "Trail insuficiente");
  endtask

  task automatic frame_period(input integer kind, input bit initial_burst, output integer first_lp01);
    integer reads_before, delta;
    bit clock_was_running;
    @(posedge CLK_REQ);
    if (!READY || !LOCK || !INIT_DONE) $fatal(1, "Readmision sin PHY disponible");
    reads_before = total_reads;
    clock_was_running = track_clock;
    if (!clock_was_running) begin
      first_clock = 0;
      last_clock = 0;
    end
    track_clock = 1;
    delta = (kind == 2) ? RGB_PREFIX_WORDS + 2 : -1077;
    fork
      trace_frame_slots(kind == 2, initial_burst, clock_was_running, delta, first_lp01);
      decode_frame_words(kind);
    join
    if (last_clock - data_off < 60.0 + 52.0 * UI)
      $fatal(1, "CLK-POST insuficiente");
    if (total_reads - reads_before != ((kind == 2) ? 1080 : 0))
      $fatal(1, "tipo %0d: %0d lecturas inesperadas", kind, total_reads - reads_before);
  endtask

  task automatic check_frames;
    integer first, previous, frame_start, old_frame_start, reads_before, active;
    previous = -1;
    old_frame_start = -1;
    reads_before = total_reads;
    for (integer f = 0; f < 1; f = f + 1) begin
      active = 0;
      for (integer p = 0; p < FRAME_LINES; p = p + 1) begin
        frame_period(frame_kind(p), f == 0 && p == 0, first);
        if (previous >= 0 && first - previous != C_LINE)
          $fatal(1, "Cuadro %0d periodo %0d: separacion %0d, esperado %0d",
                 f, p, first - previous, C_LINE);
        previous = first;
        if (p == 0) frame_start = first;
        if (frame_kind(p) == 2) active = active + 1;
      end
      if (active != 720 || (f == 1 && frame_start - old_frame_start != FRAME_LINES * C_LINE))
        $fatal(1, "Encuadre incorrecto");
      old_frame_start = frame_start;
      $display("PASS cuadro %0d desde pads: %0d líneas, 720 RGB, CRC verificado, C_LINE=%0d",
               f, FRAME_LINES, C_LINE);
    end
    track_clock = 0;
    if (total_reads - reads_before != 720 * 1080)
      $fatal(1, "Lecturas totales incorrectas en dos cuadros");
    $display("PASS cuadro: 777600 lecturas RGB, cero en sincronismos");
  endtask

  task automatic check_first_rgb;
    integer first, previous;
    previous = -1;
    for (integer p = 0; p <= FIRST_RGB_LINE + 1; p = p + 1) begin
      frame_period(frame_kind(p), p == 0, first);
      if (previous >= 0 && first - previous != C_LINE)
        $fatal(1, "Periodo incorrecto tras rearme");
      previous = first;
    end
    track_clock = 0;
    $display("PASS cuadro: VSS, dos lineas RGB con CRC y CLK continuo entre lineas");
  endtask
