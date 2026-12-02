module mix_columns (
    input  logic [127:0] in,
    output logic [127:0] out
);

    genvar c;
    generate
        for (c = 0; c < 4; c = c + 1) begin : column
            mix_column mc (
                .col_in (in [127 - 32*c -: 32]),
                .col_out(out[127 - 32*c -: 32])
            );
        end
    endgenerate

endmodule
