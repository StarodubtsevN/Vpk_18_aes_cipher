// ============================================================================
// aes_cipher - потоковое (конвейерное) шифрование AES-128.
//
// Все 10 раундов развёрнуты. На каждом такте на вход можно подавать новый
// блок, на выходе блоки идут в том же порядке с задержкой LATENCY тактов.
//
//   i_data -> AddRoundKey(Key[0]) -> reg  = st[0]
//          -> раунд 1 (4 такта)           = st[1]
//          -> ...
//          -> раунд 9 (4 такта)           = st[9]
//          -> раунд 10 без MixColumns (3 такта) = st[10] = o_data
//
// Линия valid идёт параллельно данным через сдвиговый регистр valid_delay.
// st[r] - состояние после раунда r (удобно смотреть в волнах).
//
// Задержка: 1 + 9*4 + 3 = 40 тактов.
//
// Раундовые ключи приходят одной шиной round_keys[1407:0]:
//   Key[r] = round_keys[128*r +: 128],  Key[0] - младшие биты.
// Ключи должны быть неизменны, пока по конвейеру идут блоки.
// ============================================================================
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
