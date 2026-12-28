//==============================================================================
// Testbench   : tb_ped_arbiter
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 3 - Standalone Shared Pedestrian Arbiter Verification
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Coverage    : T01 through T10
//==============================================================================

`timescale 1ns/1ps

module tb_ped_arbiter;

    reg  clk;
    reg  rst;
    reg  emergency_override;
    reg  ped_req_a;
    reg  ped_req_b;
    reg  ped_done_a;
    reg  ped_done_b;
    wire ped_grant_a;
    wire ped_grant_b;

    integer pass_count;
    integer fail_count;
    integer safety_errors;
    integer grants_a;
    integer grants_b;
    integer i;
    reg     monitors_en;
    reg     prev_ga;
    reg     prev_gb;
    integer last_g; // 0=none, 1=A, 2=B
    integer alt_err;

    ped_arbiter dut (
        .clk                (clk),
        .rst                (rst),
        .emergency_override (emergency_override),
        .ped_req_a          (ped_req_a),
        .ped_req_b          (ped_req_b),
        .ped_done_a         (ped_done_a),
        .ped_done_b         (ped_done_b),
        .ped_grant_a        (ped_grant_a),
        .ped_grant_b        (ped_grant_b)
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

    // Continuous mutual-exclusion & X/Z safety monitor
    always @(posedge clk) begin
        if (monitors_en && !rst) begin
            if (ped_grant_a && ped_grant_b) begin
                $display("[SAFETY FAIL] Simultaneous ped_grant_a & ped_grant_b at %0t", $time);
                safety_errors = safety_errors + 1;
            end
            if ((ped_grant_a === 1'bx || ped_grant_a === 1'bz) ||
                (ped_grant_b === 1'bx || ped_grant_b === 1'bz)) begin
                $display("[SAFETY FAIL] X/Z on ped_grant outputs at %0t", $time);
                safety_errors = safety_errors + 1;
            end
            if (ped_grant_a && !prev_ga) begin
                grants_a = grants_a + 1;
                if (last_g == 1) alt_err = alt_err + 1;
                last_g = 1;
            end
            if (ped_grant_b && !prev_gb) begin
                grants_b = grants_b + 1;
                if (last_g == 2) alt_err = alt_err + 1;
                last_g = 2;
            end
        end
        prev_ga <= ped_grant_a;
        prev_gb <= ped_grant_b;
    end

    initial begin
        $dumpfile("sim/waveforms/ped_arbiter_waveform.vcd");
        $dumpvars(0, tb_ped_arbiter);

        pass_count         = 0;
        fail_count         = 0;
        safety_errors      = 0;
        grants_a           = 0;
        grants_b           = 0;
        last_g             = 0;
        alt_err            = 0;
        prev_ga            = 1'b0;
        prev_gb            = 1'b0;
        monitors_en        = 1'b0;

        rst                = 1'b1;
        emergency_override = 1'b0;
        ped_req_a          = 1'b0;
        ped_req_b          = 1'b0;
        ped_done_a         = 1'b0;
        ped_done_b         = 1'b0;

        repeat (3) @(posedge clk);
        @(negedge clk);
        rst         = 1'b0;
        monitors_en = 1'b1;

        // T01: No pedestrian requests
        repeat (3) @(posedge clk);
        #1;
        report_check(!ped_grant_a && !ped_grant_b, "T01: No requests -> no grants issued");

        // T02 & T05: Junction A request alone + completion
        @(negedge clk); ped_req_a = 1'b1;
        @(posedge clk); // latch pending_a
        @(negedge clk); ped_req_a = 1'b0;
        @(posedge clk); #1;
        report_check(ped_grant_a && !ped_grant_b, "T02: Junction A request alone grants A");
        @(negedge clk); ped_done_a = 1'b1;
        @(posedge clk); #1;
        report_check(!ped_grant_a && !ped_grant_b, "T05: Junction A completes and clears grant");
        @(negedge clk); ped_done_a = 1'b0;

        // T03 & T06: Junction B request alone + completion
        @(negedge clk); ped_req_b = 1'b1;
        @(posedge clk);
        @(negedge clk); ped_req_b = 1'b0;
        @(posedge clk); #1;
        report_check(!ped_grant_a && ped_grant_b, "T03: Junction B request alone grants B");
        @(negedge clk); ped_done_b = 1'b1;
        @(posedge clk); #1;
        report_check(!ped_grant_a && !ped_grant_b, "T06: Junction B completes and clears grant");
        @(negedge clk); ped_done_b = 1'b0;

        // T04: Both requests arrive simultaneously (last_served=B -> grants A first)
        @(negedge clk); ped_req_a = 1'b1; ped_req_b = 1'b1;
        @(posedge clk);
        @(negedge clk); ped_req_a = 1'b0; ped_req_b = 1'b0;
        @(posedge clk); #1;
        report_check(ped_grant_a && !ped_grant_b, "T04: Simultaneous arrival grants A (round-robin)");

        // T07: New request arrives while A is being serviced (B already pending, keep req_b pulsed)
        @(negedge clk); ped_req_b = 1'b1;
        @(posedge clk);
        @(negedge clk); ped_req_b = 1'b0; ped_done_a = 1'b1;
        @(posedge clk);
        @(negedge clk); ped_done_a = 1'b0;
        @(posedge clk); #1;
        report_check(!ped_grant_a && ped_grant_b, "T07: Pending B served right after A completes");
        @(negedge clk); ped_done_b = 1'b1;
        @(posedge clk);
        @(negedge clk); ped_done_b = 1'b0;

        // T08: Both junctions continuously request service (fairness alternation)
        @(posedge clk);
        grants_a = 0; grants_b = 0; last_g = 0; alt_err = 0;
        @(negedge clk); ped_req_a = 1'b1; ped_req_b = 1'b1;
        for (i = 0; i < 12; i = i + 1) begin
            @(posedge clk); #1;
            if (ped_grant_a) begin
                @(negedge clk); ped_done_a = 1'b1;
                @(posedge clk);
                @(negedge clk); ped_done_a = 1'b0;
            end else if (ped_grant_b) begin
                @(negedge clk); ped_done_b = 1'b1;
                @(posedge clk);
                @(negedge clk); ped_done_b = 1'b0;
            end
        end
        @(negedge clk); ped_req_a = 1'b0; ped_req_b = 1'b0;
        @(posedge clk);
        $display("[INFO] Continuous arbitration: A=%0d, B=%0d, alt_err=%0d", grants_a, grants_b, alt_err);
        report_check(grants_a >= 2 && grants_b >= 2 && alt_err == 0,
                     "T08: Continuous requests alternate fairly (zero starvation)");

        // Clear any leftover pending grant cleanly
        for (i = 0; i < 4; i = i + 1) begin
            @(negedge clk);
            ped_done_a = ped_grant_a;
            ped_done_b = ped_grant_b;
            @(posedge clk);
        end
        @(negedge clk); ped_done_a = 1'b0; ped_done_b = 1'b0;

        // T09: Held request during active grant must not cause repeated service
        @(negedge clk); ped_req_a = 1'b1;
        repeat (2) @(posedge clk); #1;
        @(negedge clk); ped_done_a = 1'b1;
        @(posedge clk);
        @(negedge clk); ped_done_a = 1'b0; ped_req_a = 1'b0;
        @(posedge clk); #1;
        report_check(!ped_grant_a, "T09: Held request during active grant is not re-serviced");

        // T10: Reset while arbitration is active
        @(negedge clk); ped_req_b = 1'b1;
        repeat (2) @(posedge clk);
        @(negedge clk); rst = 1'b1; ped_req_b = 1'b0;
        @(posedge clk); #1;
        report_check(!ped_grant_a && !ped_grant_b && safety_errors == 0,
                     "T10: Reset clears active arbitration with 0 safety errors");

        $display("============================================================");
        $display("tb_ped_arbiter SUMMARY: PASSED = %0d, FAILED = %0d", pass_count, fail_count);
        $display("============================================================");
        if (fail_count != 0 || safety_errors != 0) $fatal(1, "tb_ped_arbiter FAILED");
        $finish;
    end

endmodule
