// ============================================================================
// aes_top.sv  --  верхний уровень ip-блока AES-128 (шифрование)
//
//   Avalon-MM --> aes_regs_wrapper (PeakRDL)
//                    | KEY0..3   --> aes_core (расширение ключа + конвейер)
//                    | DATA_IN   --> RAM (128 слов x 128 бит), запись по порядку
//                    |                  | чтение 0..127 потоком
//                    |                  v
//                    |              aes_core (конвейер, 40 тактов) --> FIFO
//                    <-- DATA_OUT <------------------------------------+
//                    <-- STATUS / ERROR <---- aes_ctrl
//
// Сбросы:
//   1. аппаратный i_rst_n (кнопка, active low): синхронизируется двумя
//      триггерами; сбрасывает регистровое пространство и всё остальное;
//   2. программный SOFT_RESET: вместе с аппаратным (ИЛИ) сбрасывает ТОЛЬКО
//      логику управления: автомат, valid ядра, указатели FIFO. Данные
//      (RAM, ключ, DATA_IN) не сбрасываются.
//   Объединённый сброс rst_core регистровый (без глитчей), т.к. FIFO имеет
//   асинхронный сброс.
//
// Порядок для ПО:
//   1. SOFT_RESET = 1, затем 0; ERROR <- 0x1F;
//   2. KEY0..3, CONTROL.KEY_LOAD, ждать STATUS.READY;
//   3. DATA_IN x 128 слов (по 4 записи по 32 бита);
//   4. CONTROL.START, ждать STATUS.FULL;
//   5. DATA_OUT x 128 слов (по 4 чтения по 32 бита).
//
// Файлы ram.sv и fifo_fwft.sv из первой части курса, без изменений.
// ============================================================================
module aes_top #(
    parameter [31:0] VERSION_VAL = 32'h0002_0000
) (
    input  logic         i_clk,
    input  logic         i_rst_n,        // аппаратный сброс, active low

    avalon_mm_intf.agent s_avalon,       // шина Avalon-MM (Nios / тестбенч)

    output logic         o_fifo_empty,   // для светодиодов и отладки
    output logic         o_fifo_full
);

    // ------------------------------------------------------------------------
    // Сбросы
    // ------------------------------------------------------------------------
    logic rst_hw_n_s1;
    logic rst_hw_n_s2;
    logic rst_regs;        // active high -> регистровое пространство
    logic soft_reset;      // из регистра SOFT_RESET
    logic rst_core;        // active high: логика управления

    always_ff @(posedge i_clk) begin
        rst_hw_n_s1 <= i_rst_n;
        rst_hw_n_s2 <= rst_hw_n_s1;
    end

    assign rst_regs = ~rst_hw_n_s2;

    always_ff @(posedge i_clk) begin
        rst_core <= ~rst_hw_n_s2 | soft_reset;
    end

    // ------------------------------------------------------------------------
    // Сигналы
    // ------------------------------------------------------------------------
    // регистры <-> управление
    logic [127:0] key;
    logic         key_wr;
    logic [127:0] data_in;
    logic         data_in_wr;
    logic         data_out_rd;
    logic         cmd_key_load;
    logic         cmd_start;

    logic         ready;
    logic         busy;
    logic         done;
    logic         err_start_busy;
    logic         err_key_not_loaded;
    logic         err_write_busy;
    logic         err_empty_fifo;
    logic         err_fifo_overflow;

    // управление <-> ядро, RAM, FIFO
    logic         key_load;
    logic         key_ready;
    logic         core_valid;
    logic         ram_wren;
    logic [6:0]   ram_waddr;
    logic [6:0]   ram_raddr;
    logic [127:0] ram_q;
    logic         cipher_valid;
    logic [127:0] cipher_data;
    logic         fifo_rd_en;
    logic         fifo_empty;
    logic         fifo_full;
    logic [127:0] fifo_data;

    assign o_fifo_empty = fifo_empty;
    assign o_fifo_full  = fifo_full;

    // ------------------------------------------------------------------------
    // Регистровое пространство
    // ------------------------------------------------------------------------
    aes_regs_wrapper #(
        .VERSION_VAL (VERSION_VAL)
    ) regs_wrapper_inst (
        .clk                  (i_clk),
        .rst                  (rst_regs),
        .s_avalon             (s_avalon),
        .o_soft_reset         (soft_reset),
        .o_cmd_key_load       (cmd_key_load),
        .o_cmd_start          (cmd_start),
        .o_key                (key),
        .o_key_wr             (key_wr),
        .o_data_in            (data_in),
        .o_data_in_wr         (data_in_wr),
        .o_data_out_rd        (data_out_rd),
        .i_ready              (ready),
        .i_busy               (busy),
        .i_done               (done),
        .i_fifo_empty         (fifo_empty),
        .i_full               (fifo_full),
        .i_err_start_busy     (err_start_busy),
        .i_err_key_not_loaded (err_key_not_loaded),
        .i_err_write_busy     (err_write_busy),
        .i_err_empty_fifo     (err_empty_fifo),
        .i_err_fifo_overflow  (err_fifo_overflow),
        .i_data_out           (fifo_data)
    );

    // ------------------------------------------------------------------------
    // Управление
    // ------------------------------------------------------------------------
    aes_ctrl ctrl_inst (
        .clk                  (i_clk),
        .rst                  (rst_core),
        .i_cmd_key_load       (cmd_key_load),
        .i_cmd_start          (cmd_start),
        .i_key_wr             (key_wr),
        .i_data_wr            (data_in_wr),
        .i_data_rd            (data_out_rd),
        .o_key_load           (key_load),
        .i_key_ready          (key_ready),
        .o_core_valid         (core_valid),
        .o_ram_wren           (ram_wren),
        .o_ram_waddr          (ram_waddr),
        .o_ram_raddr          (ram_raddr),
        .o_fifo_rd_en         (fifo_rd_en),
        .i_fifo_empty         (fifo_empty),
        .i_fifo_full          (fifo_full),
        .o_ready              (ready),
        .o_busy               (busy),
        .o_done               (done),
        .o_err_start_busy     (err_start_busy),
        .o_err_key_not_loaded (err_key_not_loaded),
        .o_err_write_busy     (err_write_busy),
        .o_err_empty_fifo     (err_empty_fifo),
        .o_err_fifo_overflow  (err_fifo_overflow)
    );

    // ------------------------------------------------------------------------
    // RAM: порт A пишет DATA_IN, порт B читает (латентность 1 такт)
    // ------------------------------------------------------------------------
    ram #(
        .DATA_WIDTH (128),
        .ADDR_WIDTH (7)
    ) ram_inst (
        .clk       (i_clk),
        .wren_a    (ram_wren),
        .address_a (ram_waddr),
        .data_a    (data_in),
        .address_b (ram_raddr),
        .q_b       (ram_q)
    );

    // ------------------------------------------------------------------------
    // Ядро шифрования (потоковое, латентность 40 тактов)
    // ------------------------------------------------------------------------
    aes_core core_inst (
        .clk       (i_clk),
        .rst       (rst_core),
        .key_load  (key_load),
        .key       (key),
        .key_ready (key_ready),
        .i_valid   (core_valid),
        .i_data    (ram_q),
        .o_valid   (cipher_valid),
        .o_data    (cipher_data)
    );

    // ------------------------------------------------------------------------
    // FIFO (First Word Fall Through): результаты ядра
    // ------------------------------------------------------------------------
    fifo_fwft #(
        .DATA_WIDTH (128),
        .DEPTH      (128)
    ) fifo_inst (
        .i_clk     (i_clk),
        .i_rst     (rst_core),
        .i_wr_en   (cipher_valid),
        .i_wr_data (cipher_data),
        .i_rd_en   (fifo_rd_en),
        .o_data    (fifo_data),
        .o_empty   (fifo_empty),
        .o_full    (fifo_full)
    );

endmodule
