//==============================================================================
// Testbench   : tb_junction_controller
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 2 - Self-Checking Junction Controller Verification
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Description : Instantiates Junction A (GREEN=10) and Junction B (GREEN=12)
//               with different parameters, verifies all 20 test scenarios,
//               runs continuous safety invariant checks, and dumps VCD.
//==============================================================================

`timescale 1ns/1ps

module tb_junction_controller;

    localparam [2:0] LIGHT_RED    = 3'b100;
    localparam [2:0] LIGHT_YELLOW = 3'b010;
    localparam [2:0] LIGHT_GREEN  = 3'b001;

    localparam [2:0] ST_ALL_RED   = 3'd0;
    localparam [2:0] ST_NS_GREEN  = 3'd1;
    localparam [2:0] ST_NS_YELLOW = 3'd2;
    localparam [2:0] ST_EW_GREEN  = 3'd3;
    localparam [2:0] ST_EW_YELLOW = 3'd4;
    localparam [2:0] ST_PED_PHASE = 3'd5;

    reg        clk;
    reg        rst;
    reg        emergency_override;
    reg        ped_grant_a;
    reg        ped_grant_b;
    reg        ns_green_enable_b;

    wire [2:0] lights_ns_a;
    wire [2:0] lights_ew_a;
    wire       ped_light_a;
    wire       ped_done_a;
    wire       ns_green_a;

    wire [2:0] lights_ns_b;
    wire [2:0] lights_ew_b;
    wire       ped_light_b;
    wire       ped_done_b;
    wire       ns_green_b;

    integer pass_count;
    integer fail_count;
    integer safety_errors;
    integer ped_done_cnt_a;
    integer cyc;
    integer ns_g_cnt_a;
    integer ns_g_cnt_b;
    integer ns_y_cnt_a;
    integer ew_g_cnt_a;
    integer ew_y_cnt_a;
    integer ped_cnt_a;

    reg [2:0] prev_ns_a;
    reg [2:0] prev_ew_a;
    reg       monitors_en;

    // Junction A: GREEN=10, YELLOW=3, RED=2, PED=5, COUNTER_WIDTH=8
    junction_controller #(
        .GREEN_TIME    (10),
        .YELLOW_TIME   (3),
        .RED_TIME      (2),
        .PED_TIME      (5),
        .COUNTER_WIDTH (8)
    ) u_junc_a (
        .clk                (clk),
        .rst                (rst),
        .emergency_override (emergency_override),
        .ped_grant          (ped_grant_a),
        .ns_green_enable    (1'b1),
        .lights_ns          (lights_ns_a),
        .lights_ew          (lights_ew_a),
        .ped_light          (ped_light_a),
        .ped_done           (ped_done_a),
        .ns_green           (ns_green_a)
    );

    // Junction B: GREEN=12, YELLOW=3, RED=2, PED=5, COUNTER_WIDTH=8
    junction_controller #(
        .GREEN_TIME    (12),
        .YELLOW_TIME   (3),
        .RED_TIME      (2),
        .PED_TIME      (5),
        .COUNTER_WIDTH (8)
    ) u_junc_b (
        .clk                (clk),
        .rst                (rst),
        .emergency_override (emergency_override),
        .ped_grant          (ped_grant_b),
        .ns_green_enable    (ns_green_enable_b),
        .lights_ns          (lights_ns_b),
        .lights_ew          (lights_ew_b),
        .ped_light          (ped_light_b),
        .ped_done           (ped_done_b),
        .ns_green           (ns_green_b)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task report_check;
        input        cond;
        input [8*72-1:0] name;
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

    // Continuous automated safety invariant monitors
    always @(posedge clk) begin
        if (monitors_en && !rst) begin
            // 1. No conflicting traffic-light outputs (NS and EW never simultaneously non-Red)
            if ((lights_ns_a != LIGHT_RED) && (lights_ew_a != LIGHT_RED)) begin
                $display("[SAFETY FAIL] Junc A conflict NS=%b EW=%b at %0t", lights_ns_a, lights_ew_a, $time);
                safety_errors = safety_errors + 1;
            end
            if ((lights_ns_b != LIGHT_RED) && (lights_ew_b != LIGHT_RED)) begin
                $display("[SAFETY FAIL] Junc B conflict NS=%b EW=%b at %0t", lights_ns_b, lights_ew_b, $time);
                safety_errors = safety_errors + 1;
            end

            // 2. Valid one-hot traffic light encoding
            if ((lights_ns_a != LIGHT_RED && lights_ns_a != LIGHT_YELLOW && lights_ns_a != LIGHT_GREEN) ||
                (lights_ew_a != LIGHT_RED && lights_ew_a != LIGHT_YELLOW && lights_ew_a != LIGHT_GREEN)) begin
                $display("[SAFETY FAIL] Illegal light encoding Junc A at %0t", $time);
                safety_errors = safety_errors + 1;
            end

            // 3. Missing All-Red clearance check (never direct Yellow -> opposing Green)
            if ((prev_ns_a == LIGHT_YELLOW && lights_ew_a == LIGHT_GREEN) ||
                (prev_ew_a == LIGHT_YELLOW && lights_ns_a == LIGHT_GREEN)) begin
                $display("[SAFETY FAIL] Missing All-Red clearance at %0t", $time);
                safety_errors = safety_errors + 1;
            end

            // 4. Pedestrian output only during PED_PHASE (and All-Red)
            if (ped_light_a && ((lights_ns_a != LIGHT_RED) || (lights_ew_a != LIGHT_RED) ||
                (u_junc_a.state != ST_PED_PHASE))) begin
                $display("[SAFETY FAIL] ped_light_a active outside ST_PED_PHASE at %0t", $time);
                safety_errors = safety_errors + 1;
            end

            // 5. Illegal FSM state check
            if (u_junc_a.state > ST_PED_PHASE || u_junc_b.state > ST_PED_PHASE) begin
                $display("[SAFETY FAIL] Illegal FSM state at %0t", $time);
                safety_errors = safety_errors + 1;
            end

            if (ped_done_a) ped_done_cnt_a = ped_done_cnt_a + 1;
        end
        prev_ns_a <= lights_ns_a;
        prev_ew_a <= lights_ew_a;
    end

    initial begin
        $dumpfile("sim/waveforms/junction_waveform.vcd");
        $dumpvars(0, tb_junction_controller);

        pass_count        = 0;
        fail_count        = 0;
        safety_errors     = 0;
        ped_done_cnt_a    = 0;
        monitors_en       = 1'b0;
        rst               = 1'b1;
        emergency_override= 1'b0;
        ped_grant_a       = 1'b0;
        ped_grant_b       = 1'b0;
        ns_green_enable_b = 1'b1;
        prev_ns_a         = LIGHT_RED;
        prev_ew_a         = LIGHT_RED;

        // 1. Initial reset
        repeat (3) @(posedge clk);
        #1;
        report_check((lights_ns_a == LIGHT_RED && lights_ew_a == LIGHT_RED && !ped_light_a &&
                      lights_ns_b == LIGHT_RED && lights_ew_b == LIGHT_RED && !ped_light_b),
                     "T01: Initial synchronous reset sets both junctions to ALL_RED");
        @(negedge clk);
        rst         = 1'b0;
        monitors_en = 1'b1;

        // 2-8. Measure complete traffic cycle & parameterized timing (A=10, B=12)
        ns_g_cnt_a = 0; ns_g_cnt_b = 0;
        ns_y_cnt_a = 0; ew_g_cnt_a = 0; ew_y_cnt_a = 0;

        repeat (31) begin
            @(posedge clk);
            #1;
            if (lights_ns_a == LIGHT_GREEN)  ns_g_cnt_a = ns_g_cnt_a + 1;
            if (lights_ns_b == LIGHT_GREEN)  ns_g_cnt_b = ns_g_cnt_b + 1;
            if (lights_ns_a == LIGHT_YELLOW) ns_y_cnt_a = ns_y_cnt_a + 1;
            if (lights_ew_a == LIGHT_GREEN)  ew_g_cnt_a = ew_g_cnt_a + 1;
            if (lights_ew_a == LIGHT_YELLOW) ew_y_cnt_a = ew_y_cnt_a + 1;
        end

        report_check(ns_g_cnt_a == 10, "T02/T08a: Junction A NS_GREEN = 10 cycles");
        report_check(ns_y_cnt_a == 3,  "T03: Junction A NS_YELLOW = 3 cycles");
        report_check(ew_g_cnt_a == 10, "T05: Junction A EW_GREEN = 10 cycles");
        report_check(ew_y_cnt_a == 3,  "T06: Junction A EW_YELLOW = 3 cycles");
        report_check(ns_g_cnt_b == 12, "T08b: Junction B NS_GREEN = 12 cycles (parameterized)");

        // 9, 12, 13. Pedestrian grant during NS_GREEN, held until completion (not re-serviced)
        wait (lights_ns_a == LIGHT_GREEN);
        @(negedge clk);
        ped_done_cnt_a = 0;
        ped_grant_a    = 1'b1;
        wait (ped_light_a == 1'b1);
        ped_cnt_a = 0;
        while (ped_light_a == 1'b1) begin
            @(posedge clk);
            #1;
            ped_cnt_a = ped_cnt_a + 1;
        end
        report_check(ped_cnt_a == 5, "T09/T12: Pedestrian phase lasts PED_TIME=5 cycles");
        @(posedge clk); // Allow synchronous monitor to sample the 1-cycle ped_done_a pulse
        #1;
        report_check(ped_done_cnt_a == 1, "T12b: ped_done_a pulses once on completion");

        // Hold ped_grant_a high through next cycle to prove no duplicate servicing
        repeat (20) @(posedge clk);
        report_check(ped_done_cnt_a == 1, "T13: Held ped_grant_a is NOT repeatedly serviced");
        @(negedge clk);
        ped_grant_a = 1'b0;

        // 10. Pedestrian grant during EW_GREEN
        wait (lights_ew_a == LIGHT_GREEN);
        @(negedge clk);
        ped_done_cnt_a = 0;
        ped_grant_a    = 1'b1;
        wait (ped_done_a == 1'b1);
        @(posedge clk); // Allow monitor to sample ped_done_a pulse
        #1;
        @(negedge clk);
        ped_grant_a = 1'b0;
        report_check(ped_done_cnt_a == 1, "T10: Pedestrian grant during EW_GREEN serviced safely");

        // 11. Pedestrian grant during NS_YELLOW
        wait (lights_ns_a == LIGHT_YELLOW);
        @(negedge clk);
        ped_done_cnt_a = 0;
        ped_grant_a    = 1'b1;
        wait (ped_done_a == 1'b1);
        @(posedge clk); // Allow monitor to sample ped_done_a pulse
        #1;
        @(negedge clk);
        ped_grant_a = 1'b0;
        report_check(ped_done_cnt_a == 1, "T11: Pedestrian grant during Yellow serviced safely");

        // 14. Emergency during NS_GREEN
        wait (lights_ns_a == LIGHT_GREEN);
        @(negedge clk);
        emergency_override = 1'b1;
        @(posedge clk);
        #1;
        report_check((lights_ns_a == LIGHT_RED && lights_ew_a == LIGHT_RED && !ped_light_a &&
                      lights_ns_b == LIGHT_RED && lights_ew_b == LIGHT_RED && !ped_light_b),
                     "T14: Emergency during NS_GREEN forces ALL_RED on next rising clock edge");
        repeat (3) @(posedge clk);
        @(negedge clk);
        emergency_override = 1'b0;

        // 17. Emergency recovery (starts cleanly from ALL_RED -> NS_GREEN)
        repeat (4) @(posedge clk);
        #1;
        report_check(lights_ns_a == LIGHT_GREEN, "T17: Emergency recovery restarts cleanly into NS_GREEN");

        // 15. Emergency during EW_YELLOW
        wait (lights_ew_a == LIGHT_YELLOW);
        @(negedge clk);
        emergency_override = 1'b1;
        @(posedge clk);
        #1;
        report_check((lights_ns_a == LIGHT_RED && lights_ew_a == LIGHT_RED),
                     "T15: Emergency during EW_YELLOW forces ALL_RED on next clock edge");
        @(negedge clk);
        emergency_override = 1'b0;

        // 16. Emergency during pedestrian phase
        @(negedge clk);
        ped_grant_a = 1'b1;
        wait (ped_light_a == 1'b1);
        @(negedge clk);
        emergency_override = 1'b1;
        @(posedge clk);
        #1;
        report_check((!ped_light_a && lights_ns_a == LIGHT_RED && lights_ew_a == LIGHT_RED),
                     "T16: Emergency during PED_PHASE clears ped_light and forces ALL_RED");
        @(negedge clk);
        ped_grant_a        = 1'b0;
        emergency_override = 1'b0;

        // 18. Synchronous reset during active operation
        wait (lights_ns_a == LIGHT_GREEN);
        @(negedge clk);
        rst = 1'b1;
        @(posedge clk);
        #1;
        report_check((lights_ns_a == LIGHT_RED && lights_ew_a == LIGHT_RED && !ped_light_a),
                     "T18: Synchronous reset during operation returns to ALL_RED");
        @(negedge clk);
        ns_green_enable_b = 1'b0;
        rst               = 1'b0;

        // 19. Junction B ns_green_enable gating (synchronized to actual ST_ALL_RED state)
        // Wait until Junction B reaches ST_ALL_RED with next_is_ew==0 and its
        // mandatory ALL_RED clearance timer has completed (all_red_done_held==1).
        wait (u_junc_b.state == ST_ALL_RED &&
              u_junc_b.next_is_ew == 1'b0 &&
              u_junc_b.all_red_done_held == 1'b1);
        repeat (3) @(posedge clk);
        #1;
        report_check((lights_ns_b == LIGHT_RED && lights_ew_b == LIGHT_RED && u_junc_b.state == ST_ALL_RED),
                     "T19a: Junction B holds ST_ALL_RED when ns_green_enable=0 (next_is_ew=0)");
        @(negedge clk);
        ns_green_enable_b = 1'b1;
        @(posedge clk);
        #1;
        report_check((lights_ns_b == LIGHT_GREEN && u_junc_b.state == ST_NS_GREEN),
                     "T19b: Junction B enters ST_NS_GREEN when ns_green_enable=1");

        // 20. Final safety invariant summary
        report_check(safety_errors == 0, "T04/T07/T20: Zero safety invariant or All-Red clearance errors");

        $display("============================================================");
        $display("tb_junction_controller SUMMARY: PASSED = %0d, FAILED = %0d", pass_count, fail_count);
        $display("============================================================");
        $finish;
    end

endmodule
