module round_key_regs (
  input  logic          clk,

  input  logic          we,
  input  logic [3:0]    waddr,
  input  logic [127:0]  wdata,

  output logic [1407:0] round_keys
);

  // round keys Key[0] ... Key[10], data registers are not reset
  logic [127:0] key_0;
  logic [127:0] key_1;
  logic [127:0] key_2;
  logic [127:0] key_3;
  logic [127:0] key_4;
  logic [127:0] key_5;
  logic [127:0] key_6;
  logic [127:0] key_7;
  logic [127:0] key_8;
  logic [127:0] key_9;
  logic [127:0] key_10;

  always_ff @( posedge clk ) begin
    if( we && ( waddr == 4'd0 ) )
      key_0 <= wdata;
  end

  always_ff @( posedge clk ) begin
    if( we && ( waddr == 4'd1 ) )
      key_1 <= wdata;
  end

  always_ff @( posedge clk ) begin
    if( we && ( waddr == 4'd2 ) )
      key_2 <= wdata;
  end

  always_ff @( posedge clk ) begin
    if( we && ( waddr == 4'd3 ) )
      key_3 <= wdata;
  end

  always_ff @( posedge clk ) begin
    if( we && ( waddr == 4'd4 ) )
      key_4 <= wdata;
  end

  always_ff @( posedge clk ) begin
    if( we && ( waddr == 4'd5 ) )
      key_5 <= wdata;
  end

  always_ff @( posedge clk ) begin
    if( we && ( waddr == 4'd6 ) )
      key_6 <= wdata;
  end

  always_ff @( posedge clk ) begin
    if( we && ( waddr == 4'd7 ) )
      key_7 <= wdata;
  end

  always_ff @( posedge clk ) begin
    if( we && ( waddr == 4'd8 ) )
      key_8 <= wdata;
  end

  always_ff @( posedge clk ) begin
    if( we && ( waddr == 4'd9 ) )
      key_9 <= wdata;
  end

  always_ff @( posedge clk ) begin
    if( we && ( waddr == 4'd10 ) )
      key_10 <= wdata;
  end

  // Key[0] is in the lowest bits: round_keys[128*r +: 128] = Key[r]
  assign round_keys = { 
    key_10, 
    key_9, 
    key_8, 
    key_7, 
    key_6, 
    key_5, 
    key_4,  
    key_3, 
    key_2, 
    key_1, 
    key_0 
  };

endmodule