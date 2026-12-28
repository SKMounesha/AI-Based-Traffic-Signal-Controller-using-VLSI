//==============================================================================
// Module      : green_wave_coordinator
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 3 - System Integration
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Description : Coordinates Junction B's NS Green phase relative to the start
//               of Junction A's NS Green phase using a configurable GW_OFFSET
//               delay. Reuses the verified generic_timer module via named
//               port connections (no duplicate counter logic).
//==============================================================================

module green_wave_coordinator #(
    parameter GW_OFFSET     = 4,
    parameter COUNTER_WIDTH = 8
) (
    input  wire clk,
    input  wire rst,
    input  wire emergency_override,
    input  wire ns_green_a,
    output reg  jb_green_en
);

    // Compensate for 2-cycle registered pipeline (1 cyc jb_green_en reg +
    // 1 cyc Junction B FSM entry) so Junction B enters NS_GREEN at GW_OFFSET.
    localparam [COUNTER_WIDTH-1:0] P_GW_OFFSET =
        (GW_OFFSET > 2) ? (GW_OFFSET - 2) : 0;

    reg  ns_green_a_d;
    wire ns_green_a_rise;
    wire timer_rst;
    wire timer_done;

    assign ns_green_a_rise = ns_green_a & ~ns_green_a_d;
    assign timer_rst       = rst | emergency_override;

    // Reuse verified generic_timer for the green-wave delay offset
    generic_timer #(
        .COUNTER_WIDTH(COUNTER_WIDTH)
    ) u_gw_timer (
        .clk          (clk),
        .rst          (timer_rst),
        .start        (ns_green_a_rise),
        .count_target (P_GW_OFFSET),
        .done         (timer_done)
    );

    always @(posedge clk) begin
        if (rst || emergency_override) begin
            ns_green_a_d <= 1'b0;
            jb_green_en  <= 1'b0;
        end else begin
            ns_green_a_d <= ns_green_a;

            // Start of Junction A NS Green clears previous enable and starts timer
            if (ns_green_a_rise) begin
                jb_green_en <= 1'b0;
            end else if (timer_done) begin
                jb_green_en <= 1'b1;
            end
        end
    end

endmodule
