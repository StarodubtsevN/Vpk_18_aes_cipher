module mix_column (
    input  logic [31:0] col_in,
    output logic [31:0] col_out
);

    // Multiplication by 02 (xtime): shift left and, if the most significant bit was 1, XOR with 0x1B
    function automatic logic [7:0] xtime(input logic [7:0] b);
        xtime = {b[6:0], 1'b0} ^ (8'h1b & {8{b[7]}});
    endfunction

    // Multiplication by 03: xtime(b) XOR b
    function automatic logic [7:0] mul3(input logic [7:0] b);
        mul3 = xtime(b) ^ b;
    endfunction

    logic [7:0] s0, s1, s2, s3;      // input bytes of the column
    logic [7:0] r0, r1, r2, r3;      // output bytes of the column

    always_comb begin
        s0 = col_in[31:24];
        s1 = col_in[23:16];
        s2 = col_in[15:8];
        s3 = col_in[7:0];

        r0 = xtime(s0) ^ mul3(s1)  ^ s2        ^ s3;
        r1 = s0        ^ xtime(s1) ^ mul3(s2)  ^ s3;
        r2 = s0        ^ s1        ^ xtime(s2) ^ mul3(s3);
        r3 = mul3(s0)  ^ s1        ^ s2        ^ xtime(s3);

        col_out = {r0, r1, r2, r3};
    end

endmodule
