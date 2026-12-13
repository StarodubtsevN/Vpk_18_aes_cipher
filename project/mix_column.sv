module mix_column (
    input  logic [31:0] col_in,
    output logic [31:0] col_out
);

    logic [7:0] s0, s1, s2, s3;      // input bytes of the column
    logic [7:0] xt0, xt1, xt2, xt3;  // each input byte multiplied by 02
    logic [7:0] r0, r1, r2, r3;      // output bytes of the column

    assign s0 = col_in[31:24];
    assign s1 = col_in[23:16];
    assign s2 = col_in[15:8];
    assign s3 = col_in[7:0];

    // Multiplication by 02: shift left and, if the most significant bit was 1, XOR with 0x1B
    assign xt0 = {s0[6:0], 1'b0} ^ (8'h1b & {8{s0[7]}});
    assign xt1 = {s1[6:0], 1'b0} ^ (8'h1b & {8{s1[7]}});
    assign xt2 = {s2[6:0], 1'b0} ^ (8'h1b & {8{s2[7]}});
    assign xt3 = {s3[6:0], 1'b0} ^ (8'h1b & {8{s3[7]}});

    // Multiplication by 03 is xt ^ byte, so it is written inline
    assign r0 = xt0 ^ xt1 ^ s1  ^ s2  ^ s3;     // 02*s0 ^ 03*s1 ^ s2 ^ s3
    assign r1 = s0  ^ xt1 ^ xt2 ^ s2  ^ s3;     // s0 ^ 02*s1 ^ 03*s2 ^ s3
    assign r2 = s0  ^ s1  ^ xt2 ^ xt3 ^ s3;     // s0 ^ s1 ^ 02*s2 ^ 03*s3
    assign r3 = xt0 ^ s0  ^ s1  ^ s2  ^ xt3;    // 03*s0 ^ s1 ^ s2 ^ 02*s3

    assign col_out = {r0, r1, r2, r3};

endmodule