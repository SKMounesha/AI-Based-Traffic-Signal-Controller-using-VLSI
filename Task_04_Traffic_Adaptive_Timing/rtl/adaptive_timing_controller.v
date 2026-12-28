//==============================================================================
// Module      : adaptive_timing_controller
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 4 - Traffic-Adaptive Timing
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Description : Maps measured traffic density levels (LOW / MEDIUM / HIGH) to
//               bounded green-phase durations for Junction A and Junction B.
//               Strictly enforces [MIN_GREEN_TIME, MAX_GREEN_TIME] limits.
//               Invalid density codes safely fall back to BASE_GREEN_TIME.
//               Updates outputs only when timing_update_enable is asserted.
//==============================================================================

module adaptive_timing_controller #(
    parameter COUNTER_WIDTH   = 8,
    parameter MIN_GREEN_TIME  = 4,
    parameter BASE_GREEN_TIME = 10,
    parameter MAX_GREEN_TIME  = 20,
    parameter LOW_GREEN_TIME  = 6,
    parameter HIGH_GREEN_TIME = 16
) (
    input  wire                     clk,
    input  wire                     rst,
    input  wire [1:0]               density_level_a,
    input  wire [1:0]               density_level_b,
    input  wire                     timing_update_enable,
    output reg  [COUNTER_WIDTH-1:0] adaptive_green_time_a,
    output reg  [COUNTER_WIDTH-1:0] adaptive_green_time_b,
    output reg                      timing_valid
);

    localparam [1:0] LEVEL_LOW    = 2'b00;
    localparam [1:0] LEVEL_MEDIUM = 2'b01;
    localparam [1:0] LEVEL_HIGH   = 2'b10;

    localparam [COUNTER_WIDTH-1:0] P_MIN  = MIN_GREEN_TIME;
    localparam [COUNTER_WIDTH-1:0] P_BASE = BASE_GREEN_TIME;
    localparam [COUNTER_WIDTH-1:0] P_MAX  = MAX_GREEN_TIME;
    localparam [COUNTER_WIDTH-1:0] P_LOW  = LOW_GREEN_TIME;
    localparam [COUNTER_WIDTH-1:0] P_HIGH = HIGH_GREEN_TIME;

    function [COUNTER_WIDTH-1:0] clamp_green;
        input [COUNTER_WIDTH-1:0] raw_time;
        begin
            if (raw_time < P_MIN) begin
                clamp_green = P_MIN;
            end else if (raw_time > P_MAX) begin
                clamp_green = P_MAX;
            end else begin
                clamp_green = raw_time;
            end
        end
    endfunction

    function [COUNTER_WIDTH-1:0] map_density_to_green;
        input [1:0] level;
        begin
            case (level)
                LEVEL_LOW:    map_density_to_green = clamp_green(P_LOW);
                LEVEL_MEDIUM: map_density_to_green = clamp_green(P_BASE);
                LEVEL_HIGH:   map_density_to_green = clamp_green(P_HIGH);
                default:      map_density_to_green = clamp_green(P_BASE); // Safe fallback
            endcase
        end
    endfunction

    always @(posedge clk) begin
        if (rst) begin
            adaptive_green_time_a <= clamp_green(P_BASE);
            adaptive_green_time_b <= clamp_green(P_BASE);
            timing_valid          <= 1'b0;
        end else begin
            timing_valid <= 1'b0;

            if (timing_update_enable) begin
                adaptive_green_time_a <= map_density_to_green(density_level_a);
                adaptive_green_time_b <= map_density_to_green(density_level_b);
                timing_valid          <= 1'b1;
            end
        end
    end

endmodule
