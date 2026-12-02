module fifo_fwft #(
    parameter DATA_WIDTH = 32,
    parameter DEPTH = 56         // должна быть степенью двойки (32, 64, 128, 256 ...)
)(
    input  logic                  i_clk,     // Рабочая частота
    input  logic                  i_rst,     // Сигнал сброса (активный высокий для внутренних модулей)
    input  logic                  i_wr_en,   // Разрешение записи (заводится с o_valid конвейера)
    input  logic [DATA_WIDTH-1:0] i_wr_data, // Входные данные (с o_data конвейера)
    input  logic                  i_rd_en,   // Разрешение чтения
    output logic [DATA_WIDTH-1:0] o_data,    // Выходные данные FIFO
    output logic                  o_empty,   // Флаг пустой памяти
    output logic                  o_full     // Флаг заполненной памяти
);

    function integer clog2(input integer v);
        integer i;
        begin
            clog2 = 0;
            for (i = v - 1; i > 0; i = i >> 1)
                clog2 = clog2 + 1;
        end
    endfunction

    localparam ADDR_W = clog2(DEPTH);

    (* ramstyle = "MLAB" *) logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    logic [ADDR_W:0] wr_ptr;
    logic [ADDR_W:0] rd_ptr;


    always_ff @(posedge i_clk or posedge i_rst) begin
        if (i_rst) begin
            wr_ptr <= '0;
            rd_ptr <= '0;
        end else begin
            if (i_wr_en && !o_full) begin
                mem[wr_ptr[ADDR_W-1:0]] <= i_wr_data;
                wr_ptr <= wr_ptr + 1'b1;
            end
            if (i_rd_en && !o_empty) begin
                rd_ptr <= rd_ptr + 1'b1;
            end
        end
    end

    // Особенность FWFT: данные на выходе доступны асинхронно/комбинаторно по текущему адресу чтения
    assign o_data  = mem[rd_ptr[ADDR_W-1:0]];

    // Формирование флагов состояния FIFO
    assign o_empty = (wr_ptr == rd_ptr);
    assign o_full  = (wr_ptr[ADDR_W] != rd_ptr[ADDR_W]) &&
                     (wr_ptr[ADDR_W-1:0] == rd_ptr[ADDR_W-1:0]);

endmodule