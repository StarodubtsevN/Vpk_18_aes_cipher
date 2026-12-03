`timescale 1ns / 1ps

module tb_aes_core;

    localparam int N       = 128;   // number of blocks (RAM depth)
    localparam int LATENCY = 40;    // expected latency of the pipeline, cycles
    localparam logic [127:0] KEY = 128'h000102030405060708090a0b0c0d0e0f;

    logic         clk;
    logic         rst;
    logic         key_load;
    logic [127:0] key;
    logic         key_ready;
    logic         i_valid;
    logic [127:0] i_data;
    logic         o_valid;
    logic [127:0] o_data;

    logic [127:0] plain_mem [0:N-1];
    logic [127:0] exp_mem   [0:N-1];

    int  errors;
    int  out_cnt;
    int  cycle;
    int  t_first_in;
    int  t_first_out;
    int  r;
    int  k;
    bit  trace_en;

    aes_core dut (
        .clk      (clk),
        .rst      (rst),
        .key_load (key_load),
        .key      (key),
        .key_ready(key_ready),
        .i_valid  (i_valid),
        .i_data   (i_data),
        .o_valid  (o_valid),
        .o_data   (o_data)
    );

    // Clock signal 100 MHz
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Watchdog timer: if test hangs, exit
    initial begin
        #400000;
        $display("TIMEOUT: test hung");
        $finish;
    end

    // Loading data from files
    initial begin
        $readmemh("memfile.dat",  plain_mem);
        $readmemh("expected.dat", exp_mem);
    end

    // ------------------------------------------------------------------
    // Monitor: on each clock edge, it checks the inputs and outputs of the core.
    // Values are read before the core registers are updated.
    // ------------------------------------------------------------------
    always @(posedge clk) begin
        if (!rst) begin
            if (i_valid && (t_first_in < 0))
                t_first_in = cycle;

            // State after rounds 0..9 for the first block.
            // st[r] becomes valid after (1 + 4*r) cycles from the input.
            if (trace_en && (t_first_in >= 0)) begin
                for (r = 0; r <= 9; r = r + 1)
                    if ((cycle - t_first_in) == (1 + 4*r))
                        $display("  after round %2d = %h", r, dut.u_cipher.st[r]);
            end

            if (o_valid) begin
                if (t_first_out < 0)
                    t_first_out = cycle;

                if (out_cnt < N) begin
                    if (trace_en && (out_cnt == 0))
                        $display("  after round 10 = %h", o_data);
                    if (o_data !== exp_mem[out_cnt]) begin
                        $display("ERROR: block %0d: got %h, expected %h",
                                 out_cnt, o_data, exp_mem[out_cnt]);
                        errors = errors + 1;
                    end
                end else begin
                    $display("ERROR: extra output block %0d", out_cnt);
                    errors = errors + 1;
                end
                out_cnt = out_cnt + 1;
            end
        end
        cycle = cycle + 1;
    end

    // ------------------------------------------------------------------
    // Tasks
    // ------------------------------------------------------------------

    // Send one block on one clock cycle
    task automatic send_block(input logic [127:0] d);
        begin
            i_valid = 1'b1;
            i_data  = d;
            @(posedge clk); #1;
        end
    endtask

    // Pause for n cycles: valid = 0, i_data is garbage
    task automatic idle(input int n);
        begin
            i_valid = 1'b0;
            i_data  = {4{32'hDEADBEEF}};
            repeat (n) begin
                @(posedge clk); #1;
            end
        end
    endtask

    // Check phase results
    task automatic check_phase(input string name);
        begin
            if (out_cnt != N) begin
                $display("ERROR: %s: received %0d blocks, expected %0d", name, out_cnt, N);
                errors = errors + 1;
            end else begin
                $display("%s: %0d blocks OK", name, out_cnt);
            end
            $display("%s: latency = %0d cycles (expected %0d)",
                     name, t_first_out - t_first_in, LATENCY);
            if ((t_first_out - t_first_in) != LATENCY) begin
                $display("ERROR: %s: wrong latency", name);
                errors = errors + 1;
            end
        end
    endtask

    // ------------------------------------------------------------------
    // Main test scenario
    // ------------------------------------------------------------------
    initial begin
        errors      = 0;
        out_cnt     = 0;
        cycle       = 0;
        t_first_in  = -1;
        t_first_out = -1;
        trace_en    = 1'b0;
        rst         = 1'b1;
        key_load    = 1'b0;
        key         = 128'd0;
        i_valid     = 1'b0;
        i_data      = 128'd0;

        // Reset
        repeat (4) @(posedge clk);
        #1 rst = 1'b0;

        // Key loading: pulse key_load, wait for key_ready
        @(posedge clk); #1;
        key      = KEY;
        key_load = 1'b1;
        @(posedge clk); #1;
        key_load = 1'b0;
        wait (key_ready == 1'b1);
        @(posedge clk); #1;
        $display("Key loaded, key_ready = 1");

        // Phase 1: 128 blocks back-to-back
        $display("--- Phase 1: 128 blocks back-to-back ---");
        out_cnt     = 0;
        t_first_in  = -1;
        t_first_out = -1;
        trace_en    = 1'b1;
        for (k = 0; k < N; k = k + 1)
            send_block(plain_mem[k]);
        idle(0);
        repeat (LATENCY + 10) @(posedge clk);
        #1;
        trace_en = 1'b0;
        check_phase("Phase 1");

        // Phase 2: the same blocks with gaps
        $display("--- Phase 2: 128 blocks with gaps ---");
        out_cnt     = 0;
        t_first_in  = -1;
        t_first_out = -1;
        for (k = 0; k < N; k = k + 1) begin
            idle($urandom_range(0, 2));
            send_block(plain_mem[k]);
        end
        idle(0);
        repeat (LATENCY + 10) @(posedge clk);
        #1;
        check_phase("Phase 2");

        if (errors == 0)
            $display("ALL TESTS PASSED");
        else
            $display("ERRORS: %0d", errors);

        $finish;
    end

endmodule
