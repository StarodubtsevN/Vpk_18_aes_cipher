module round_key_mem (
    input  logic         clk,

    // порт записи (со стороны key_schedule)
    input  logic         we,
    input  logic [3:0]   waddr,
    input  logic [127:0] wdata,

    // порт чтения (со стороны aes_core)
    input  logic [3:0]   raddr,
    output logic [127:0] rdata
);

    logic [127:0] mem [0:10];

    // Запись в память
    always_ff @(posedge clk) begin
        if (we)
            mem[waddr] <= wdata;
    end

    // Выходной регистр чтения: rdata
    always_ff @(posedge clk) begin
        rdata <= mem[raddr];
    end

endmodule
