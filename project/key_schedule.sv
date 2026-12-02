module key_schedule (
    input  logic         clk,
    input  logic         rst,

    input  logic         start,      // импульс: начать расширение ключа
    input  logic [127:0] key,        // исходный ключ
    output logic         ready,      // 1 - все раундовые ключи записаны в память

    // порт записи в память раундовых ключей
    output logic         mem_we,
    output logic [3:0]   mem_waddr,
    output logic [127:0] mem_wdata
);

    typedef enum logic [1:0] {
        OP_IDLE = 2'd0,
        OP_LOAD = 2'd1,
        OP_STEP = 2'd2
    } op_t;

    op_t         op;                 // текущий режим работы

    logic        running;            // идёт расширение
    logic [5:0]  i;                  // номер вычисляемого слова W[i], 4..43
    logic        last_word;          // 1, когда считается последнее слово W[43]

    logic [31:0] w0, w1, w2, w3;     // окно: W[i-4], W[i-3], W[i-2], W[i-1]

    logic [31:0] rot_word;           // RotWord(W[i-1])
    logic [31:0] sub_word;           // SubWord(RotWord(W[i-1]))
    logic [7:0]  rcon;               // Rcon(i/4)
    logic [31:0] new_word;           // вычисленное W[i]

    assign last_word = (i == 6'd43);

    // ------------------------------------------------------------------
    // Выбор режима работы
    // ------------------------------------------------------------------
    always_comb begin
        case ({start, running})
            2'b10:         op = OP_LOAD;    // старт, пока не идёт расширение
            2'b01, 2'b11:  op = OP_STEP;    // расширение идёт
            default:       op = OP_IDLE;
        endcase
    end

    // ------------------------------------------------------------------
    // Вычисление нового слова
    // ------------------------------------------------------------------

    // RotWord: циклический сдвиг слова влево на байт
    assign rot_word = {w3[23:0], w3[31:24]};

    // SubWord: каждый байт слова через S-box
    sbox sb0 (.in(rot_word[31:24]), .out(sub_word[31:24]));
    sbox sb1 (.in(rot_word[23:16]), .out(sub_word[23:16]));
    sbox sb2 (.in(rot_word[15:8]),  .out(sub_word[15:8]));
    sbox sb3 (.in(rot_word[7:0]),   .out(sub_word[7:0]));

    // Rcon: константы раундов, номер = i/4 (1..10)
    always_comb begin
        case (i[5:2])
            4'd1:    rcon = 8'h01;
            4'd2:    rcon = 8'h02;
            4'd3:    rcon = 8'h04;
            4'd4:    rcon = 8'h08;
            4'd5:    rcon = 8'h10;
            4'd6:    rcon = 8'h20;
            4'd7:    rcon = 8'h40;
            4'd8:    rcon = 8'h80;
            4'd9:    rcon = 8'h1b;
            4'd10:   rcon = 8'h36;
            default: rcon = 8'h00;
        endcase
    end

    // Новое слово W[i]: каждое четвёртое считается с RotWord/SubWord/Rcon
    always_comb begin
        case (i[1:0])
            2'b00:   new_word = w0 ^ sub_word ^ {rcon, 24'h000000};
            default: new_word = w0 ^ w3;
        endcase
    end

    // ------------------------------------------------------------------
    // Запись в память раундовых ключей:
    //  - при загрузке: Key[0] = исходный ключ
    //  - когда посчитано последнее слово раундового ключа (i = 4r+3):
    //    Key[r] = {w1, w2, w3, new_word}
    // ------------------------------------------------------------------
    always_comb begin
        mem_we    = 1'b0;
        mem_waddr = 4'd0;
        mem_wdata = 128'd0;

        case (op)
            OP_LOAD: begin
                mem_we    = 1'b1;
                mem_waddr = 4'd0;
                mem_wdata = key;
            end

            OP_STEP: begin
                case (i[1:0])
                    2'b11: begin
                        mem_we    = 1'b1;
                        mem_waddr = i[5:2];
                        mem_wdata = {w1, w2, w3, new_word};
                    end
                    default: ;
                endcase
            end

            default: ;
        endcase
    end

    // ------------------------------------------------------------------
    // Регистры (один always_ff - один регистр)
    // ------------------------------------------------------------------

    // Флаг "идёт расширение"
    always_ff @(posedge clk) begin
        if (rst)
            running <= 1'b0;
        else begin
            case (op)
                OP_LOAD: running <= 1'b1;
                OP_STEP: if (last_word) running <= 1'b0;
                default: ;
            endcase
        end
    end

    // Флаг "все ключи готовы"
    always_ff @(posedge clk) begin
        if (rst)
            ready <= 1'b0;
        else begin
            case (op)
                OP_LOAD: ready <= 1'b0;
                OP_STEP: if (last_word) ready <= 1'b1;
                default: ;
            endcase
        end
    end

    // Счётчик слов
    always_ff @(posedge clk) begin
        if (rst)
            i <= 6'd0;
        else begin
            case (op)
                OP_LOAD: i <= 6'd4;
                OP_STEP: i <= i + 6'd1;
                default: ;
            endcase
        end
    end

    // Окно слов: w0 = W[i-4]
    always_ff @(posedge clk) begin
        if (rst)
            w0 <= 32'd0;
        else begin
            case (op)
                OP_LOAD: w0 <= key[127:96];
                OP_STEP: w0 <= w1;
                default: ;
            endcase
        end
    end

    // Окно слов: w1 = W[i-3]
    always_ff @(posedge clk) begin
        if (rst)
            w1 <= 32'd0;
        else begin
            case (op)
                OP_LOAD: w1 <= key[95:64];
                OP_STEP: w1 <= w2;
                default: ;
            endcase
        end
    end

    // Окно слов: w2 = W[i-2]
    always_ff @(posedge clk) begin
        if (rst)
            w2 <= 32'd0;
        else begin
            case (op)
                OP_LOAD: w2 <= key[63:32];
                OP_STEP: w2 <= w3;
                default: ;
            endcase
        end
    end

    // Окно слов: w3 = W[i-1]
    always_ff @(posedge clk) begin
        if (rst)
            w3 <= 32'd0;
        else begin
            case (op)
                OP_LOAD: w3 <= key[31:0];
                OP_STEP: w3 <= new_word;
                default: ;
            endcase
        end
    end

endmodule
