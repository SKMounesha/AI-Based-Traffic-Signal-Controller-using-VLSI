//==============================================================================
// Testbench   : tb_amtgc_top
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 3 - System Integration Verification
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Description : Integration-level self-checking testbench exercising the full
//               amtgc_top system:
//                 - Both junctions operating simultaneously (GREEN 10 vs 12)
//                 - Measured green-wave coordination offset (GW_OFFSET = 4)
//                 - Simultaneous pedestrian requests & mutual exclusion
//                 - Repeated simultaneous requests (fairness / zero starvation)
//                 - Emergency override during active pedestrian phase
//                 - Safe recovery after emergency override deassertion
//                 - Synchronous reset during active traffic
//                 - Continuous safety invariant monitors
//==============================================================================

`timescale 1ns/1ps

module tb_amtgc_top;

    localparam [2:0] LIGHT_RED    = 3'b100;
    localparam [2:0] LIGHT_YELLOW = 3'b010;
    localparam [2:0] LIGHT_GREEN  = 3'b001;

    localparam GW_OFFSET = 4;

    reg        clk;
    reg        rst;
    reg        emergency_override;
    reg        ped_req_a;
    reg        ped_req_b;

    wire [2:0] lights_ns_a;
    wire [2:0] lights_ew_a;
    wire       ped_light_a;

    wire [2:0] lights_ns_b;
    wire [2:0] lights_ew_b;
    wire       ped_light_b;

    integer pass_count;
    integer fail_count;
    integer safety_errors;
    integer cycle_cnt;
    integer t_ns_green_a;
    integer t_ns_green_b;
    integer gw_delta;
    integer grant_cnt_a;
    integer grant_cnt_b;
    integer prev_grant;      // 0 = none, 1 = A, 2 = B
    integer alt_violations;
    integer cyc;
    reg     monitors_en;
    reg     prev_ns_g_a;
    reg     prev_ns_g_b;
    reg     prev_pg_a;
    reg     prev_pg_b;

    // Instantiate full AMTGC top-level system (named port connections only)
    amtgc_top #(
        .COUNTER_WIDTH (8),
        .GW_OFFSET     (GW_OFFSET),
        .GREEN_TIME_A  (10),
        .YELLOW_TIME_A (3),
        .RED_TIME_A    (2),
        .PED_TIME_A    (5),
        .GREEN_TIME_B  (12),
        .YELLOW_TIME_B (3),
        .RED_TIME_B    (2),
        .PED_TIME_B    (5)
    ) dut (
        .clk                (clk),
        .rst                (rst),
        .emergency_override (emergency_override),
        .ped_req_a          (ped_req_a),
        .ped_req_b          (ped_req_b),
        .lights_ns_a        (lights_ns_a),
        .lights_ew_a        (lights_ew_a),
        .ped_light_a        (ped_light_a),
        .lights_ns_b        (lights_ns_b),
        .lights_ew_b        (lights_ew_b),
        .ped_light_b        (ped_light_b)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task report_check;
        input        cond;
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

    // Cycle counter & continuous safety / arbitration monitors
    always @(posedge clk) begin
        cycle_cnt <= cycle_cnt + 1;

        if (monitors_en && !rst) begin
            // Safety: no unknown X/Z values on critical outputs after reset
            if ((^lights_ns_a === 1'bx) || (^lights_ew_a === 1'bx) ||
                (^lights_ns_b === 1'bx) || (^lights_ew_b === 1'bx) ||
                (ped_light_a === 1'bx)  || (ped_light_b === 1'bx)) begin
                $display("[SAFETY FAIL] X/Z on traffic outputs at %0t", $time);
                safety_errors = safety_errors + 1;
            end

            // Safety: valid one-hot light encoding (no simultaneous Green+Yellow)
            if ((lights_ns_a != LIGHT_RED && lights_ns_a != LIGHT_YELLOW && lights_ns_a != LIGHT_GREEN) ||
                (lights_ew_a != LIGHT_RED && lights_ew_a != LIGHT_YELLOW && lights_ew_a != LIGHT_GREEN) ||
                (lights_ns_b != LIGHT_RED && lights_ns_b != LIGHT_YELLOW && lights_ns_b != LIGHT_GREEN) ||
                (lights_ew_b != LIGHT_RED && lights_ew_b != LIGHT_YELLOW && lights_ew_b != LIGHT_GREEN)) begin
                $display("[SAFETY FAIL] Invalid light encoding at %0t", $time);
                safety_errors = safety_errors + 1;
            end

            // Safety: NS and EW never simultaneously non-Red
            if ((lights_ns_a != LIGHT_RED) && (lights_ew_a != LIGHT_RED)) begin
                $display("[SAFETY FAIL] Junc A conflict NS=%b EW=%b at %0t", lights_ns_a, lights_ew_a, $time);
                safety_errors = safety_errors + 1;
            end
            if ((lights_ns_b != LIGHT_RED) && (lights_ew_b != LIGHT_RED)) begin
                $display("[SAFETY FAIL] Junc B conflict NS=%b EW=%b at %0t", lights_ns_b, lights_ew_b, $time);
                safety_errors = safety_errors + 1;
            end

            // Safety: pedestrian walk only during All-Red
            if (ped_light_a && (lights_ns_a != LIGHT_RED || lights_ew_a != LIGHT_RED)) begin
                $display("[SAFETY FAIL] ped_light_a active outside All-Red at %0t", $time);
                safety_errors = safety_errors + 1;
            end
            if (ped_light_b && (lights_ns_b != LIGHT_RED || lights_ew_b != LIGHT_RED)) begin
                $display("[SAFETY FAIL] ped_light_b active outside All-Red at %0t", $time);
                safety_errors = safety_errors + 1;
            end

            // Arbitration mutual exclusion: both grants can never be active together
            if (dut.ped_grant_a && dut.ped_grant_b) begin
                $display("[SAFETY FAIL] Simultaneous ped_grant_a & ped_grant_b at %0t", $time);
                safety_errors = safety_errors + 1;
            end

            // Track rising edges of ped_grant_a and ped_grant_b for fairness check
            if (dut.ped_grant_a && !prev_pg_a) begin
                grant_cnt_a = grant_cnt_a + 1;
                if (prev_grant == 1) alt_violations = alt_violations + 1;
                prev_grant = 1;
            end
            if (dut.ped_grant_b && !prev_pg_b) begin
                grant_cnt_b = grant_cnt_b + 1;
                if (prev_grant == 2) alt_violations = alt_violations + 1;
                prev_grant = 2;
            end
        end

        prev_ns_g_a <= (lights_ns_a == LIGHT_GREEN);
        prev_ns_g_b <= (lights_ns_b == LIGHT_GREEN);
        prev_pg_a   <= dut.ped_grant_a;
        prev_pg_b   <= dut.ped_grant_b;
    end

    initial begin
        $dumpfile("sim/waveforms/amtgc_top_waveform.vcd");
        $dumpvars(0, tb_amtgc_top);

        pass_count         = 0;
        fail_count         = 0;
        safety_errors      = 0;
        cycle_cnt          = 0;
        grant_cnt_a        = 0;
        grant_cnt_b        = 0;
        prev_grant         = 0;
        alt_violations     = 0;
        monitors_en        = 1'b0;
        prev_ns_g_a        = 1'b0;
        prev_ns_g_b        = 1'b0;
        prev_pg_a          = 1'b0;
        prev_pg_b          = 1'b0;

        rst                = 1'b1;
        emergency_override = 1'b0;
        ped_req_a          = 1'b0;
        ped_req_b          = 1'b0;

        //----------------------------------------------------------------------
        // T01: Initial synchronous reset
        //----------------------------------------------------------------------
        repeat (3) @(posedge clk);
        #1;
        report_check((lights_ns_a == LIGHT_RED && lights_ew_a == LIGHT_RED && !ped_light_a &&
                      lights_ns_b == LIGHT_RED && lights_ew_b == LIGHT_RED && !ped_light_b),
                     "T01: Initial reset holds both junctions in ALL_RED");
        @(negedge clk);
        rst         = 1'b0;
        monitors_en = 1'b1;

        //----------------------------------------------------------------------
        // T02: Measure Green-Wave coordination offset (first NS_GREEN A -> B)
        //----------------------------------------------------------------------
        t_ns_green_a = -1;
        t_ns_green_b = -1;
        for (cyc = 0; cyc < 20; cyc = cyc + 1) begin
            @(posedge clk);
            #1;
            if (t_ns_green_a == -1 && lights_ns_a == LIGHT_GREEN) t_ns_green_a = cycle_cnt;
            if (t_ns_green_b == -1 && lights_ns_b == LIGHT_GREEN) t_ns_green_b = cycle_cnt;
        end
        gw_delta = t_ns_green_b - t_ns_green_a;
        $display("[INFO] Measured Green-Wave Offset: tA=%0d, tB=%0d, delta=%0d cycles (target=%0d +/- 1)",
                 t_ns_green_a, t_ns_green_b, gw_delta, GW_OFFSET);
        report_check((t_ns_green_a != -1 && t_ns_green_b != -1 &&
                      gw_delta >= (GW_OFFSET - 1) && gw_delta <= (GW_OFFSET + 1)),
                     "T02: Green-Wave offset within GW_OFFSET (4 +/- 1) cycles");

        //----------------------------------------------------------------------
        // T03: Repeated simultaneous pedestrian requests (fairness, no starvation)
        //      Hold both ped_req_a and ped_req_b high across multiple cycles
        //      and verify strict round-robin alternation A -> B -> A -> B...
        //----------------------------------------------------------------------
        @(negedge clk);
        grant_cnt_a    = 0;
        grant_cnt_b    = 0;
        alt_violations = 0;
        prev_grant     = 0;
        ped_req_a      = 1'b1;
        ped_req_b      = 1'b1;

        // Run long enough for at least 10 alternating grants (5 A + 5 B)
        wait ((grant_cnt_a + grant_cnt_b) >= 10);
        @(negedge clk);
        ped_req_a = 1'b0;
        ped_req_b = 1'b0;

        $display("[INFO] Simultaneous Ped Grants: A=%0d, B=%0d, alt_violations=%0d",
                 grant_cnt_a, grant_cnt_b, alt_violations);
        report_check((grant_cnt_a >= 4 && grant_cnt_b >= 4 && alt_violations == 0),
                     "T03: Repeated simultaneous requests alternate fairly (zero starvation)");

        // Wait for any active pedestrian phase to finish cleanly
        repeat (20) @(posedge clk);

        //----------------------------------------------------------------------
        // T04: Emergency override during active PED_PHASE
        //----------------------------------------------------------------------
        @(negedge clk);
        ped_req_a = 1'b1;
        wait (ped_light_a == 1'b1);
        @(negedge clk);
        ped_req_a          = 1'b0;
        emergency_override = 1'b1;
        @(posedge clk);
        #1;
        report_check((!ped_light_a && !ped_light_b &&
                      lights_ns_a == LIGHT_RED && lights_ew_a == LIGHT_RED &&
                      lights_ns_b == LIGHT_RED && lights_ew_b == LIGHT_RED),
                     "T04: Emergency during PED_PHASE forces ALL_RED in <= 2 cycles");

        //----------------------------------------------------------------------
        // T05: Safe recovery after emergency override deassertion
        //----------------------------------------------------------------------
        repeat (4) @(posedge clk);
        @(negedge clk);
        emergency_override = 1'b0;
        repeat (5) @(posedge clk);
        #1;
        report_check((lights_ns_a == LIGHT_GREEN),
                     "T05: Recovery resumes safely from ALL_RED into NS_GREEN");

        //----------------------------------------------------------------------
        // T06: Synchronous reset during active operation
        //----------------------------------------------------------------------
        @(negedge clk);
        rst = 1'b1;
        @(posedge clk);
        #1;
        report_check((lights_ns_a == LIGHT_RED && lights_ew_a == LIGHT_RED &&
                      lights_ns_b == LIGHT_RED && lights_ew_b == LIGHT_RED &&
                      !dut.ped_grant_a && !dut.ped_grant_b),
                     "T06: Mid-operation synchronous reset clears both junctions & arbiter");
        @(negedge clk);
        rst = 1'b0;
        repeat (10) @(posedge clk);

        //----------------------------------------------------------------------
        // T07: Overall safety invariants
        //----------------------------------------------------------------------
        report_check(safety_errors == 0,
                     "T07: Zero safety, conflict, or grant mutual-exclusion errors");

        $display("============================================================");
        $display("tb_amtgc_top SUMMARY: PASSED = %0d, FAILED = %0d", pass_count, fail_count);
        $display("============================================================");
        if (fail_count != 0 || safety_errors != 0) $fatal(1, "tb_amtgc_top FAILED");
        $finish;
    end

endmodule
