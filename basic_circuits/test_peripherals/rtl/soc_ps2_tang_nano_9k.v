module soc_ps2_tang_nano_9k(
    input clk27,
    input rst_n,
    input ps2_clk,
    input ps2_dat,
    input RXD,
    output TXD
);

    SOC #(
        .UART_CLK_FREQ(27000000)
    ) soc_0 (
        .clk(clk27),
        .resetn(rst_n),
        .LEDS(),
        .RXD(RXD),
        .TXD(TXD),
        .interrupt_request(1'b0),
        .LP_CLK(),
        .LATCH(),
        .NOE(),
        .ROW(),
        .RGB0(),
        .RGB1(),
        .data_ps2(ps2_dat),
        .clk_ps2(ps2_clk)
    );

endmodule
