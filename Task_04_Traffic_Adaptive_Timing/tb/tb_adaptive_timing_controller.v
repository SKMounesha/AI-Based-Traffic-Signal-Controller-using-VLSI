//==============================================================================
// Testbench   : tb_adaptive_timing_controller
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 4 - Adaptive Timing Controller Verification
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Coverage    : T11 through T20
//==============================================================================

`timescale 1ns/1ps

module tb_adaptive_timing_controller;

    localparam [1:0] LEVEL_LOW     = 2'b00;
    localparam [1:0] LEVEL_MEDIUM  = 2'b01;
    localparam [1:0] LEVEL_HIGH    = 2'b10;
    localparam [1:0] LEVEL_INVALID = 2'b11;

    reg        clk;
    reg        rst;
    reg  [1:0] density_level_a;
    reg  [1:0] density_level_b;
    reg        timing_update_enable;

    wire [7:0] green_a;
    wire [7:0] green_b;
    wire       timing_valid;

    // Second instance with out-of-range LOW (2 < MIN=4) and HIGH (30 > MAX=20)
    // to prove hardware clamping strictly enforces [MIN_GREEN_TIME, MAX_GREEN_TIME].
    wire [7:0] clamp_a;
    wire [7:0] clamp_b;
    wire       clamp_valid;

    integer pass_count;
    integer fail_count;

    adaptive_timing_controller #(
        .COUNTER_WIDTH   (8),
        .MIN_GREEN_TIME  (4),
        .BASE_GREEN_TIME (10),
        .MAX_GREEN_TIME  (20),
        .LOW_GREEN_TIME  (6),
        .HIGH_GREEN_TIME (16)
    ) dut (
        .clk                   (clk),
        .rst                   (rst),
        .density_level_a       (density_level_a),
        .density_level_b       (density_level_b),
        .timing_update_enable  (timing_update_enable),
        .adaptive_green_time_a (green_a),
        .adaptive_green_time_b (green_b),
        .timing_valid          (timing_valid)
    );

    adaptive_timing_controller #(
        .COUNTER_WIDTH   (8),
        .MIN_GREEN_TIME  (4),
        .BASE_GREEN_TIME (10),
        .MAX_GREEN_TIME  (20),
        .LOW_GREEN_TIME  (2),   // Intentionally below MIN_GREEN_TIME
        .HIGH_GREEN_TIME (30)   // Intentionally above MAX_GREEN_TIME
    ) dut_clamp (
        .clk                   (clk),
        .rst                   (rst),
        .density_level_a       (density_level_a),
        .density_level_b       (density_level_b),
        .timing_update_enable  (timing_update_enable),
        .adaptive_green_time_a (clamp_a),
        .adaptive_green_time_b (clamp_b),
        .timing_valid          (clamp_valid)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task report_check;
        input            cond;
        input [8*76-1:0] name;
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
        $dumpfile("sim/waveforms/adaptive_timing_waveform.vcd");
        $dumpvars(0, tb_adaptive_timing_controller);

        pass_count           = 0;
        fail_count           = 0;
        rst                  = 1'b1;
        density_level_a      = LEVEL_LOW;
        density_level_b      = LEVEL_LOW;
        timing_update_enable = 1'b0;

        // T11: Reset default timing
        repeat (3) @(posedge clk); #1;
        report_check(green_a == 8'd10 && green_b == 8'd10 && !timing_valid,
                     "T11: Reset sets BASE_GREEN_TIME=10 and timing_valid=0");
        @(negedge clk); rst = 1'b0;

        // T12: Low density timing
        @(negedge clk);
        density_level_a      = LEVEL_LOW;
        density_level_b      = LEVEL_LOW;
        timing_update_enable = 1'b1;
        @(posedge clk); #1;
        report_check(green_a == 8'd6 && green_b == 8'd6 && timing_valid,
                     "T12: LOW density maps to LOW_GREEN_TIME=6");

        // T13: Medium density timing
        @(negedge clk);
        density_level_a      = LEVEL_MEDIUM;
        density_level_b      = LEVEL_MEDIUM;
        @(posedge clk); #1;
        report_check(green_a == 8'd10 && green_b == 8'd10,
                     "T13: MEDIUM density maps to BASE_GREEN_TIME=10");

        // T14: High density timing
        @(negedge clk);
        density_level_a      = LEVEL_HIGH;
        density_level_b      = LEVEL_HIGH;
        @(posedge clk); #1;
        report_check(green_a == 8'd16 && green_b == 8'd16,
                     "T14: HIGH density maps to HIGH_GREEN_TIME=16");

        // T15 & T19: Independent & simultaneous density changes (A=LOW, B=HIGH)
        @(negedge clk);
        density_level_a      = LEVEL_LOW;
        density_level_b      = LEVEL_HIGH;
        @(posedge clk); #1;
        report_check(green_a == 8'd6 && green_b == 8'd16,
                     "T15/T19: Independent simultaneous update A=6, B=16");

        // T16 & T17: Minimum & Maximum green clamping (dut_clamp has LOW=2, HIGH=30)
        report_check(clamp_a == 8'd4, "T16: Clamped LOW=2 up to MIN_GREEN_TIME=4");
        report_check(clamp_b == 8'd20, "T17: Clamped HIGH=30 down to MAX_GREEN_TIME=20");

        // T18: Timing update disabled holds previous values
        @(negedge clk);
        timing_update_enable = 1'b0;
        density_level_a      = LEVEL_HIGH;
        density_level_b      = LEVEL_LOW;
        repeat (3) @(posedge clk); #1;
        report_check(green_a == 8'd6 && green_b == 8'd16 && !timing_valid,
                     "T18: Update disabled holds previous green durations");

        // T20: Invalid density code (2'b11) falls back safely to BASE_GREEN_TIME=10
        @(negedge clk);
        density_level_a      = LEVEL_INVALID;
        density_level_b      = LEVEL_INVALID;
        timing_update_enable = 1'b1;
        @(posedge clk); #1;
        report_check(green_a == 8'd10 && green_b == 8'd10,
                     "T20: Invalid density 2'b11 falls back to BASE_GREEN_TIME=10");

        $display("============================================================");
        $display("tb_adaptive_timing_controller SUMMARY: PASSED = %0d, FAILED = %0d", pass_count, fail_count);
        $display("============================================================");
        if (fail_count != 0) $fatal(1, "tb_adaptive_timing_controller FAILED");
        $finish;
    end

endmodule
