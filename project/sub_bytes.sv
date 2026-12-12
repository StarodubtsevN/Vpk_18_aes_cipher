module sub_bytes (
  input  logic [127:0] in,
  output logic [127:0] out
);

  sbox sbox_0  ( .in( in[7:0]     ), .out( out[7:0]     ) );
  sbox sbox_1  ( .in( in[15:8]    ), .out( out[15:8]    ) );
  sbox sbox_2  ( .in( in[23:16]   ), .out( out[23:16]   ) );
  sbox sbox_3  ( .in( in[31:24]   ), .out( out[31:24]   ) );
  sbox sbox_4  ( .in( in[39:32]   ), .out( out[39:32]   ) );
  sbox sbox_5  ( .in( in[47:40]   ), .out( out[47:40]   ) );
  sbox sbox_6  ( .in( in[55:48]   ), .out( out[55:48]   ) );
  sbox sbox_7  ( .in( in[63:56]   ), .out( out[63:56]   ) );
  sbox sbox_8  ( .in( in[71:64]   ), .out( out[71:64]   ) );
  sbox sbox_9  ( .in( in[79:72]   ), .out( out[79:72]   ) );
  sbox sbox_10 ( .in( in[87:80]   ), .out( out[87:80]   ) );
  sbox sbox_11 ( .in( in[95:88]   ), .out( out[95:88]   ) );
  sbox sbox_12 ( .in( in[103:96]  ), .out( out[103:96]  ) );
  sbox sbox_13 ( .in( in[111:104] ), .out( out[111:104] ) );
  sbox sbox_14 ( .in( in[119:112] ), .out( out[119:112] ) );
  sbox sbox_15 ( .in( in[127:120] ), .out( out[127:120] ) );

endmodule