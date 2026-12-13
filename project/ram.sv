module ram # (
    parameter DATA_WIDTH = 56,
    parameter ADDR_WIDTH = 5
)(
    input  logic                    clk,
    input  logic                    wren_a,
    input  logic [ADDR_WIDTH-1:0]   address_a,
    input  logic [DATA_WIDTH-1:0]   data_a,
    input  logic [ADDR_WIDTH-1:0]   address_b,
    output logic [DATA_WIDTH-1:0]   q_b
);
    // M9K implementation
    (* ramstyle = "M9K" *) logic [DATA_WIDTH-1:0] ram_block [0:(1<<ADDR_WIDTH)-1];

    initial $readmemh("aes_encr/memfile.dat", ram_block);

    always_ff @(posedge clk) begin
        if (wren_a) ram_block[address_a] <= data_a;
    end

    // Read-first behavior (Old Data)
    always_ff @(posedge clk) begin
        q_b <= ram_block[address_b];
    end
endmodule