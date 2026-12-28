//==============================================================================
// Testbench   : tb_traffic_density
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 4 - Traffic Density Measurement Verification
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Coverage    : T01 through T10
//==============================================================================

`timescale 1ns/1ps

module tb_traffic_density;

    localparam [1:0] LEVEL_LOW    = 2'b00;
    localparam [1:0] LEVEL_MEDIUM = 2'b01;
    localparam [1:0] LEVEL_HIGH   = 2'b10;

    localparam COUNT_WIDTH    = 4;
    localparam WINDOW_CYCLES  = 16;
    localparam LOW_THRESHOLD  = 4;
    localparam HIGH_THRESHOLD = 10;

    reg                    clk;
    reg                    rst;
    reg                    vehicle_pulse_a;
    reg                    vehicle_pulse_b;
    reg                    measurement_enable;

    wire [COUNT_WIDTH-1:0] density_count_a;
    wire [COUNT_WIDTH-1:0] density_count_b;
    wire [1:0]             density_level_a;
    wire [1:0]             density_level_b;
    wire                   density_valid;

    integer pass_count;
    integer fail_count;
    integer cyc;

    traffic_density #(
        .COUNT_WIDTH    (COUNT_WIDTH),
        .WINDOW_CYCLES  (WINDOW_CYCLES),
        .LOW_THRESHOLD  (LOW_THRESHOLD),
        .HIGH_THRESHOLD (HIGH_THRESHOLD)
    ) dut (
        .clk                (clk),
        .rst                (rst),
        .vehicle_pulse_a    (vehicle_pulse_a),
        .vehicle_pulse_b    (vehicle_pulse_b),
        .measurement_enable (measurement_enable),
        .density_count_a    (density_count_a),
        .density_count_b    (density_count_b),
        .density_level_a    (density_level_a),
        .density_level_b    (density_level_b),
        .density_valid      (density_valid)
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

    task run_window;
        input integer pulses_a;
        input integer pulses_b;
        integer k;
        begin
            for (k = 0; k < WINDOW_CYCLES; k = k + 1) begin
                vehicle_pulse_a = (k < pulses_a);
                vehicle_pulse_b = (k < pulses_b);
                @(posedge clk);
                if (k < WINDOW_CYCLES - 1) @(negedge clk);
            end
            #1;
            @(negedge clk);
            vehicle_pulse_a = 1'b0;
            vehicle_pulse_b = 1'b0;
        end
    endtask

    initial begin
        $dumpfile("sim/waveforms/traffic_density_waveform.vcd");
        $dumpvars(0, tb_traffic_density);

        pass_count         = 0;
        fail_count         = 0;
        rst                = 1'b1;
        vehicle_pulse_a    = 1'b0;
        vehicle_pulse_b    = 1'b0;
        measurement_enable = 1'b0;

        // T01: Reset behavior
        repeat (3) @(posedge clk); #1;
        report_check(density_count_a == 0 && density_count_b == 0 &&
                     density_level_a == LEVEL_LOW && density_level_b == LEVEL_LOW && !density_valid,
                     "T01: Reset clears counts, sets LOW level, deasserts valid");
        @(negedge clk);
        rst                = 1'b0;
        measurement_enable = 1'b1;

        // T02: No vehicle pulses
        run_window(0, 0);
        report_check(density_count_a == 0 && density_count_b == 0 &&
                     density_level_a == LEVEL_LOW && density_valid,
                     "T02: Zero pulses classified as LOW with density_valid=1");

        // T03 & T04: Low (3) on A, Medium (7) on B simultaneously (also covers T08)
        run_window(3, 7);
        report_check(density_count_a == 3 && density_level_a == LEVEL_LOW,
                     "T03: 3 pulses classified as LOW");
        report_check(density_count_b == 7 && density_level_b == LEVEL_MEDIUM,
                     "T04: 7 pulses classified as MEDIUM");

        // T05 & T08: High (12) on A, Simultaneous High (11) on B
        run_window(12, 11);
        report_check(density_count_a == 12 && density_level_a == LEVEL_HIGH,
                     "T05: 12 pulses classified as HIGH");
        report_check(density_count_b == 11 && density_level_b == LEVEL_HIGH,
                     "T08: Simultaneous pulses counted independently on A & B");

        // T06: Counter saturation (20 pulses > 4-bit max 15)
        // Drive 16 pulses in a 16-cycle window; check max saturates cleanly without wrap
        run_window(16, 15);
        report_check(density_count_a == 15 && density_level_a == LEVEL_HIGH &&
                     density_count_b == 15 && density_level_b == LEVEL_HIGH,
                     "T06: Counter saturates at MAX_COUNT=15 without overflow");

        // T07: Measurement-window rollover (next window starts clean from 0)
        run_window(2, 0);
        report_check(density_count_a == 2 && density_count_b == 0 &&
                     density_level_a == LEVEL_LOW && density_level_b == LEVEL_LOW,
                     "T07: Window rollover resets accumulators cleanly");

        // T09: Measurement disabled holds outputs stable
        @(negedge clk);
        measurement_enable = 1'b0;
        vehicle_pulse_a    = 1'b1;
        vehicle_pulse_b    = 1'b1;
        repeat (5) @(posedge clk); #1;
        report_check(density_count_a == 2 && density_count_b == 0 && !density_valid,
                     "T09: Measurement disabled ignores pulses and holds outputs");
        @(negedge clk);
        vehicle_pulse_a    = 1'b0;
        vehicle_pulse_b    = 1'b0;
        measurement_enable = 1'b1;

        // T10: Reset during active measurement
        for (cyc = 0; cyc < 5; cyc = cyc + 1) begin
            @(negedge clk); vehicle_pulse_a = 1'b1;
            @(posedge clk);
        end
        @(negedge clk); rst = 1'b1; vehicle_pulse_a = 1'b0;
        @(posedge clk); #1;
        report_check(density_count_a == 0 && density_count_b == 0 && !density_valid,
                     "T10: Reset during measurement clears accumulators and outputs");

        $display("============================================================");
        $display("tb_traffic_density SUMMARY: PASSED = %0d, FAILED = %0d", pass_count, fail_count);
        $display("============================================================");
        if (fail_count != 0) $fatal(1, "tb_traffic_density FAILED");
        $finish;
    end

endmodule
