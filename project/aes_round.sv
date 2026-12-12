module aes_round (
    input  logic         clk,
    input  logic [127:0] state_in,
    input  logic [127:0] round_key,
    output logic [127:0] state_out
);

    logic [127:0] sub_out;      // SubBytes output
    logic [127:0] sub_q;        // after the SubBytes register
    logic [127:0] shift_out;    // ShiftRows output
    logic [127:0] shift_q;      // after the ShiftRows register
    logic [127:0] mix_out;      // MixColumns output
    logic [127:0] mix_q;        // after the MixColumns register
    logic [127:0] ark_out;      // AddRoundKey output

    sub_bytes   u_sub_bytes   (
        .in(state_in), 
        .out(sub_out)
        );

    pipe_reg #(.W(128)) u_reg_sub   (
        .clk(clk), 
        .d(sub_out),   
        .q(sub_q)
    );

    shift_rows  u_shift_rows  (
        .in(sub_q),    
        .out(shift_out)
    );
    
    pipe_reg #(.W(128)) u_reg_shift (
        .clk(clk), 
        .d(shift_out), 
        .q(shift_q)
    );

    mix_columns u_mix_columns (
        .in(shift_q),  
        .out(mix_out)
    );

    pipe_reg #(.W(128)) u_reg_mix   (
        .clk(clk), 
        .d(mix_out),   
        .q(mix_q)
    );

    add_round_key u_add_round_key (
        .state_in (mix_q),
        .round_key(round_key),
        .state_out(ark_out)
    );

    pipe_reg #(.W(128)) u_reg_ark   (
        .clk(clk), 
        .d(ark_out),   
        .q(state_out)
    );

endmodule
