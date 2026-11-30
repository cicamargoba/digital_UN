// Extensión del banco del PR #11. El receptor usa exclusivamente los
  // pads modelados para reconstruir los bytes; las señales lógicas solo
  // sirven para comprobar flancos de petición, lectura y rearme.
  localparam realtime UI = BYTE_PERIOD / 8.0, SETTLE = 0.010;
  localparam realtime EYE_GUARD = 0.5;
  localparam [1:0] PAD_Z = 2'bzz;
  integer total_reads = 0;
  bit track_clock = 0;
  realtime first_clock, last_clock, data_off, last_crc;
  reg prev_clock = 1'bz;
  bit eye_active = 0;
  realtime last_data_change0, last_data_change1;
  always @(D0_HS) last_data_change0 = $realtime;
  always @(D1_HS) last_data_change1 = $realtime;

  always @(negedge CLK_BYTE) if (VID_RD) total_reads <= total_reads + 1;

  task automatic check_pair(input [1:0] lp, hs);
    if (hs !== PAD_Z &&
        (lp !== 2'b00 || (hs !== 2'b01 && hs !== 2'b10)))
      $fatal(1, "Par incompatible: LP=%b HS=%b en %0.3f ns", lp, hs, $realtime);
  endtask

  always @(D0_LP or D1_LP or CLK_LP or D0_HS or D1_HS or CLK_HS_PAD or INIT_DONE or unexpected_init_hs) begin
    #(SETTLE);
    check_pair(D0_LP, D0_HS);
    check_pair(D1_LP, D1_HS);
    check_pair(CLK_LP, CLK_HS_PAD);
    if (!INIT_DONE && unexpected_init_hs)
      $fatal(1, "Excitación diferencial antes de END");
  end

  always @(CLK_HS_PAD[1]) begin
    if (track_clock) begin
      case (CLK_HS_PAD[1])
        1'b0: if (prev_clock === 1'b1) begin
          if ($realtime - last_clock < UI - SETTLE ||
              $realtime - last_clock > UI + SETTLE)
            $fatal(1, "Pulso alto recortado o extendido en CLK");
          last_clock = $realtime;
        end
        1'b1: begin
          if (prev_clock !== 1'b0)
            $fatal(1, "CLK se habilitó en alto");
          if (first_clock == 0) first_clock = $realtime;
          else if ($realtime - last_clock < UI - SETTLE ||
                   $realtime - last_clock > UI + SETTLE)
            $fatal(1, "Hueco o pulso bajo incorrecto en CLK");
          last_clock = $realtime;
        end
        1'bz: begin
          if (prev_clock !== 1'b0) $fatal(1, "CLK se aisló en alto");
        end
        default: $fatal(1, "Nivel desconocido en CLK");
      endcase
    end
    prev_clock = CLK_HS_PAD[1];
  end


  task automatic sample_bit(output reg [1:0] bits);
    realtime sample_edge, change0, change1;
    @(CLK_HS_PAD[1]);
    sample_edge = $realtime;
    #(SETTLE);
    if (CLK_HS_PAD === PAD_Z)
      $fatal(1, "Se retiró CLK antes de terminar los datos");
    bits = {D1_HS[1], D0_HS[1]};
    if (eye_active && $test$plusargs("check_eye")) begin
      change0 = last_data_change0;
      change1 = last_data_change1;
      // Guarda diagnóstica para el modelo, no requisito certificado del LCD.
      if (sample_edge - change0 < EYE_GUARD || sample_edge - change1 < EYE_GUARD)
        $fatal(1, "Sin margen antes de CLK: D0=%0.3f ns D1=%0.3f ns",
               sample_edge - change0, sample_edge - change1);
      #(EYE_GUARD - SETTLE);
      if (last_data_change0 != change0 || last_data_change1 != change1)
        $fatal(1, "Transicion dentro de %0.2f ns despues de CLK", EYE_GUARD);
    end
  endtask

  `include "supervised_link.vh"
