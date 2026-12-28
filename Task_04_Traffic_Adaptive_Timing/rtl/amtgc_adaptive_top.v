//==============================================================================
// Module      : amtgc_adaptive_top
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 4 - Traffic-Adaptive Timing Top-Level Integration
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Description : Extends Task 3 integration with traffic_density and
//               adaptive_timing_controller while preserving Task 2/3 files
//               untouched for full backward compatibility.
//               All module instantiations use named port connections only.
//==============================================================================

module amtgc_adaptive_top #(
    parameter COUNTER_WIDTH   = 8,
    parameter COUNT_WIDTH     = 4,
    parameter WINDOW_CYCLES   = 16,
    parameter LOW_THRESHOLD   = 4,
    parameter HIGH_THRESHOLD  = 10,
    parameter MIN_GREEN_TIME  = 4,
    parameter BASE_GREEN_TIME = 10,
    parameter MAX_GREEN_TIME  = 20,
    parameter LOW_GREEN_TIME  = 6,
    parameter HIGH_GREEN_TIME = 16,
    parameter GW_OFFSET       = 4,
    parameter GREEN_TIME_A    = 10,
    parameter YELLOW_TIME_A   = 3,
    parameter RED_TIME_A      = 2,
    parameter PED_TIME_A      = 5,
    parameter GREEN_TIME_B    = 12,
    parameter YELLOW_TIME_B   = 3,
    parameter RED_TIME_B      = 2,
    parameter PED_TIME_B      = 5
) (
    input  wire                     clk,
    input  wire                     rst,
    input  wire                     emergency_override,
    input  wire                     ped_req_a,
    input  wire                     ped_req_b,
    input  wire                     vehicle_pulse_a,
    input  wire                     vehicle_pulse_b,
    input  wire                     measurement_enable,
    input  wire                     adaptive_en,
    output wire [2:0]               lights_ns_a,
    output wire [2:0]               lights_ew_a,
    output wire                     ped_light_a,
    output wire [2:0]               lights_ns_b,
    output wire [2:0]               lights_ew_b,
    output wire                     ped_light_b,
    output wire [COUNT_WIDTH-1:0]   density_count_a,
    output wire [COUNT_WIDTH-1:0]   density_count_b,
    output wire [1:0]               density_level_a,
    output wire [1:0]               density_level_b,
    output wire [COUNTER_WIDTH-1:0] adaptive_green_time_a,
    output wire [COUNTER_WIDTH-1:0] adaptive_green_time_b
);

    wire ped_grant_a;
    wire ped_grant_b;
    wire ped_done_a;
    wire ped_done_b;
    wire ns_green_a;
    wire ns_green_b;
    wire jb_green_en;
    wire density_valid;
    wire timing_valid;

    // 1. Traffic Density Measurement
    traffic_density #(
        .COUNT_WIDTH    (COUNT_WIDTH),
        .WINDOW_CYCLES  (WINDOW_CYCLES),
        .LOW_THRESHOLD  (LOW_THRESHOLD),
        .HIGH_THRESHOLD (HIGH_THRESHOLD)
    ) u_traffic_density (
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

    // 2. Adaptive Timing Controller
    adaptive_timing_controller #(
        .COUNTER_WIDTH   (COUNTER_WIDTH),
        .MIN_GREEN_TIME  (MIN_GREEN_TIME),
        .BASE_GREEN_TIME (BASE_GREEN_TIME),
        .MAX_GREEN_TIME  (MAX_GREEN_TIME),
        .LOW_GREEN_TIME  (LOW_GREEN_TIME),
        .HIGH_GREEN_TIME (HIGH_GREEN_TIME)
    ) u_adaptive_ctrl (
        .clk                   (clk),
        .rst                   (rst),
        .density_level_a       (density_level_a),
        .density_level_b       (density_level_b),
        .timing_update_enable  (density_valid & adaptive_en),
        .adaptive_green_time_a (adaptive_green_time_a),
        .adaptive_green_time_b (adaptive_green_time_b),
        .timing_valid          (timing_valid)
    );

    // 3. Shared Fair Pedestrian Arbiter (Task 3, unmodified)
    ped_arbiter u_ped_arbiter (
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

    // 4. Green-Wave Coordinator (Task 3, unmodified)
    green_wave_coordinator #(
        .GW_OFFSET     (GW_OFFSET),
        .COUNTER_WIDTH (COUNTER_WIDTH)
    ) u_gw_coord (
        .clk                (clk),
        .rst                (rst),
        .emergency_override (emergency_override),
        .ns_green_a         (ns_green_a),
        .jb_green_en        (jb_green_en)
    );

    // 5. Junction A (Master, adaptive-capable)
    junction_controller_adaptive #(
        .GREEN_TIME     (GREEN_TIME_A),
        .MIN_GREEN_TIME (MIN_GREEN_TIME),
        .MAX_GREEN_TIME (MAX_GREEN_TIME),
        .YELLOW_TIME    (YELLOW_TIME_A),
        .RED_TIME       (RED_TIME_A),
        .PED_TIME       (PED_TIME_A),
        .COUNTER_WIDTH  (COUNTER_WIDTH)
    ) u_junction_a (
        .clk                 (clk),
        .rst                 (rst),
        .emergency_override  (emergency_override),
        .ped_grant           (ped_grant_a),
        .ns_green_enable     (1'b1),
        .adaptive_en         (adaptive_en),
        .adaptive_green_time (adaptive_green_time_a),
        .lights_ns           (lights_ns_a),
        .lights_ew           (lights_ew_a),
        .ped_light           (ped_light_a),
        .ped_done            (ped_done_a),
        .ns_green            (ns_green_a)
    );

    // 6. Junction B (Slave, adaptive-capable)
    junction_controller_adaptive #(
        .GREEN_TIME     (GREEN_TIME_B),
        .MIN_GREEN_TIME (MIN_GREEN_TIME),
        .MAX_GREEN_TIME (MAX_GREEN_TIME),
        .YELLOW_TIME    (YELLOW_TIME_B),
        .RED_TIME       (RED_TIME_B),
        .PED_TIME       (PED_TIME_B),
        .COUNTER_WIDTH  (COUNTER_WIDTH)
    ) u_junction_b (
        .clk                 (clk),
        .rst                 (rst),
        .emergency_override  (emergency_override),
        .ped_grant           (ped_grant_b),
        .ns_green_enable     (jb_green_en),
        .adaptive_en         (adaptive_en),
        .adaptive_green_time (adaptive_green_time_b),
        .lights_ns           (lights_ns_b),
        .lights_ew           (lights_ew_b),
        .ped_light           (ped_light_b),
        .ped_done            (ped_done_b),
        .ns_green            (ns_green_b)
    );

endmodule
