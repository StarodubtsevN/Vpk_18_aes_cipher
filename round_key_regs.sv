// ============================================================================
// round_key_regs - раундовые ключи Key[0] ... Key[10] в регистрах.
//
// В конвейере каждая ступень работает со своим раундовым ключом одновременно
// с остальными, поэтому все 11 ключей должны быть доступны параллельно.
// У блочной памяти всего два порта, поэтому ключи хранятся в регистрах:
// 11 * 128 = 1408 триггеров.
//
// Запись по одному ключу (со стороны key_schedule): we, waddr, wdata.
// Выход: Key[r] = round_keys[128*r +: 128], Key[0] - младшие биты.
// Данные не сбрасываются.
// ============================================================================
module round_key_regs (
    input  logic          clk,

    input  logic          we,
    input  logic [3:0]    waddr,
    input  logic [127:0]  wdata,

    output wire  [1407:0] round_keys
);

    genvar k;
    generate
        for (k = 0; k < 11; k = k + 1) begin : key_reg
            logic [127:0] key_q;

            always_ff @(posedge clk) begin
                if (we && (waddr == k))
                    key_q <= wdata;
            end

            assign round_keys[128*k +: 128] = key_q;
        end
    endgenerate

endmodule
