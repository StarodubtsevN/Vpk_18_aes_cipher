// ============================================================================
// tb_aes_top.sv  --  тестбенч верхнего уровня aes_top через шину Avalon-MM
//
// Сценарий (как работает ПО):
//   T0  аппаратный сброс, VERSION
//   T1  программный сброс, очистка ERROR, STATUS после инициализации
//   T2  загрузка ключа (KEY0..3, KEY_LOAD), ожидание READY
//   T3  запись 128 слов в DATA_IN (RAM), ошибок нет
//   T4  START, ожидание FULL, измерение времени
//   T5  повторный START при заполненном FIFO -> FIFO_OVERFLOW
//   T6  чтение 128 слов из DATA_OUT и сравнение с эталоном
//   T7  чтение DATA_OUT при пустом FIFO -> EMPTY_FIFO
//   T8  мягкий сброс, START без ключа -> KEY_NOT_LOADED
//   T9  запись KEY во время расширения ключа -> WRITE_WHILE_BUSY
//   T10 второй проход: START, ожидание FULL, чтение 128 слов, сравнение
//
// Метки консоли: [INFO] [TEST] [BUS ] [POLL] [MEAS] [CHK ] [ERR ] [SUM ]
// Данные (папка sim): memfile.dat (128 открытых текстов, их же читает ram.sv),
//                     expected.dat (128 эталонных шифртекстов).
// Ключ 000102..0f, блок 0 = 00112233445566778899aabbccddeeff ->
//                         69c4e0d86a7b0430d8cdb78070b4c55a (FIPS-197).
// ============================================================================
`timescale 1ns/1ps

module tb_aes_top;

    localparam int CLK_PERIOD = 20;       // 50 МГц, как CLOCK_50 на DE2-115
    localparam int N          = 128;      // слов в RAM и FIFO
    localparam [127:0] KEY    = 128'h000102030405060708090a0b0c0d0e0f;

    // Байтовые адреса регистров
    localparam [31:0] ADDR_VERSION    = 32'h00;
    localparam [31:0] ADDR_SOFT_RESET = 32'h04;
    localparam [31:0] ADDR_CONTROL    = 32'h08;
    localparam [31:0] ADDR_STATUS     = 32'h0C;
    localparam [31:0] ADDR_ERROR      = 32'h10;
    localparam [31:0] ADDR_KEY0       = 32'h20;
    localparam [31:0] ADDR_DATA_IN    = 32'h30;
    localparam [31:0] ADDR_DATA_OUT   = 32'h40;

    localparam [31:0] CMD_START    = 32'h1;
    localparam [31:0] CMD_KEY_LOAD = 32'h2;

    // STATUS: READY=b0 BUSY=b1 DONE=b2 ERR_ANY=b3 FIFO_EMPTY=b4 FULL=b5
    localparam [31:0] ST_INIT   = 32'h10;   // FIFO_EMPTY
    localparam [31:0] ST_KEY_OK = 32'h15;   // READY + DONE + FIFO_EMPTY
    localparam [31:0] ST_FULL   = 32'h25;   // READY + DONE + FULL

    // ERROR: START_WHILE_BUSY=b0 KEY_NOT_LOADED=b1 WRITE_WHILE_BUSY=b2
    //        EMPTY_FIFO=b3 FIFO_OVERFLOW=b4
    localparam [31:0] ER_KEY_NOT_LOADED   = 32'h02;
    localparam [31:0] ER_WRITE_WHILE_BUSY = 32'h04;
    localparam [31:0] ER_EMPTY_FIFO       = 32'h08;
    localparam [31:0] ER_FIFO_OVERFLOW    = 32'h10;
    localparam [31:0] ER_ALL              = 32'h1F;

    // ------------------------------------------------------------------------
    // Тактирование, сброс, шина, DUT
    // ------------------------------------------------------------------------
    logic clk   = 1'b0;
    logic rst_n = 1'b0;
    always #(CLK_PERIOD/2) clk = ~clk;

    int cyc = 0;
    always @(posedge clk) cyc <= cyc + 1;

    avalon_mm_intf avs ();

    logic o_fifo_empty;
    logic o_fifo_full;

    aes_top dut (
        .i_clk        (clk),
        .i_rst_n      (rst_n),
        .s_avalon     (avs),
        .o_fifo_empty (o_fifo_empty),
        .o_fifo_full  (o_fifo_full)
    );

    initial begin
        avs.read       = 1'b0;
        avs.write      = 1'b0;
        avs.address    = '0;
        avs.writedata  = '0;
        avs.byteenable = 4'hF;
    end

    // Данные из файлов
    logic [127:0] plain_mem [0:N-1];
    logic [127:0] exp_mem   [0:N-1];

    initial begin
        $readmemh("memfile.dat",  plain_mem);
        $readmemh("expected.dat", exp_mem);
    end

    // ------------------------------------------------------------------------
    // Счётчики
    // ------------------------------------------------------------------------
    int n_pass   = 0;
    int n_fail   = 0;
    int n_buserr = 0;
    bit bus_quiet = 1'b0;

    task automatic check(input string name, input logic cond);
        begin
            if (cond === 1'b1) begin
                n_pass = n_pass + 1;
                $display("[CHK ] PASS  %s", name);
            end else begin
                n_fail = n_fail + 1;
                $display("[CHK ] FAIL  %s", name);
            end
        end
    endtask

    task automatic check32(input string name, input [31:0] got, input [31:0] exp);
        begin
            if (got === exp) begin
                n_pass = n_pass + 1;
                $display("[CHK ] PASS  %s = 0x%08h", name, got);
            end else begin
                n_fail = n_fail + 1;
                $display("[CHK ] FAIL  %s: got 0x%08h, expected 0x%08h", name, got, exp);
            end
        end
    endtask

    // ------------------------------------------------------------------------
    // Шина Avalon-MM (ведущий). Запрос выставляется по спадающему фронту,
    // готовность и ответы читаются за 1 нс до переднего фронта.
    // ------------------------------------------------------------------------
    task automatic bus_write(input [31:0] addr, input [31:0] data);
        int waits;
        logic got;
        int guard;
        begin
            @(negedge clk);
            avs.address    = addr >> 2;
            avs.writedata  = data;
            avs.byteenable = 4'hF;
            avs.read       = 1'b0;
            avs.write      = 1'b1;
            waits = 0;
            #(CLK_PERIOD/2 - 1);
            while ((avs.waitrequest !== 1'b0) && (waits < 50)) begin
                waits = waits + 1;
                @(negedge clk);
                #(CLK_PERIOD/2 - 1);
            end
            got = (avs.writeresponsevalid === 1'b1);
            if (waits >= 50) begin
                $display("[ERR ] cyc=%0d write 0x%02h: waitrequest is never released", cyc, addr[7:0]);
                n_buserr = n_buserr + 1;
            end
            @(posedge clk);
            #1;
            avs.write = 1'b0;
            guard = 0;
            while (!got && (guard < 8)) begin
                @(negedge clk);
                #(CLK_PERIOD/2 - 1);
                got = (avs.writeresponsevalid === 1'b1);
                guard = guard + 1;
            end
            if (!got) begin
                $display("[ERR ] cyc=%0d write 0x%02h: no writeresponsevalid", cyc, addr[7:0]);
                n_buserr = n_buserr + 1;
            end
            if (!bus_quiet)
                $display("[BUS ] cyc=%0d WR 0x%02h <= 0x%08h", cyc, addr[7:0], data);
        end
    endtask

    task automatic bus_read(input [31:0] addr, output [31:0] data);
        int waits;
        int lat;
        logic ok;
        begin
            @(negedge clk);
            avs.address    = addr >> 2;
            avs.byteenable = 4'hF;
            avs.write      = 1'b0;
            avs.read       = 1'b1;
            waits = 0;
            #(CLK_PERIOD/2 - 1);
            while ((avs.waitrequest !== 1'b0) && (waits < 50)) begin
                waits = waits + 1;
                @(negedge clk);
                #(CLK_PERIOD/2 - 1);
            end
            if (waits >= 50) begin
                $display("[ERR ] cyc=%0d read 0x%02h: waitrequest is never released", cyc, addr[7:0]);
                n_buserr = n_buserr + 1;
            end
            @(posedge clk);
            #1;
            avs.read = 1'b0;
            lat = 0;
            ok  = 1'b0;
            while (!ok && (lat < 20)) begin
                @(negedge clk);
                #(CLK_PERIOD/2 - 1);
                lat = lat + 1;
                if (avs.readdatavalid === 1'b1) ok = 1'b1;
            end
            data = avs.readdata;
            if (!ok) begin
                $display("[ERR ] cyc=%0d read 0x%02h: no readdatavalid", cyc, addr[7:0]);
                n_buserr = n_buserr + 1;
            end
            if (!bus_quiet)
                $display("[BUS ] cyc=%0d RD 0x%02h => 0x%08h", cyc, addr[7:0], data);
        end
    endtask

    task automatic wait_cycles(input int n);
        begin
            repeat (n) @(posedge clk);
        end
    endtask

    // ------------------------------------------------------------------------
    // Операции ПО
    // ------------------------------------------------------------------------
    task automatic write_key(input [127:0] k);
        int i;
        begin
            for (i = 0; i < 4; i = i + 1)
                bus_write(ADDR_KEY0 + 4*i, k[32*i +: 32]);
        end
    endtask

    // Одно 128-битное слово в DATA_IN: 4 записи, младшее слово по младшему адресу
    task automatic write_block(input [127:0] b);
        int i;
        begin
            for (i = 0; i < 4; i = i + 1)
                bus_write(ADDR_DATA_IN + 4*i, b[32*i +: 32]);
        end
    endtask

    // Одно слово из DATA_OUT: 4 чтения, первое извлекает слово из FIFO
    task automatic read_block(output [127:0] b);
        int i;
        logic [31:0] w;
        begin
            for (i = 0; i < 4; i = i + 1) begin
                bus_read(ADDR_DATA_OUT + 4*i, w);
                b[32*i +: 32] = w;
            end
        end
    endtask

    // Опрос STATUS: ждём (STATUS & mask) == value
    task automatic poll_status(input [31:0] mask, input [31:0] value, input int limit,
                               output logic ok, output [31:0] last);
        int i;
        int c0;
        logic [31:0] st;
        begin
            ok  = 1'b0;
            st  = 32'h0;
            c0  = cyc;
            bus_quiet = 1'b1;
            for (i = 0; (i < limit) && !ok; i = i + 1) begin
                bus_read(ADDR_STATUS, st);
                if ((st & mask) === value) ok = 1'b1;
            end
            bus_quiet = 1'b0;
            last = st;
            $display("[POLL] (STATUS & 0x%08h) == 0x%08h %s: polls %0d, cycles %0d, STATUS=0x%08h",
                     mask, value, ok ? "met" : "NOT MET (timeout)", i, cyc - c0, st);
        end
    endtask

    task automatic fill_ram;
        int k;
        begin
            bus_quiet = 1'b1;
            for (k = 0; k < N; k = k + 1)
                write_block(plain_mem[k]);
            bus_quiet = 1'b0;
        end
    endtask

    // Читает 128 слов и сравнивает с эталоном
    task automatic read_and_check(input string tag);
        int k;
        int bad;
        logic [127:0] r;
        begin
            bad = 0;
            bus_quiet = 1'b1;
            for (k = 0; k < N; k = k + 1) begin
                read_block(r);
                if (r !== exp_mem[k]) begin
                    bad = bad + 1;
                    if (bad <= 5) begin
                        $display("[CHK ]       word %0d: got %032h", k, r);
                        $display("[CHK ]       word %0d: exp %032h", k, exp_mem[k]);
                    end
                end
            end
            bus_quiet = 1'b0;
            if (bad == 0) begin
                n_pass = n_pass + 1;
                $display("[CHK ] PASS  %s: 128 words match expected.dat", tag);
            end else begin
                n_fail = n_fail + 1;
                $display("[CHK ] FAIL  %s: %0d of 128 words differ", tag, bad);
            end
        end
    endtask

    // ------------------------------------------------------------------------
    // Измерения (по спадающему фронту)
    // ------------------------------------------------------------------------
    int m_start, m_first_valid, m_last_valid, m_full, m_wr_cnt;

    task automatic meas_reset;
        begin
            m_start = -1; m_first_valid = -1; m_last_valid = -1; m_full = -1; m_wr_cnt = 0;
        end
    endtask

    initial meas_reset;

    always @(negedge clk) begin
        if (dut.cmd_start === 1'b1 && m_start < 0) m_start = cyc;
        if (dut.cipher_valid === 1'b1) begin
            if (m_first_valid < 0) m_first_valid = cyc;
            m_last_valid = cyc;
            m_wr_cnt = m_wr_cnt + 1;
        end
        if (dut.fifo_full === 1'b1 && m_full < 0 && m_start >= 0) m_full = cyc;
    end

    task automatic print_meas;
        begin
            $display("[MEAS] cmd_start pulse        : cyc %0d", m_start);
            $display("[MEAS] first cipher_valid     : %0d cycles after START (expected about 128+...; latency 40 after first RAM word)", m_first_valid - m_start);
            $display("[MEAS] last  cipher_valid     : %0d cycles after START", m_last_valid - m_start);
            $display("[MEAS] FIFO full (FULL=1)     : %0d cycles after START", m_full - m_start);
            $display("[MEAS] words written to FIFO  : %0d (expected %0d)", m_wr_cnt, N);
            check32("MEAS FIFO write count", m_wr_cnt, N);
            check32("MEAS last cipher_valid -> FULL (cycles)", m_full - m_last_valid, 1);
        end
    endtask

    // ------------------------------------------------------------------------
    // Сценарий
    // ------------------------------------------------------------------------
    logic [31:0] v;
    logic        ok;
    logic [31:0] last;
    logic [127:0] r;

    initial begin
        $display("[INFO] ===== tb_aes_top: aes_top check (register map v2, Avalon-MM) =====");
        $display("[INFO] clock %0d ns, RAM = FIFO = %0d words x 128 bit", CLK_PERIOD, N);
        $display("[INFO] key = %032h", KEY);

        // ===================================================================
        $display("[TEST] T0: hardware reset, VERSION");
        // ===================================================================
        rst_n = 1'b0;
        wait_cycles(8);
        rst_n = 1'b1;
        wait_cycles(6);
        bus_read(ADDR_VERSION, v);
        check32("T0 VERSION", v, 32'h0002_0000);

        // ===================================================================
        $display("[TEST] T1: software init: SOFT_RESET 1 -> 0, clear ERROR");
        // ===================================================================
        bus_write(ADDR_SOFT_RESET, 32'h1);
        wait_cycles(4);
        bus_write(ADDR_SOFT_RESET, 32'h0);
        wait_cycles(4);
        bus_write(ADDR_ERROR, ER_ALL);
        wait_cycles(3);
        bus_read(ADDR_ERROR, v);
        check32("T1 ERROR after clear", v, 32'h0);
        bus_read(ADDR_STATUS, v);
        check32("T1 STATUS after init (FIFO_EMPTY only)", v, ST_INIT);

        // ===================================================================
        $display("[TEST] T2: key load");
        // ===================================================================
        write_key(KEY);
        bus_write(ADDR_CONTROL, CMD_KEY_LOAD);
        wait_cycles(3);
        poll_status(32'h03, 32'h01, 300, ok, last);      // READY=1, BUSY=0
        check("T2 READY=1 and BUSY=0 reached", ok);
        bus_read(ADDR_STATUS, v);
        check32("T2 STATUS after key load", v, ST_KEY_OK);

        // ===================================================================
        $display("[TEST] T3: write 128 words into RAM through DATA_IN");
        // ===================================================================
        fill_ram;
        bus_read(ADDR_ERROR, v);
        check32("T3 ERROR after RAM fill", v, 32'h0);
        bus_read(ADDR_STATUS, v);
        check32("T3 STATUS after RAM fill", v, ST_KEY_OK);

        // ===================================================================
        $display("[TEST] T4: START, wait for FULL");
        // ===================================================================
        meas_reset;
        bus_write(ADDR_CONTROL, CMD_START);
        wait_cycles(3);
        poll_status(32'h22, 32'h20, 1000, ok, last);     // FULL=1, BUSY=0
        check("T4 FULL=1 and BUSY=0 reached", ok);
        bus_read(ADDR_STATUS, v);
        check32("T4 STATUS: result is in FIFO", v, ST_FULL);
        print_meas;

        // ===================================================================
        $display("[TEST] T5: START while FIFO is full (FIFO_OVERFLOW)");
        // ===================================================================
        bus_write(ADDR_CONTROL, CMD_START);
        wait_cycles(6);
        bus_read(ADDR_ERROR, v);
        check32("T5 ERROR: only FIFO_OVERFLOW", v, ER_FIFO_OVERFLOW);
        bus_read(ADDR_STATUS, v);
        check("T5 ERR_ANY=1, FULL=1, device not busy", (v[3] === 1'b1) && (v[5] === 1'b1) && (v[1] === 1'b0));
        bus_write(ADDR_ERROR, ER_FIFO_OVERFLOW);
        wait_cycles(3);
        bus_read(ADDR_ERROR, v);
        check32("T5 ERROR after clear", v, 32'h0);

        // ===================================================================
        $display("[TEST] T6: read 128 words from DATA_OUT");
        // ===================================================================
        read_and_check("T6 first pass");
        bus_read(ADDR_STATUS, v);
        check32("T6 STATUS after reading everything", v, ST_KEY_OK);
        bus_read(ADDR_ERROR, v);
        check32("T6 ERROR after reading", v, 32'h0);

        // ===================================================================
        $display("[TEST] T7: read DATA_OUT with empty FIFO (EMPTY_FIFO)");
        // ===================================================================
        bus_read(ADDR_DATA_OUT, v);
        wait_cycles(3);
        bus_read(ADDR_ERROR, v);
        check32("T7 ERROR: only EMPTY_FIFO", v, ER_EMPTY_FIFO);
        bus_write(ADDR_ERROR, ER_EMPTY_FIFO);
        wait_cycles(3);

        // ===================================================================
        $display("[TEST] T8: soft reset, START without key (KEY_NOT_LOADED)");
        // ===================================================================
        bus_write(ADDR_SOFT_RESET, 32'h1);
        wait_cycles(4);
        bus_write(ADDR_SOFT_RESET, 32'h0);
        wait_cycles(4);
        bus_read(ADDR_STATUS, v);
        check32("T8 STATUS after SOFT_RESET: key cleared", v, ST_INIT);
        bus_write(ADDR_CONTROL, CMD_START);
        wait_cycles(6);
        bus_read(ADDR_ERROR, v);
        check32("T8 ERROR: only KEY_NOT_LOADED", v, ER_KEY_NOT_LOADED);
        bus_write(ADDR_ERROR, ER_ALL);
        wait_cycles(3);

        // ===================================================================
        $display("[TEST] T9: KEY write during key schedule (WRITE_WHILE_BUSY)");
        // ===================================================================
        write_key(KEY);
        bus_write(ADDR_CONTROL, CMD_KEY_LOAD);
        wait_cycles(4);
        bus_write(ADDR_KEY0, KEY[31:0]);
        wait_cycles(3);
        bus_read(ADDR_ERROR, v);
        check32("T9 ERROR: only WRITE_WHILE_BUSY", v, ER_WRITE_WHILE_BUSY);
        poll_status(32'h03, 32'h01, 300, ok, last);
        check("T9 key schedule completed", ok);
        bus_write(ADDR_ERROR, ER_ALL);
        wait_cycles(3);

        // ===================================================================
        $display("[TEST] T10: second pass (RAM keeps data after soft reset)");
        // ===================================================================
        meas_reset;
        bus_write(ADDR_CONTROL, CMD_START);
        wait_cycles(3);
        poll_status(32'h22, 32'h20, 1000, ok, last);
        check("T10 FULL=1 reached", ok);
        print_meas;
        read_and_check("T10 second pass");
        bus_read(ADDR_ERROR, v);
        check32("T10 ERROR at the end", v, 32'h0);

        // ===================================================================
        $display("[SUM ] ============================================================");
        $display("[SUM ] checks PASS=%0d  FAIL=%0d  bus errors=%0d", n_pass, n_fail, n_buserr);
        if ((n_fail == 0) && (n_buserr == 0))
            $display("[SUM ] RESULT: PASS");
        else
            $display("[SUM ] RESULT: FAILED (search the log for FAIL and ERR lines)");
        $display("[SUM ] Send the WHOLE log (console or the transcript file).");
        $stop;
    end

    // Сторожевой таймер
    initial begin
        #(CLK_PERIOD * 400000);
        $display("[ERR ] WATCHDOG: test hung (cyc=%0d). Send the log.", cyc);
        $stop;
    end

endmodule
