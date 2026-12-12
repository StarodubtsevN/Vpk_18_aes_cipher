module aes_cipher (
    input  logic          clk,
    input  logic          rst,

    input  logic          i_valid,
    input  logic [127:0]  i_data,

    input  logic [1407:0] round_keys,

    output logic          o_valid,
    output logic [127:0]  o_data
);

    localparam int LATENCY = 40;

    logic [127:0] st [0:10];     // state after each round
    logic [127:0] ark0_out;      // output of the initial AddRoundKey

    // Initial AddRoundKey with Key[0] and the register
    add_round_key u_ark0 (
        .state_in (i_data),
        .round_key(round_keys[127:0]),
        .state_out(ark0_out)
    );
    
    pipe_reg #(.W(128)) u_reg0 (
        .clk(clk), 
        .d(ark0_out), 
        .q(st[0])
    );

    aes_round u_round_1 ( .clk( clk ), .state_in( st[0] ), .round_key( round_keys[255:128]   ), .state_out( st[1] ) );
    aes_round u_round_2 ( .clk( clk ), .state_in( st[1] ), .round_key( round_keys[383:256]   ), .state_out( st[2] ) );
    aes_round u_round_3 ( .clk( clk ), .state_in( st[2] ), .round_key( round_keys[511:384]   ), .state_out( st[3] ) );
    aes_round u_round_4 ( .clk( clk ), .state_in( st[3] ), .round_key( round_keys[639:512]   ), .state_out( st[4] ) );
    aes_round u_round_5 ( .clk( clk ), .state_in( st[4] ), .round_key( round_keys[767:640]   ), .state_out( st[5] ) );
    aes_round u_round_6 ( .clk( clk ), .state_in( st[5] ), .round_key( round_keys[895:768]   ), .state_out( st[6] ) );
    aes_round u_round_7 ( .clk( clk ), .state_in( st[6] ), .round_key( round_keys[1023:896]  ), .state_out( st[7] ) );
    aes_round u_round_8 ( .clk( clk ), .state_in( st[7] ), .round_key( round_keys[1151:1024] ), .state_out( st[8] ) );
    aes_round u_round_9 ( .clk( clk ), .state_in( st[8] ), .round_key( round_keys[1279:1152] ), .state_out( st[9] ) );

    aes_last_round u_last_round (
        .clk      (clk),
        .state_in (st[9]),
        .round_key(round_keys[1280 +: 128]),
        .state_out(st[10])
    );

    assign o_data = st[10];

    valid_delay #(.N(LATENCY)) u_valid_delay (
        .clk    (clk),
        .rst    (rst),
        .i_valid(i_valid),
        .o_valid(o_valid)
    );

endmodule
