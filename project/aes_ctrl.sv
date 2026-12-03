module aes_ctrl (
    input  logic       clk,
    input  logic       rst,

    // commands and events from registers
    input  logic       i_cmd_key_load,
    input  logic       i_cmd_start,
    input  logic       i_key_wr,
    input  logic       i_data_wr,
    input  logic       i_data_rd,

    // core
    output logic       o_key_load,
    input  logic       i_key_ready,
    output logic       o_core_valid,

    // RAM
    output logic       o_ram_wren,
    output logic [6:0] o_ram_waddr,
    output logic [6:0] o_ram_raddr,

    // FIFO
    output logic       o_fifo_rd_en,
    input  logic       i_fifo_empty,
    input  logic       i_fifo_full,

    // to registers: status
    output logic       o_ready,
    output logic       o_busy,
    output logic       o_done,

    // into registers: errors (1-clock-cycle pulses)
    output logic       o_err_start_busy,
    output logic       o_err_key_not_loaded,
    output logic       o_err_write_busy,
    output logic       o_err_empty_fifo,
    output logic       o_err_fifo_overflow
);

    typedef enum logic [1:0] {
        S_IDLE = 2'd0,
        S_KEY  = 2'd1,
        S_RUN  = 2'd2,
        S_WAIT = 2'd3
    } state_t;

    state_t      state;
    logic [6:0]  raddr;       
    logic [6:0]  waddr;       
    logic        key_ok;      
    logic        done_r;      
    logic        run_d;       
    logic        wr_pend;     

    logic        idle;
    logic        start_ok;

    assign idle     = (state == S_IDLE);
    assign start_ok = idle && i_cmd_start && !i_cmd_key_load && key_ok && i_fifo_empty;

    // ------------------------------------------------------------------------
    // machine gun
    // ------------------------------------------------------------------------
    always_ff @(posedge clk) begin
        if (rst) begin
            state <= S_IDLE;
        end else begin
            case (state)
                S_IDLE: begin
                    if (i_cmd_key_load)
                        state <= S_KEY;
                    else if (start_ok)
                        state <= S_RUN;
                end

                S_KEY: begin
                    if (i_key_ready)
                        state <= S_IDLE;
                end

                S_RUN: begin
                    if (raddr == 7'd127)
                        state <= S_WAIT;
                end

                S_WAIT: begin
                    if (i_fifo_full)
                        state <= S_IDLE;
                end

                default: begin
                    state <= S_IDLE;
                end
            endcase
        end
    end

    // Key loaded
    always_ff @(posedge clk) begin
        if (rst) begin
            key_ok <= 1'b0;
        end else begin
            case (state)
                S_IDLE: begin
                    if (i_cmd_key_load)
                        key_ok <= 1'b0;
                end

                S_KEY: begin
                    if (i_key_ready)
                        key_ok <= 1'b1;
                end

                default: ;
            endcase
        end
    end

    // Operation complete
    always_ff @(posedge clk) begin
        if (rst) begin
            done_r <= 1'b0;
        end else begin
            case (state)
                S_IDLE: begin
                    if (i_cmd_key_load || start_ok)
                        done_r <= 1'b0;
                end

                S_KEY: begin
                    if (i_key_ready)
                        done_r <= 1'b1;
                end

                S_WAIT: begin
                    if (i_fifo_full)
                        done_r <= 1'b1;
                end

                default: ;
            endcase
        end
    end

    // ------------------------------------------------------------------------
    // Reading RAM: address 0–127 in S_RUN; outside of S_RUN, address 0
    // ------------------------------------------------------------------------
    always_ff @(posedge clk) begin
        if (rst) begin
            raddr <= 7'd0;
        end else begin
            case (state)
                S_RUN:   raddr <= raddr + 7'd1;
                default: raddr <= 7'd0;
            endcase
        end
    end

    // RAM data valid: S_RUN, delayed by 1 clock cycle
    always_ff @(posedge clk) begin
        if (rst) begin
            run_d <= 1'b0;
        end else begin
            run_d <= (state == S_RUN);
        end
    end

    // ------------------------------------------------------------------------
    // Writing to RAM: one clock cycle after writing the most significant word of DATA_IN.
    // Only in IDLE (while the RAM is not being used).
    // ------------------------------------------------------------------------
    always_ff @(posedge clk) begin
        if (rst) begin
            wr_pend <= 1'b0;
        end else begin
            wr_pend <= i_data_wr;
        end
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            waddr <= 7'd0;
        end else begin
            if (o_ram_wren)
                waddr <= waddr + 7'd1;
        end
    end

    // ------------------------------------------------------------------------
    // Outputs
    // ------------------------------------------------------------------------
    assign o_key_load   = idle && i_cmd_key_load;
    assign o_core_valid = run_d;

    assign o_ram_wren   = wr_pend && idle;
    assign o_ram_waddr  = waddr;
    assign o_ram_raddr  = raddr;

    assign o_fifo_rd_en = i_data_rd && !i_fifo_empty;

    assign o_ready      = key_ok && idle;
    assign o_busy       = !idle;
    assign o_done       = done_r;
    
    // ------------------------------------------------------------------------
    // Errors
    // ------------------------------------------------------------------------
    assign o_err_start_busy     = i_cmd_start && !idle;
    assign o_err_key_not_loaded = i_cmd_start && idle && !i_cmd_key_load && !key_ok;
    assign o_err_fifo_overflow  = i_cmd_start && idle && !i_cmd_key_load && key_ok && !i_fifo_empty;
    assign o_err_write_busy     = (i_key_wr || i_data_wr || i_cmd_key_load) && !idle;
    assign o_err_empty_fifo     = i_data_rd && i_fifo_empty;

endmodule
