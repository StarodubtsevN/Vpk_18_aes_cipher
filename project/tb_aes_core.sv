`timescale 1ns / 1ps

// ============================================================================
// Тестбенч потокового ядра aes_core.
//
// Данные берутся из файлов (их создаёт gen_memfile.py):
//   memfile.dat  - 128 открытых текстов (блок 0 = вектор FIPS-197 C.1)
//   expected.dat - 128 ожидаемых шифртекстов
//
// Проверки:
//   1) загрузка ключа
//   2) фаза 1: 128 блоков подряд, на каждом такте новый блок
//   3) фаза 2: те же 128 блоков с паузами между ними (и мусором на i_data)
//   4) в обеих фазах: блоки на выходе в том же порядке, ровно 128 штук,
//      задержка от первого входа до первого выхода равна LATENCY
// Для первого блока печатается состояние после каждого раунда.
// ============================================================================
module tb_aes_core;

    localparam int N       = 128;   // число блоков (глубина RAM)
    localparam int LATENCY = 40;    // ожидаемая задержка конвейера, такты
    localparam logic [127:0] KEY = 128'h000102030405060708090a0b0c0d0e0f;

    logic         clk;
    logic         rst;
    logic         key_load;
    logic [127:0] key;
    logic         key_ready;
    logic         i_valid;
    logic [127:0] i_data;
    logic         o_valid;
    logic [127:0] o_data;

    logic [127:0] plain_mem [0:N-1];
    logic [127:0] exp_mem   [0:N-1];

    int  errors;
    int  out_cnt;
    int  cycle;
    int  t_first_in;
    int  t_first_out;
    int  r;
    int  k;
    bit  trace_en;

    aes_core dut (
        .clk      (clk),
        .rst      (rst),
        .key_load (key_load),
        .key      (key),
        .key_ready(key_ready),
        .i_valid  (i_valid),
        .i_data   (i_data),
        .o_valid  (o_valid),
        .o_data   (o_data)
    );

    // Тактовый сигнал 100 МГц
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Сторожевой таймер: если тест завис, выходим
    initial begin
        #400000;
        $display("TIMEOUT: test hung");
        $finish;
    end

    // Загрузка данных из файлов
    initial begin
        $readmemh("memfile.dat",  plain_mem);
        $readmemh("expected.dat", exp_mem);
    end

    // ------------------------------------------------------------------
    // Монитор: на каждом фронте смотрит входы и выходы ядра.
    // Значения читаются до обновления регистров ядра.
    // ------------------------------------------------------------------
    always @(posedge clk) begin
        if (!rst) begin
            if (i_valid && (t_first_in < 0))
                t_first_in = cycle;

            // Состояние после раундов 0..9 для первого блока.
            // st[r] становится валидным через (1 + 4*r) тактов после входа.
            if (trace_en && (t_first_in >= 0)) begin
                for (r = 0; r <= 9; r = r + 1)
                    if ((cycle - t_first_in) == (1 + 4*r))
                        $display("  after round %2d = %h", r, dut.u_cipher.st[r]);
            end

            if (o_valid) begin
                if (t_first_out < 0)
                    t_first_out = cycle;

                if (out_cnt < N) begin
                    if (trace_en && (out_cnt == 0))
                        $display("  after round 10 = %h", o_data);
                    if (o_data !== exp_mem[out_cnt]) begin
                        $display("ERROR: block %0d: got %h, expected %h",
                                 out_cnt, o_data, exp_mem[out_cnt]);
                        errors = errors + 1;
                    end
                end else begin
                    $display("ERROR: extra output block %0d", out_cnt);
                    errors = errors + 1;
                end
                out_cnt = out_cnt + 1;
            end
        end
        cycle = cycle + 1;
    end

    // ------------------------------------------------------------------
    // Задачи
    // ------------------------------------------------------------------

    // Подать один блок на один такт
    task automatic send_block(input logic [127:0] d);
        begin
            i_valid = 1'b1;
            i_data  = d;
            @(posedge clk); #1;
        end
    endtask

    // Пауза на n тактов: valid = 0, на i_data мусор
    task automatic idle(input int n);
        begin
            i_valid = 1'b0;
            i_data  = {4{32'hDEADBEEF}};
            repeat (n) begin
                @(posedge clk); #1;
            end
        end
    endtask

    // Проверка итогов фазы
    task automatic check_phase(input string name);
        begin
            if (out_cnt != N) begin
                $display("ERROR: %s: received %0d blocks, expected %0d", name, out_cnt, N);
                errors = errors + 1;
            end else begin
                $display("%s: %0d blocks OK", name, out_cnt);
            end
            $display("%s: latency = %0d cycles (expected %0d)",
                     name, t_first_out - t_first_in, LATENCY);
            if ((t_first_out - t_first_in) != LATENCY) begin
                $display("ERROR: %s: wrong latency", name);
                errors = errors + 1;
            end
        end
    endtask

    // ------------------------------------------------------------------
    // Основной сценарий
    // ------------------------------------------------------------------
    initial begin
        errors      = 0;
        out_cnt     = 0;
        cycle       = 0;
        t_first_in  = -1;
        t_first_out = -1;
        trace_en    = 1'b0;
        rst         = 1'b1;
        key_load    = 1'b0;
        key         = 128'd0;
        i_valid     = 1'b0;
        i_data      = 128'd0;

        // Сброс
        repeat (4) @(posedge clk);
        #1 rst = 1'b0;

        // Загрузка ключа: импульс key_load, ждём key_ready
        @(posedge clk); #1;
        key      = KEY;
        key_load = 1'b1;
        @(posedge clk); #1;
        key_load = 1'b0;
        wait (key_ready == 1'b1);
        @(posedge clk); #1;
        $display("Key loaded, key_ready = 1");

        // Фаза 1: 128 блоков подряд
        $display("--- Phase 1: 128 blocks back-to-back ---");
        out_cnt     = 0;
        t_first_in  = -1;
        t_first_out = -1;
        trace_en    = 1'b1;
        for (k = 0; k < N; k = k + 1)
            send_block(plain_mem[k]);
        idle(0);
        repeat (LATENCY + 10) @(posedge clk);
        #1;
        trace_en = 1'b0;
        check_phase("Phase 1");

        // Фаза 2: те же блоки с паузами
        $display("--- Phase 2: 128 blocks with gaps ---");
        out_cnt     = 0;
        t_first_in  = -1;
        t_first_out = -1;
        for (k = 0; k < N; k = k + 1) begin
            idle($urandom_range(0, 2));
            send_block(plain_mem[k]);
        end
        idle(0);
        repeat (LATENCY + 10) @(posedge clk);
        #1;
        check_phase("Phase 2");

        if (errors == 0)
            $display("ALL TESTS PASSED");
        else
            $display("ERRORS: %0d", errors);

        $finish;
    end

endmodule
