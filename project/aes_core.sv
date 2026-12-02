// ============================================================================
// aes_core - вычислительное ядро ip-блока: потоковое шифрование AES-128.
//
// Состав:
//   key_schedule   - расширение ключа (по команде key_load, 41 такт)
//   round_key_regs - 11 раундовых ключей в регистрах
//   aes_cipher     - конвейер из 10 раундов с линией valid
//
// Порядок работы:
//   1. key_load (импульс) + key: запускается расширение ключа,
//      по его окончании key_ready = 1.
//   2. При key_ready = 1 на вход подаются блоки: i_valid = 1 и i_data.
//      Можно подавать каждый такт подряд или с паузами.
//   3. Через 40 тактов блоки выходят на o_data с o_valid = 1 в том же порядке.
//
// Ключ нельзя менять (key_load), пока по конвейеру идут блоки.
// ============================================================================
module aes_core (
    input  logic         clk,
    input  logic         rst,

    // загрузка ключа
    input  logic         key_load,
    input  logic [127:0] key,
    output logic         key_ready,

    // входной поток блоков
    input  logic         i_valid,
    input  logic [127:0] i_data,

    // выходной поток блоков
    output logic         o_valid,
    output logic [127:0] o_data
);

    logic         mem_we;
    logic [3:0]   mem_waddr;
    logic [127:0] mem_wdata;
    wire  [1407:0] round_keys;

    key_schedule u_key_schedule (
        .clk      (clk),
        .rst      (rst),
        .start    (key_load),
        .key      (key),
        .ready    (key_ready),
        .mem_we   (mem_we),
        .mem_waddr(mem_waddr),
        .mem_wdata(mem_wdata)
    );

    round_key_regs u_round_key_regs (
        .clk       (clk),
        .we        (mem_we),
        .waddr     (mem_waddr),
        .wdata     (mem_wdata),
        .round_keys(round_keys)
    );

    aes_cipher u_cipher (
        .clk       (clk),
        .rst       (rst),
        .i_valid   (i_valid),
        .i_data    (i_data),
        .round_keys(round_keys),
        .o_valid   (o_valid),
        .o_data    (o_data)
    );

endmodule
