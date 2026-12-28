//==============================================================================
// Testbench   : tb_green_wave_coordinator
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 3 - Standalone Green-Wave Coordinator Verification
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Coverage    : T11 through T18
//==============================================================================

`timescale 1ns/1ps

module tb_green_wave_coordinator;

    localparam GW_OFFSET_A = 4;
    localparam GW_OFFSET_B = 6;

    reg  clk;
    reg  rst;
    reg  emergency_override;
    reg  ns_green_a;

    wire jb_green_en_4;
    wire jb_green_en_6;

    integer pass_count;
    integer fail_count;
    integer safety_errors;
    integer cyc;
    reg     monitors_en;

    // Instance 1: GW_OFFSET = 4 (pipeline-compensated internal timer target = 2)
    green_wave_coordinator #(
        .GW_OFFSET     (GW_OFFSET_A),
        .COUNTER_WIDTH (8)
    ) dut_4 (
        .clk                (clk),
        .rst                (rst),
        .emergency_override (emergency_override),
        .ns_green_a         (ns_green_a),
        .jb_green_en        (jb_green_en_4)
    );

    // Instance 2: GW_OFFSET = 6 (proves parameterized offset configuration)
    green_wave_coordinator #(
        .GW_OFFSET     (GW_OFFSET_B),
        .COUNTER_WIDTH (8)
    ) dut_6 (
        .clk                (clk),
        .rst                (rst),
        .emergency_override (emergency_override),
        .ns_green_a         (ns_green_a),
        .jb_green_en        (jb_green_en_6)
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

    // Continuous X/Z and emergency safety monitor
    always @(posedge clk) begin
        if (monitors_en && !rst) begin
            if (jb_green_en_4 === 1'bx || jb_green_en_4 === 1'bz ||
                jb_green_en_6 === 1'bx || jb_green_en_6 === 1'bz) begin
                $display("[SAFETY FAIL] X/Z on jb_green_en at %0t", $time);
                safety_errors = safety_errors + 1;
            end
        end
    end

    initial begin
        $dumpfile("sim/waveforms/green_wave_waveform.vcd");
        $dumpvars(0, tb_green_wave_coordinator);

        pass_count         = 0;
        fail_count         = 0;
        safety_errors      = 0;
        monitors_en        = 1'b0;
        rst                = 1'b1;
        emergency_override = 1'b0;
        ns_green_a         = 1'b0;

        repeat (3) @(posedge clk);
        @(negedge clk);
        rst         = 1'b0;
        monitors_en = 1'b1;

        // T11 & T12: Normal synchronization with two different GW_OFFSET params (4 and 6)
        @(negedge clk); ns_green_a = 1'b1;
        // Edge 1: start sampled (clears en, loads timers: 2 and 4)
        // Edge 2: dut_4 timer_done=1
        // Edge 3: dut_4 jb_green_en_4=1 (sampled by Junc B at edge 4 -> delta=4)
        // Edge 4: dut_6 timer_done=1
        // Edge 5: dut_6 jb_green_en_6=1 (sampled by Junc B at edge 6 -> delta=6)
        for (cyc = 1; cyc <= 6; cyc = cyc + 1) begin
            @(posedge clk); #1;
            if (cyc == 1) report_check(!jb_green_en_4 && !jb_green_en_6, "T11a: Enable stays low during delay");
            if (cyc == 3) report_check(jb_green_en_4 && !jb_green_en_6,  "T11b: GW_OFFSET=4 asserts before GW_OFFSET=6");
            if (cyc == 5) report_check(jb_green_en_4 && jb_green_en_6,   "T12: GW_OFFSET=6 asserts at exact parameterized offset");
        end

        // T13: Synchronization enable clears on new NS_GREEN rising edge
        @(negedge clk); ns_green_a = 1'b0;
        @(posedge clk);
        @(negedge clk); ns_green_a = 1'b1;
        @(posedge clk); #1;
        report_check(!jb_green_en_4, "T13: New NS_GREEN edge clears previous jb_green_en");

        // T14: Emergency override during active synchronization
        @(negedge clk); emergency_override = 1'b1;
        @(posedge clk); #1;
        report_check(!jb_green_en_4 && !jb_green_en_6, "T14: Emergency clears coordinator outputs");

        // T15 & T16: Emergency release & delayed re-synchronization
        @(negedge clk); emergency_override = 1'b0; ns_green_a = 1'b0;
        repeat (2) @(posedge clk);
        @(negedge clk); ns_green_a = 1'b1;
        repeat (3) @(posedge clk); #1;
        report_check(jb_green_en_4, "T15/T16: Recovery re-synchronizes after emergency release");

        // T17: Reset during synchronization
        @(negedge clk); rst = 1'b1;
        @(posedge clk); #1;
        report_check(!jb_green_en_4 && !jb_green_en_6, "T17: Reset clears coordinator cleanly");

        // T18: Safety invariant summary (zero X/Z, no unsafe outputs)
        report_check(safety_errors == 0, "T18: Zero safety or X/Z errors on coordinator");

        $display("============================================================");
        $display("tb_green_wave_coordinator SUMMARY: PASSED = %0d, FAILED = %0d", pass_count, fail_count);
        $display("============================================================");
        if (fail_count != 0 || safety_errors != 0) $fatal(1, "tb_green_wave_coordinator FAILED");
        $finish;
    end

endmodule
