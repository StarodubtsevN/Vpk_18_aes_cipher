module valid_delay #(
    parameter int N = 40
) (
    input  logic clk,
    input  logic rst,
    input  logic i_valid,
    output logic o_valid
);

    logic [N-1:0] shreg;

    always_ff @(posedge clk) begin
        if (rst)
            shreg <= '0;
        else
            shreg <= {shreg[N-2:0], i_valid};
    end

    assign o_valid = shreg[N-1];

endmodule
