//==============================================================================
// Module      : ped_arbiter
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 3 - System Integration
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Description : Shared 2-way Round-Robin fair pedestrian arbiter.
//               - Interacts ONLY via request, grant, and done signals (never
//                 accesses internal FSM state of either junction controller).
//               - Latches incoming ped_req_a / ped_req_b pulses into 1-bit
//                 pending flags (repeated requests coalesce; no duplicate
//                 servicing).
//               - New requests arriving while that junction's grant is active
//                 are absorbed into the active service (cleared on ped_done).
//               - Guarantees mutual exclusion (at most one grant active).
//               - Resolves simultaneous requests with last_served round-robin
//                 alternation to guarantee zero starvation.
//               - Suspends and clears grants during emergency_override.
//==============================================================================

module ped_arbiter (
    input  wire clk,
    input  wire rst,
    input  wire emergency_override,
    input  wire ped_req_a,
    input  wire ped_req_b,
    input  wire ped_done_a,
    input  wire ped_done_b,
    output reg  ped_grant_a,
    output reg  ped_grant_b
);

    reg req_pending_a;
    reg req_pending_b;
    reg last_served;   // 1'b0 = Junction A served last, 1'b1 = Junction B served last

    always @(posedge clk) begin
        if (rst || emergency_override) begin
            req_pending_a <= 1'b0;
            req_pending_b <= 1'b0;
            ped_grant_a   <= 1'b0;
            ped_grant_b   <= 1'b0;
            last_served   <= 1'b1; // Favor A on first tie after reset
        end else begin
            // Latch incoming requests when not currently being granted/completed.
            // Requests arriving during an active grant are absorbed into that service.
            if (ped_grant_a && ped_done_a) begin
                ped_grant_a   <= 1'b0;
                req_pending_a <= 1'b0;
                last_served   <= 1'b0;
            end else if (ped_req_a && !ped_grant_a) begin
                req_pending_a <= 1'b1;
            end

            if (ped_grant_b && ped_done_b) begin
                ped_grant_b   <= 1'b0;
                req_pending_b <= 1'b0;
                last_served   <= 1'b1;
            end else if (ped_req_b && !ped_grant_b) begin
                req_pending_b <= 1'b1;
            end

            // Issue a new grant only when idle (neither grant currently active)
            if (!ped_grant_a && !ped_grant_b) begin
                if (req_pending_a && req_pending_b) begin
                    // Round-robin tie-breaker: serve the junction NOT served last
                    if (last_served == 1'b0) begin
                        ped_grant_b <= 1'b1;
                    end else begin
                        ped_grant_a <= 1'b1;
                    end
                end else if (req_pending_a) begin
                    ped_grant_a <= 1'b1;
                end else if (req_pending_b) begin
                    ped_grant_b <= 1'b1;
                end
            end
        end
    end

endmodule
