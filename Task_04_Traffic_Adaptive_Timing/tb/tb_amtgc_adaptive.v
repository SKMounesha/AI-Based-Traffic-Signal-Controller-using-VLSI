//==============================================================================
// Testbench   : tb_amtgc_adaptive
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 4 - Integrated Traffic-Adaptive System Verification
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Coverage    : T21 through T30
//==============================================================================

`timescale 1ns/1ps

module tb_amtgc_adaptive;

    localparam [2:0] LIGHT_RED    = 3'b100;
    localparam [2:0] LIGHT_YELLOW = 3'b010;
    localparam [2:0] LIGHT_GREEN  = 3'b001;

    localparam [1:0] LEVEL_LOW    = 2'b00;
    localparam [1:0] LEVEL_MEDIUM = 2'b01;
    localparam [1:0] LEVEL_HIGH   = 2'b10;

    localparam GW_OFFSET = 4;

    reg        clk;
    reg        rst;
    reg        emergency_override;
    reg        ped_req_a;
    reg        ped_req_b;
    reg        vehicle_pulse_a;
    reg        vehicle_pulse_b;
    reg        measurement_enable;
    reg        adaptive_en;

    wire [2:0] lights_ns_a;
    wire [2:0] lights_ew_a;
    wire       ped_light_a;
    wire [2:0] lights_ns_b;
    wire [2:0] lights_ew_b;
    wire       ped_light_b;
    wire [3:0] density_count_a;
    wire [3:0] density_count_b;
    wire [1:0] density_level_a;
    wire [1:0] density_level_b;
    wire [7:0] adaptive_green_time_a;
    wire [7:0] adaptive_green_time_b;

    integer pass_count;
    integer fail_count;
    integer safety_errors;
    integer cycle_cnt;
    integer t_a, t_b, gw_delta;
    integer green_dur;
    integer k;
    reg     monitors_en;

    amtgc_adaptive_top #(
        .COUNTER_WIDTH   (8),
        .COUNT_WIDTH     (4),
        .WINDOW_CYCLES   (16),
        .LOW_THRESHOLD   (4),
        .HIGH_THRESHOLD  (10),
        .MIN_GREEN_TIME  (4),
        .BASE_GREEN_TIME (10),
        .MAX_GREEN_TIME  (20),
        .LOW_GREEN_TIME  (6),
        .HIGH_GREEN_TIME (16),
        .GW_OFFSET       (GW_OFFSET),
        .GREEN_TIME_A    (10),
        .YELLOW_TIME_A   (3),
        .RED_TIME_A      (2),
        .PED_TIME_A      (5),
        .GREEN_TIME_B    (12),
        .YELLOW_TIME_B   (3),
        .RED_TIME_B      (2),
        .PED_TIME_B      (5)
    ) dut (
        .clk                   (clk),
        .rst                   (rst),
        .emergency_override    (emergency_override),
        .ped_req_a             (ped_req_a),
        .ped_req_b             (ped_req_b),
        .vehicle_pulse_a       (vehicle_pulse_a),
        .vehicle_pulse_b       (vehicle_pulse_b),
        .measurement_enable    (measurement_enable),
        .adaptive_en           (adaptive_en),
        .lights_ns_a           (lights_ns_a),
        .lights_ew_a           (lights_ew_a),
        .ped_light_a           (ped_light_a),
        .lights_ns_b           (lights_ns_b),
        .lights_ew_b           (lights_ew_b),
        .ped_light_b           (ped_light_b),
        .density_count_a       (density_count_a),
        .density_count_b       (density_count_b),
        .density_level_a       (density_level_a),
        .density_level_b       (density_level_b),
        .adaptive_green_time_a (adaptive_green_time_a),
        .adaptive_green_time_b (adaptive_green_time_b)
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

    task apply_density_window;
        input integer pa;
        input integer pb;
        integer idx;
        begin
            // Align cleanly to the start of a traffic_density measurement window
            wait (dut.u_traffic_density.win_cnt == 0);
            @(negedge clk);
            for (idx = 0; idx < 16; idx = idx + 1) begin
                vehicle_pulse_a = (idx < pa);
                vehicle_pulse_b = (idx < pb);
                @(posedge clk);
                if (idx < 15) @(negedge clk);
            end
            #1;
            @(negedge clk);
            vehicle_pulse_a = 1'b0;
            vehicle_pulse_b = 1'b0;
            // Wait 1 extra cycle for adaptive_timing_controller to register density_valid
            @(posedge clk); #1;
        end
    endtask

    task measure_next_ns_green_a;
        output integer dur;
        begin
            wait (lights_ns_a != LIGHT_GREEN);
            wait (lights_ns_a == LIGHT_GREEN);
            dur = 0;
            while (lights_ns_a == LIGHT_GREEN) begin
                @(posedge clk); #1;
                dur = dur + 1;
            end
        end
    endtask

    // Continuous safety monitors
    always @(posedge clk) begin
        cycle_cnt <= cycle_cnt + 1;
        if (monitors_en && !rst) begin
            if ((lights_ns_a != LIGHT_RED) && (lights_ew_a != LIGHT_RED)) begin
                $display("[SAFETY FAIL] Junc A conflict at %0t", $time);
                safety_errors = safety_errors + 1;
            end
            if ((lights_ns_b != LIGHT_RED) && (lights_ew_b != LIGHT_RED)) begin
                $display("[SAFETY FAIL] Junc B conflict at %0t", $time);
                safety_errors = safety_errors + 1;
            end
            if (dut.ped_grant_a && dut.ped_grant_b) begin
                $display("[SAFETY FAIL] Simultaneous ped grants at %0t", $time);
                safety_errors = safety_errors + 1;
            end
            if ((^lights_ns_a === 1'bx) || (^lights_ew_a === 1'bx) ||
                (^lights_ns_b === 1'bx) || (^lights_ew_b === 1'bx)) begin
                $display("[SAFETY FAIL] X/Z on outputs at %0t", $time);
                safety_errors = safety_errors + 1;
            end
        end
    end

    initial begin
        $dumpfile("sim/waveforms/amtgc_adaptive_waveform.vcd");
        $dumpvars(0, tb_amtgc_adaptive);

        pass_count         = 0;
        fail_count         = 0;
        safety_errors      = 0;
        cycle_cnt          = 0;
        monitors_en        = 1'b0;
        rst                = 1'b1;
        emergency_override = 1'b0;
        ped_req_a          = 1'b0;
        ped_req_b          = 1'b0;
        vehicle_pulse_a    = 1'b0;
        vehicle_pulse_b    = 1'b0;
        measurement_enable = 1'b0;
        adaptive_en        = 1'b1;

        // T21: Integrated system reset
        repeat (3) @(posedge clk); #1;
        report_check(lights_ns_a == LIGHT_RED && lights_ew_a == LIGHT_RED &&
                     lights_ns_b == LIGHT_RED && lights_ew_b == LIGHT_RED &&
                     adaptive_green_time_a == 8'd10 && adaptive_green_time_b == 8'd10,
                     "T21: Integrated reset sets ALL_RED and BASE_GREEN_TIME=10");

        @(negedge clk);
        rst                = 1'b0;
        measurement_enable = 1'b0;
        monitors_en        = 1'b1;

        // T29: Green-Wave coordination check at initial startup
        t_a = -1; t_b = -1;
        for (k = 0; k < 18; k = k + 1) begin
            @(posedge clk); #1;
            if (t_a == -1 && lights_ns_a == LIGHT_GREEN) t_a = cycle_cnt;
            if (t_b == -1 && lights_ns_b == LIGHT_GREEN) t_b = cycle_cnt;
        end
        gw_delta = t_b - t_a;
        $display("[INFO] Adaptive Green-Wave Offset: tA=%0d, tB=%0d, delta=%0d cycles", t_a, t_b, gw_delta);
        report_check(gw_delta >= (GW_OFFSET - 1) && gw_delta <= (GW_OFFSET + 1),
                     "T29: Green-wave offset preserved during adaptive operation");

        // T22: Low-density adaptive operation (2 pulses -> LOW -> green=6)
        @(negedge clk); measurement_enable = 1'b1;
        apply_density_window(2, 2);
        @(negedge clk); measurement_enable = 1'b0;
        report_check(density_level_a == LEVEL_LOW && adaptive_green_time_a == 8'd6,
                     "T22a: LOW density sets adaptive_green_time_a=6");
        measure_next_ns_green_a(green_dur);
        report_check(green_dur == 6, "T22b: Junction A NS_GREEN actually ran 6 cycles (LOW)");

        // T23: Medium-density adaptive operation (7 pulses -> MEDIUM -> green=10)
        @(negedge clk); measurement_enable = 1'b1;
        apply_density_window(7, 7);
        @(negedge clk); measurement_enable = 1'b0;
        report_check(density_level_a == LEVEL_MEDIUM && adaptive_green_time_a == 8'd10,
                     "T23a: MEDIUM density sets adaptive_green_time_a=10");
        measure_next_ns_green_a(green_dur);
        report_check(green_dur == 10, "T23b: Junction A NS_GREEN actually ran 10 cycles (MEDIUM)");

        // T24 & T25: High-density adaptive operation (13 pulses -> HIGH -> green=16)
        @(negedge clk); measurement_enable = 1'b1;
        apply_density_window(13, 12);
        @(negedge clk); measurement_enable = 1'b0;
        report_check(density_level_a == LEVEL_HIGH && adaptive_green_time_a == 8'd16 &&
                     density_level_b == LEVEL_HIGH && adaptive_green_time_b == 8'd16,
                     "T24/T25a: HIGH density dynamically updates both junctions to 16");
        measure_next_ns_green_a(green_dur);
        report_check(green_dur == 16, "T24b: Junction A NS_GREEN actually ran 16 cycles (HIGH)");

        // T26: Adaptive timing disabled preserves legacy fixed GREEN_TIME=10
        @(negedge clk); adaptive_en = 1'b0;
        measure_next_ns_green_a(green_dur);
        report_check(green_dur == 10, "T26: adaptive_en=0 restores fixed GREEN_TIME=10");
        @(negedge clk); adaptive_en = 1'b1;

        // T27: Pedestrian request during adaptive operation
        @(negedge clk); ped_req_a = 1'b1;
        wait (ped_light_a == 1'b1);
        @(negedge clk); ped_req_a = 1'b0;
        report_check(ped_light_a && lights_ns_a == LIGHT_RED && lights_ew_a == LIGHT_RED,
                     "T27: Pedestrian phase serviced safely during adaptive mode");

        // T28: Emergency override during adaptive operation
        @(negedge clk); emergency_override = 1'b1;
        @(posedge clk); #1;
        report_check(!ped_light_a && lights_ns_a == LIGHT_RED && lights_ew_a == LIGHT_RED &&
                     lights_ns_b == LIGHT_RED && lights_ew_b == LIGHT_RED,
                     "T28: Emergency override forces ALL_RED in adaptive mode");
        @(negedge clk); emergency_override = 1'b0;

        // T30: Overall safety invariant check
        report_check(safety_errors == 0, "T30: Zero traffic signal safety violations");

        $display("============================================================");
        $display("tb_amtgc_adaptive SUMMARY: PASSED = %0d, FAILED = %0d", pass_count, fail_count);
        $display("============================================================");
        if (fail_count != 0 || safety_errors != 0) $fatal(1, "tb_amtgc_adaptive FAILED");
        $finish;
    end

endmodule
