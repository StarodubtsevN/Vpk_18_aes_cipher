// ============================================================================
// aes_ctrl.sv  --  управление ip-блоком AES-128
//                  RAM -> aes_core (конвейер) -> FIFO
//
// Команды приходят из регистров импульсом в 1 такт:
//   i_cmd_key_load : расширить ключ. Принимается только в IDLE.
//   i_cmd_start    : прочитать RAM (128 слов, адреса 0..127) потоком в ядро.
//                    Принимается только в IDLE при загруженном ключе и пустом FIFO.
//   i_data_wr      : софт записал 128-битное слово в DATA_IN (импульс swmod).
//                    Через такт слово пишется в RAM, адрес записи растёт сам.
//   i_data_rd      : софт начал чтение DATA_OUT (импульс swacc), слово
//                    извлекается из FIFO.
//
// Состояния:
//   S_IDLE : ждём команду
//   S_KEY  : идёт расширение ключа, ждём key_ready ядра
//   S_RUN  : 128 тактов выдаём адрес 0..127 в RAM; данные RAM приходят на
//            следующий такт и идут в ядро вместе с valid (o_core_valid)
//   S_WAIT : все слова ушли из RAM, ждём, пока последнее слово окажется
//            в FIFO (FIFO полон); прошло латентность ядра (40 тактов) после выдачи
//
// Сброс: синхронный, active high, сбрасывает только логику управления.
// ============================================================================
module aes_ctrl (
    input  logic       clk,
    input  logic       rst,

    // команды и события из регистров
    input  logic       i_cmd_key_load,
    input  logic       i_cmd_start,
    input  logic       i_key_wr,
    input  logic       i_data_wr,
    input  logic       i_data_rd,

    // ядро
    output logic       o_key_load,
    input  logic       i_key_ready,
    output logic       o_core_valid,

    // RAM
    output logic       o_ram_wren,
    output logic [6:0] o_ram_waddr,
    output logic [6:0] o_ram_raddr,

    // FIFO
    output logic       o_fifo_rd_en,
    input  logic       i_fifo_empty,
    input  logic       i_fifo_full,

    // в регистры: статус
    output logic       o_ready,
    output logic       o_busy,
    output logic       o_done,

    // в регистры: ошибки (импульсы 1 такт)
    output logic       o_err_start_busy,
    output logic       o_err_key_not_loaded,
    output logic       o_err_write_busy,
    output logic       o_err_empty_fifo,
    output logic       o_err_fifo_overflow
);

    typedef enum logic [1:0] {
        S_IDLE = 2'd0,
        S_KEY  = 2'd1,
        S_RUN  = 2'd2,
        S_WAIT = 2'd3
    } state_t;

    state_t      state;
    logic [6:0]  raddr;       // адрес чтения RAM
    logic [6:0]  waddr;       // адрес записи RAM
    logic        key_ok;      // ключ загружен
    logic        done_r;      // операция завершена
    logic        run_d;       // S_RUN, задержанный на 1 такт (латентность RAM)
    logic        wr_pend;     // DATA_IN записан, слово уходит в RAM на этом такте

    logic        idle;
    logic        start_ok;    // команда START принимается

    assign idle     = (state == S_IDLE);
    assign start_ok = idle && i_cmd_start && !i_cmd_key_load && key_ok && i_fifo_empty;

    // ------------------------------------------------------------------------
    // Автомат
    // ------------------------------------------------------------------------
    always_ff @(posedge clk) begin
        if (rst) begin
            state <= S_IDLE;
        end else begin
            case (state)
                S_IDLE: begin
                    if (i_cmd_key_load)
                        state <= S_KEY;
                    else if (start_ok)
                        state <= S_RUN;
                end

                S_KEY: begin
                    if (i_key_ready)
                        state <= S_IDLE;
                end

                S_RUN: begin
                    if (raddr == 7'd127)
                        state <= S_WAIT;
                end

                S_WAIT: begin
                    if (i_fifo_full)
                        state <= S_IDLE;
                end

                default: begin
                    state <= S_IDLE;
                end
            endcase
        end
    end

    // Ключ загружен
    always_ff @(posedge clk) begin
        if (rst) begin
            key_ok <= 1'b0;
        end else begin
            case (state)
                S_IDLE: begin
                    if (i_cmd_key_load)
                        key_ok <= 1'b0;
                end

                S_KEY: begin
                    if (i_key_ready)
                        key_ok <= 1'b1;
                end

                default: ;
            endcase
        end
    end

    // Операция завершена
    always_ff @(posedge clk) begin
        if (rst) begin
            done_r <= 1'b0;
        end else begin
            case (state)
                S_IDLE: begin
                    if (i_cmd_key_load || start_ok)
                        done_r <= 1'b0;
                end

                S_KEY: begin
                    if (i_key_ready)
                        done_r <= 1'b1;
                end

                S_WAIT: begin
                    if (i_fifo_full)
                        done_r <= 1'b1;
                end

                default: ;
            endcase
        end
    end

    // ------------------------------------------------------------------------
    // Чтение RAM: адрес 0..127 в S_RUN, вне S_RUN адрес 0
    // ------------------------------------------------------------------------
    always_ff @(posedge clk) begin
        if (rst) begin
            raddr <= 7'd0;
        end else begin
            case (state)
                S_RUN:   raddr <= raddr + 7'd1;
                default: raddr <= 7'd0;
            endcase
        end
    end

    // valid данных RAM: S_RUN, задержанный на 1 такт
    always_ff @(posedge clk) begin
        if (rst) begin
            run_d <= 1'b0;
        end else begin
            run_d <= (state == S_RUN);
        end
    end

    // ------------------------------------------------------------------------
    // Запись в RAM: через такт после записи старшего слова DATA_IN.
    // Только в IDLE (во время работы RAM не изменяется).
    // ------------------------------------------------------------------------
    always_ff @(posedge clk) begin
        if (rst) begin
            wr_pend <= 1'b0;
        end else begin
            wr_pend <= i_data_wr;
        end
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            waddr <= 7'd0;
        end else begin
            if (o_ram_wren)
                waddr <= waddr + 7'd1;
        end
    end

    // ------------------------------------------------------------------------
    // Выходы
    // ------------------------------------------------------------------------
    assign o_key_load   = idle && i_cmd_key_load;
    assign o_core_valid = run_d;

    assign o_ram_wren   = wr_pend && idle;
    assign o_ram_waddr  = waddr;
    assign o_ram_raddr  = raddr;

    assign o_fifo_rd_en = i_data_rd && !i_fifo_empty;

    assign o_ready      = key_ok && idle;
    assign o_busy       = !idle;
    assign o_done       = done_r;

    // Ошибки
    assign o_err_start_busy     = i_cmd_start && !idle;
    assign o_err_key_not_loaded = i_cmd_start && idle && !i_cmd_key_load && !key_ok;
    assign o_err_fifo_overflow  = i_cmd_start && idle && !i_cmd_key_load && key_ok && !i_fifo_empty;
    assign o_err_write_busy     = (i_key_wr || i_data_wr || i_cmd_key_load) && !idle;
    assign o_err_empty_fifo     = i_data_rd && i_fifo_empty;

endmodule
