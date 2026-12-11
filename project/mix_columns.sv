module mix_columns (
  input  logic [127:0] in,
  output logic [127:0] out
);

  // column 0 is the most significant 32 bits
  mix_column mix_column_0 (
    .col_in  ( in [127:96] ),
    .col_out ( out[127:96] )
  );

  mix_column mix_column_1 (
    .col_in  ( in [95:64]  ),
    .col_out ( out[95:64]  )
  );

  mix_column mix_column_2 (
    .col_in  ( in [63:32]  ),
    .col_out ( out[63:32]  )
  );

  mix_column mix_column_3 (
    .col_in  ( in [31:0]   ),
    .col_out ( out[31:0]   )
  );

endmodule