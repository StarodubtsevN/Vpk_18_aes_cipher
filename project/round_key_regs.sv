module round_key_regs (
    input  logic          clk,

    input  logic          we,
    input  logic [3:0]    waddr,
    input  logic [127:0]  wdata,

    output wire  [1407:0] round_keys
);

    genvar k;
    generate
        for (k = 0; k < 11; k = k + 1) begin : key_reg
            logic [127:0] key_q;

            always_ff @(posedge clk) begin
                if (we && (waddr == k))
                    key_q <= wdata;
            end

            assign round_keys[128*k +: 128] = key_q;
        end
    endgenerate

endmodule
