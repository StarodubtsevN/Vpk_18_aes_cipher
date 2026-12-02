// ============================================================================
// aes_last_round - 10-й (последний) раунд конвейера: без MixColumns.
//
//   state_in -> SubBytes -> reg -> ShiftRows -> reg -> AddRoundKey -> reg
//            -> state_out
//
// Задержка раунда - 3 такта.
// ============================================================================
module aes_last_round (
    input  logic         clk,
    input  logic [127:0] state_in,
    input  logic [127:0] round_key,
    output logic [127:0] state_out
);

    logic [127:0] sub_out;      // выход SubBytes
    logic [127:0] sub_q;        // после регистра SubBytes
    logic [127:0] shift_out;    // выход ShiftRows
    logic [127:0] shift_q;      // после регистра ShiftRows
    logic [127:0] ark_out;      // выход AddRoundKey

    sub_bytes   u_sub_bytes   (.in(state_in), .out(sub_out));
    pipe_reg #(.W(128)) u_reg_sub   (.clk(clk), .d(sub_out),   .q(sub_q));

    shift_rows  u_shift_rows  (.in(sub_q),    .out(shift_out));
    pipe_reg #(.W(128)) u_reg_shift (.clk(clk), .d(shift_out), .q(shift_q));

    add_round_key u_add_round_key (
        .state_in (shift_q),
        .round_key(round_key),
        .state_out(ark_out)
    );
    pipe_reg #(.W(128)) u_reg_ark   (.clk(clk), .d(ark_out),   .q(state_out));

endmodule
