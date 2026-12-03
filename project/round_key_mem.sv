module round_key_mem (
    input  logic         clk,

    // port for writing (from key_schedule)
    input  logic         we,
    input  logic [3:0]   waddr,
    input  logic [127:0] wdata,

    // port for reading (from aes_core)
    input  logic [3:0]   raddr,
    output logic [127:0] rdata
);

    logic [127:0] mem [0:10];

    // Writing to memory
    always_ff @(posedge clk) begin
        if (we)
            mem[waddr] <= wdata;
    end

    // Read output register: rdata
    always_ff @(posedge clk) begin
        rdata <= mem[raddr];
    end

endmodule
