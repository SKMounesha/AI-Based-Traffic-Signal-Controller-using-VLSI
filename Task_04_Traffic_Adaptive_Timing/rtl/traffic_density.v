//==============================================================================
// Module      : traffic_density
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 4 - Traffic-Adaptive Timing
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Description : Measures vehicle arrival pulses independently for Junction A
//               and Junction B over a configurable measurement window.
//               Saturates counters instead of overflowing, classifies density
//               into LOW (2'b00), MEDIUM (2'b01), or HIGH (2'b10), and holds
//               stable outputs between window updates.
//==============================================================================

module traffic_density #(
    parameter COUNT_WIDTH    = 4,
    parameter WINDOW_CYCLES  = 16,
    parameter LOW_THRESHOLD  = 4,
    parameter HIGH_THRESHOLD = 10
) (
    input  wire                   clk,
    input  wire                   rst,
    input  wire                   vehicle_pulse_a,
    input  wire                   vehicle_pulse_b,
    input  wire                   measurement_enable,
    output reg  [COUNT_WIDTH-1:0] density_count_a,
    output reg  [COUNT_WIDTH-1:0] density_count_b,
    output reg  [1:0]             density_level_a,
    output reg  [1:0]             density_level_b,
    output reg                    density_valid
);

    // Density level encoding
    localparam [1:0] LEVEL_LOW    = 2'b00;
    localparam [1:0] LEVEL_MEDIUM = 2'b01;
    localparam [1:0] LEVEL_HIGH   = 2'b10;

    localparam [COUNT_WIDTH-1:0] MAX_COUNT = {COUNT_WIDTH{1'b1}};
    localparam [COUNT_WIDTH-1:0] ONE_COUNT = {{(COUNT_WIDTH-1){1'b0}}, 1'b1};
    localparam [COUNT_WIDTH-1:0] ZERO_COUNT = {COUNT_WIDTH{1'b0}};

    // Window counter sized generously for configurable WINDOW_CYCLES
    localparam WIN_WIDTH = 16;
    localparam [WIN_WIDTH-1:0] P_WIN_LAST = (WINDOW_CYCLES > 0) ? (WINDOW_CYCLES - 1) : 0;

    reg [COUNT_WIDTH-1:0] acc_a;
    reg [COUNT_WIDTH-1:0] acc_b;
    reg [WIN_WIDTH-1:0]   win_cnt;

    // Next-count helper with saturation (includes pulses on window boundary)
    wire [COUNT_WIDTH-1:0] next_acc_a =
        vehicle_pulse_a ? ((acc_a == MAX_COUNT) ? MAX_COUNT : (acc_a + ONE_COUNT)) : acc_a;
    wire [COUNT_WIDTH-1:0] next_acc_b =
        vehicle_pulse_b ? ((acc_b == MAX_COUNT) ? MAX_COUNT : (acc_b + ONE_COUNT)) : acc_b;

    function [1:0] classify_density;
        input [COUNT_WIDTH-1:0] cnt;
        begin
            if (cnt <= LOW_THRESHOLD[COUNT_WIDTH-1:0]) begin
                classify_density = LEVEL_LOW;
            end else if (cnt <= HIGH_THRESHOLD[COUNT_WIDTH-1:0]) begin
                classify_density = LEVEL_MEDIUM;
            end else begin
                classify_density = LEVEL_HIGH;
            end
        end
    endfunction

    always @(posedge clk) begin
        if (rst) begin
            acc_a           <= ZERO_COUNT;
            acc_b           <= ZERO_COUNT;
            win_cnt         <= {WIN_WIDTH{1'b0}};
            density_count_a <= ZERO_COUNT;
            density_count_b <= ZERO_COUNT;
            density_level_a <= LEVEL_LOW;
            density_level_b <= LEVEL_LOW;
            density_valid   <= 1'b0;
        end else begin
            // density_valid is a 1-cycle pulse on window rollover
            density_valid <= 1'b0;

            if (measurement_enable) begin
                if (win_cnt >= P_WIN_LAST) begin
                    // Transfer boundary-inclusive counts & classify
                    density_count_a <= next_acc_a;
                    density_count_b <= next_acc_b;
                    density_level_a <= classify_density(next_acc_a);
                    density_level_b <= classify_density(next_acc_b);
                    density_valid   <= 1'b1;

                    // Start fresh next window
                    acc_a           <= ZERO_COUNT;
                    acc_b           <= ZERO_COUNT;
                    win_cnt         <= {WIN_WIDTH{1'b0}};
                end else begin
                    acc_a   <= next_acc_a;
                    acc_b   <= next_acc_b;
                    win_cnt <= win_cnt + {{(WIN_WIDTH-1){1'b0}}, 1'b1};
                end
            end
        end
    end

endmodule
