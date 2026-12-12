module aes_top #(
    parameter [31:0] VERSION_VAL = 32'h0002_0000,
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 16 // Important! Avalon uses word addressing
) (
    input  logic         i_clk,
    input  logic         i_rst_n,        // active low

    input logic i_avalon_read,
    input logic i_avalon_write,
    input logic [ADDR_WIDTH-1:0] i_avalon_address,
    input logic [DATA_WIDTH-1:0] i_avalon_writedata,
    input logic [DATA_WIDTH/8-1:0] i_avalon_byteenable,

    output logic o_avalon_waitrequest,
    output logic o_avalon_readdatavalid,
    output logic o_avalon_writeresponsevalid,
    output logic [DATA_WIDTH-1:0] o_avalon_readdata,
    output logic [1:0] o_avalon_response

);
    avalon_mm_intf #(.DATA_WIDTH(32), .ADDR_WIDTH(16)) avalon_if();

    assign avalon_if.read = i_avalon_read;
    assign avalon_if.write = i_avalon_write;
    assign avalon_if.address = i_avalon_address;
    assign avalon_if.writedata = i_avalon_writedata;
    assign avalon_if.byteenable = i_avalon_byteenable;
    assign o_avalon_waitrequest = avalon_if.waitrequest;
    assign o_avalon_readdatavalid = avalon_if.readdatavalid;
    assign o_avalon_writeresponsevalid = avalon_if.writeresponsevalid;
    assign o_avalon_readdata = avalon_if.readdata;
    assign o_avalon_response = avalon_if.response;

    // ------------------------------------------------------------------------
    // Resets
    // ------------------------------------------------------------------------
    logic rst_hw_n_s1;
    logic rst_hw_n_s2;
    logic rst_regs;        // active high -> register space
    logic soft_reset;      // from the SOFT_RESET register
    logic rst_core;        // active high: control logic

    always_ff @(posedge i_clk) begin
        rst_hw_n_s1 <= i_rst_n;
        rst_hw_n_s2 <= rst_hw_n_s1;
    end

    assign rst_regs = ~rst_hw_n_s2;

    always_ff @(posedge i_clk) begin
        rst_core <= ~rst_hw_n_s2 | soft_reset;
    end

    // ------------------------------------------------------------------------
    // Signals between registers, control, core, RAM, FIFO
    // ------------------------------------------------------------------------

    logic [127:0] key;
    logic         key_wr;
    logic [127:0] data_in;
    logic         data_in_wr;
    logic         data_out_rd;
    logic         cmd_key_load;
    logic         cmd_start;

    logic         ready;
    logic         busy;
    logic         done;
    logic         err_start_busy;
    logic         err_key_not_loaded;
    logic         err_write_busy;
    logic         err_empty_fifo;
    logic         err_fifo_overflow;

    logic         key_load;
    logic         key_ready;
    logic         core_valid;
    logic         ram_wren;
    logic [6:0]   ram_waddr;
    logic [6:0]   ram_raddr;
    logic [127:0] ram_q;
    logic         cipher_valid;
    logic [127:0] cipher_data;
    logic         fifo_rd_en;
    logic         fifo_empty;
    logic         fifo_full;
    logic [127:0] fifo_data;

    assign o_fifo_empty = fifo_empty;
    assign o_fifo_full  = fifo_full;

    // ------------------------------------------------------------------------
    // Register space
    // ------------------------------------------------------------------------
    aes_regs_wrapper #(
        .VERSION_VAL (VERSION_VAL)
    ) regs_wrapper_inst (
        .clk                  (i_clk),
        .rst                  (rst_regs),
        .s_avalon             (if_avalon),
        .o_soft_reset         (soft_reset),
        .o_cmd_key_load       (cmd_key_load),
        .o_cmd_start          (cmd_start),
        .o_key                (key),
        .o_key_wr             (key_wr),
        .o_data_in            (data_in),
        .o_data_in_wr         (data_in_wr),
        .o_data_out_rd        (data_out_rd),
        .i_ready              (ready),
        .i_busy               (busy),
        .i_done               (done),
        .i_fifo_empty         (fifo_empty),
        .i_full               (fifo_full),
        .i_err_start_busy     (err_start_busy),
        .i_err_key_not_loaded (err_key_not_loaded),
        .i_err_write_busy     (err_write_busy),
        .i_err_empty_fifo     (err_empty_fifo),
        .i_err_fifo_overflow  (err_fifo_overflow),
        .i_data_out           (fifo_data)
    );

    // ------------------------------------------------------------------------
    // Control
    // ------------------------------------------------------------------------
    aes_ctrl ctrl_inst (
        .clk                  (i_clk),
        .rst                  (rst_core),
        .i_cmd_key_load       (cmd_key_load),
        .i_cmd_start          (cmd_start),
        .i_key_wr             (key_wr),
        .i_data_wr            (data_in_wr),
        .i_data_rd            (data_out_rd),
        .o_key_load           (key_load),
        .i_key_ready          (key_ready),
        .o_core_valid         (core_valid),
        .o_ram_wren           (ram_wren),
        .o_ram_waddr          (ram_waddr),
        .o_ram_raddr          (ram_raddr),
        .o_fifo_rd_en         (fifo_rd_en),
        .i_fifo_empty         (fifo_empty),
        .i_fifo_full          (fifo_full),
        .o_ready              (ready),
        .o_busy               (busy),
        .o_done               (done),
        .o_err_start_busy     (err_start_busy),
        .o_err_key_not_loaded (err_key_not_loaded),
        .o_err_write_busy     (err_write_busy),
        .o_err_empty_fifo     (err_empty_fifo),
        .o_err_fifo_overflow  (err_fifo_overflow)
    );

    // ------------------------------------------------------------------------
    // RAM: port A writes DATA_IN, port B reads (latency: 1 clock cycle)
    // ------------------------------------------------------------------------
    ram #(
        .DATA_WIDTH (128),
        .ADDR_WIDTH (7)
    ) ram_inst (
        .clk       (i_clk),
        .wren_a    (ram_wren),
        .address_a (ram_waddr),
        .data_a    (data_in),
        .address_b (ram_raddr),
        .q_b       (ram_q)
    );

    // ------------------------------------------------------------------------
    // Encryption core (streaming, latency: 40 clock cycles)
    // ------------------------------------------------------------------------
    aes_core core_inst (
        .clk       (i_clk),
        .rst       (rst_core),
        .key_load  (key_load),
        .key       (key),
        .key_ready (key_ready),
        .i_valid   (core_valid),
        .i_data    (ram_q),
        .o_valid   (cipher_valid),
        .o_data    (cipher_data)
    );

    // ------------------------------------------------------------------------
    // FIFO (First Word Fall Through): results of the core
    // ------------------------------------------------------------------------
    fifo_fwft #(
        .DATA_WIDTH (128),
        .DEPTH      (128)
    ) fifo_inst (
        .i_clk     (i_clk),
        .i_rst     (rst_core),
        .i_wr_en   (cipher_valid),
        .i_wr_data (cipher_data),
        .i_rd_en   (fifo_rd_en),
        .o_data    (fifo_data),
        .o_empty   (fifo_empty),
        .o_full    (fifo_full)
    );

endmodule
