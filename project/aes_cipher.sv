module aes_cipher (
    input  logic          clk,
    input  logic          rst,

    input  logic          i_valid,
    input  logic [127:0]  i_data,

    input  logic [1407:0] round_keys,

    output logic          o_valid,
    output logic [127:0]  o_data
);

    localparam int LATENCY = 40;

    logic [127:0] st [0:10];     // состояние после каждого раунда
    logic [127:0] ark0_out;      // выход начального AddRoundKey

    // Начальный AddRoundKey с Key[0] и регистр
    add_round_key u_ark0 (
        .state_in (i_data),
        .round_key(round_keys[127:0]),
        .state_out(ark0_out)
    );
    pipe_reg #(.W(128)) u_reg0 (.clk(clk), .d(ark0_out), .q(st[0]));

    // Раунды 1..9
    genvar r;
    generate
        for (r = 1; r <= 9; r = r + 1) begin : round_gen
            aes_round u_round (
                .clk      (clk),
                .state_in (st[r-1]),
                .round_key(round_keys[128*r +: 128]),
                .state_out(st[r])
            );
        end
    endgenerate

    // Раунд 10 (без MixColumns)
    aes_last_round u_last_round (
        .clk      (clk),
        .state_in (st[9]),
        .round_key(round_keys[1280 +: 128]),
        .state_out(st[10])
    );

    assign o_data = st[10];

    // Линия valid: LATENCY регистров, как и у данных
    valid_delay #(.N(LATENCY)) u_valid_delay (
        .clk    (clk),
        .rst    (rst),
        .i_valid(i_valid),
        .o_valid(o_valid)
    );

endmodule
