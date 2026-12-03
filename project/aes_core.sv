module aes_core (
    input  logic         clk,
    input  logic         rst,

    // key loading
    input  logic         key_load,
    input  logic [127:0] key,
    output logic         key_ready,

    // input stream of blocks
    input  logic         i_valid,
    input  logic [127:0] i_data,

    // output stream of blocks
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
