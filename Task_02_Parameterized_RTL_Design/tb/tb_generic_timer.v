//==============================================================================
// Testbench   : tb_generic_timer
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 2 - Self-Checking Parameterized Timer Verification
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Description : Self-checking testbench validating generic_timer across
//               multiple COUNTER_WIDTH configurations (4, 8, 12) and all
//               required functional & corner-case scenarios.
//==============================================================================

`timescale 1ns/1ps

module tb_generic_timer;

    reg clk;
    reg rst;

    // 4-bit instance (also tests boundary count = 15)
    reg        start_4;
    reg  [3:0] target_4;
    wire       done_4;

    // 8-bit instance
    reg        start_8;
    reg  [7:0] target_8;
    wire       done_8;

    // 12-bit instance
    reg         start_12;
    reg  [11:0] target_12;
    wire        done_12;

    integer pass_count;
    integer fail_count;
    integer cyc;
    integer done_pulses;

    generic_timer #(.COUNTER_WIDTH(4)) u_timer_w4 (
        .clk          (clk),
        .rst          (rst),
        .start        (start_4),
        .count_target (target_4),
        .done         (done_4)
    );

    generic_timer #(.COUNTER_WIDTH(8)) u_timer_w8 (
        .clk          (clk),
        .rst          (rst),
        .start        (start_8),
        .count_target (target_8),
        .done         (done_8)
    );

    generic_timer #(.COUNTER_WIDTH(12)) u_timer_w12 (
        .clk          (clk),
        .rst          (rst),
        .start        (start_12),
        .count_target (target_12),
        .done         (done_12)
    );

    // 10 ns clock period (100 MHz)
    initial clk = 1'b0;
    always #5 clk = ~clk;

    task report_check;
        input        cond;
        input [8*64-1:0] name;
        begin
            if (cond) begin
                $display("[PASS] %0s", name);
                pass_count = pass_count + 1;
            end else begin
                $display("[FAIL] %0s (at time %0t)", name, $time);
                fail_count = fail_count + 1;
            end
        end
    endtask

    initial begin
        $dumpfile("sim/waveforms/timer_waveform.vcd");
        $dumpvars(0, tb_generic_timer);

        pass_count = 0;
        fail_count = 0;
        rst        = 1'b1;
        start_4    = 1'b0; target_4  = 4'd0;
        start_8    = 1'b0; target_8  = 8'd0;
        start_12   = 1'b0; target_12 = 12'd0;

        // 1. Synchronous reset
        repeat (3) @(posedge clk);
        #1;
        report_check((done_4 === 1'b0 && done_8 === 1'b0 && done_12 === 1'b0),
                     "T01: Synchronous reset clears done");
        @(negedge clk);
        rst = 1'b0;

        // 2, 3, 4. Parallel targets: W4=3, W8=5, W12=10 + 9. Done pulse duration
        // Contract: edge where start=1 is sampled counts as cycle 1, so for
        // count_target >= 2, done asserts (count_target - 1) edges later.
        target_4  = 4'd3;   start_4  = 1'b1;
        target_8  = 8'd5;   start_8  = 1'b1;
        target_12 = 12'd10; start_12 = 1'b1;
        @(posedge clk); // cycle 1
        @(negedge clk);
        start_4  = 1'b0;
        start_8  = 1'b0;
        start_12 = 1'b0;

        done_pulses = 0;
        for (cyc = 2; cyc <= 12; cyc = cyc + 1) begin
            @(posedge clk);
            #1;
            if (cyc == 3)  report_check(done_4 === 1'b1,  "T02: Target=3 exact completion");
            if (cyc == 4)  report_check(done_4 === 1'b0,  "T09a: Done pulse deasserts after 1 cycle (W4)");
            if (cyc == 5)  report_check(done_8 === 1'b1,  "T03: Target=5 exact completion");
            if (cyc == 6)  report_check(done_8 === 1'b0,  "T09b: Done pulse deasserts after 1 cycle (W8)");
            if (cyc == 10) report_check(done_12 === 1'b1, "T04: Target=10 exact completion");
            if (cyc == 11) report_check(done_12 === 1'b0, "T09c: Done pulse deasserts after 1 cycle (W12)");
            if (done_8) done_pulses = done_pulses + 1;
        end
        report_check(done_pulses == 1, "T09d: Exactly 1 done pulse per timer run");

        // 5. Zero target (count_target == 0 -> done on next rising clock edge)
        @(negedge clk);
        target_8 = 8'd0;
        start_8  = 1'b1;
        @(posedge clk);
        #1;
        report_check(done_8 === 1'b1, "T05a: Zero target asserts done on next clock edge");
        @(negedge clk);
        start_8  = 1'b0;
        @(posedge clk);
        #1;
        report_check(done_8 === 1'b0, "T05b: Zero target done is 1 cycle wide");

        // 6. Reset during active counting
        @(negedge clk);
        target_8 = 8'd12;
        start_8  = 1'b1;
        @(posedge clk);
        @(negedge clk);
        start_8  = 1'b0;
        repeat (4) @(posedge clk);
        @(negedge clk);
        rst = 1'b1;
        @(posedge clk);
        #1;
        report_check(done_8 === 1'b0, "T06a: Reset during active count clears done");
        @(negedge clk);
        rst = 1'b0;
        done_pulses = 0;
        repeat (10) begin
            @(posedge clk);
            #1;
            if (done_8) done_pulses = done_pulses + 1;
        end
        report_check(done_pulses == 0, "T06b: Old count cancelled cleanly by reset");

        // 7. Consecutive timer operations (target=4 followed immediately by target=2)
        @(negedge clk);
        target_8 = 8'd4;
        start_8  = 1'b1;
        @(posedge clk); // cycle 1
        @(negedge clk);
        start_8  = 1'b0;
        repeat (3) @(posedge clk); // cycles 2, 3, 4
        #1;
        report_check(done_8 === 1'b1, "T07a: First consecutive run (target=4) done");
        @(negedge clk);
        target_8 = 8'd2;
        start_8  = 1'b1;
        @(posedge clk); // cycle 1
        @(negedge clk);
        start_8  = 1'b0;
        @(posedge clk); // cycle 2
        #1;
        report_check(done_8 === 1'b1, "T07b: Second consecutive run (target=2) done");

        // 8. Start asserted while counting (re-initializes with new target=3)
        @(negedge clk);
        target_8 = 8'd10;
        start_8  = 1'b1;
        @(posedge clk);
        @(negedge clk);
        start_8  = 1'b0;
        repeat (3) @(posedge clk);
        // Assert start mid-count with new target=3
        @(negedge clk);
        target_8 = 8'd3;
        start_8  = 1'b1;
        @(posedge clk); // cycle 1 of new run
        @(negedge clk);
        start_8  = 1'b0;
        done_pulses = 0;
        for (cyc = 2; cyc <= 4; cyc = cyc + 1) begin
            @(posedge clk);
            #1;
            if (cyc == 3) report_check(done_8 === 1'b1, "T08: Restart while counting completes at new target=3");
            if (done_8) done_pulses = done_pulses + 1;
        end
        report_check(done_pulses == 1, "T08b: Restart produces single done pulse");

        // 10. Counter boundary behavior (max 4-bit value = 15)
        @(negedge clk);
        target_4 = 4'd15;
        start_4  = 1'b1;
        @(posedge clk); // cycle 1
        @(negedge clk);
        start_4  = 1'b0;
        done_pulses = 0;
        for (cyc = 2; cyc <= 17; cyc = cyc + 1) begin
            @(posedge clk);
            #1;
            if (cyc == 15) report_check(done_4 === 1'b1, "T10a: Max 4-bit boundary target=15 completes accurately");
            if (done_4) done_pulses = done_pulses + 1;
        end
        report_check(done_pulses == 1, "T10b: No overflow or extra done pulse at boundary");

        $display("============================================================");
        $display("tb_generic_timer SUMMARY: PASSED = %0d, FAILED = %0d", pass_count, fail_count);
        $display("============================================================");
        $finish;
    end

endmodule
