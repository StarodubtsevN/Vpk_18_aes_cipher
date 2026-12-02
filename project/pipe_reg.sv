module pipe_reg #(
    parameter int W = 128
) (
    input  logic         clk,
    input  logic [W-1:0] d,
    output logic [W-1:0] q
);

    always_ff @(posedge clk) begin
        q <= d;
    end

endmodule
