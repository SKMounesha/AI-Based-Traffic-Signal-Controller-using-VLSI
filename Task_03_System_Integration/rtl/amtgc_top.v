//==============================================================================
// Module      : amtgc_top
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 3 - System Integration
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Description : Top-level structural integration module connecting:
//                 - u_junction_a (junction_controller, Master)
//                 - u_junction_b (junction_controller, Slave)
//                 - u_ped_arbiter (shared fair 2-way round-robin arbiter)
//                 - u_gw_coord   (green-wave offset coordinator)
//               All instantiations use named port connections only.
//==============================================================================

module amtgc_top #(
    parameter COUNTER_WIDTH = 8,
    parameter GW_OFFSET     = 4,
    parameter GREEN_TIME_A  = 10,
    parameter YELLOW_TIME_A = 3,
    parameter RED_TIME_A    = 2,
    parameter PED_TIME_A    = 5,
    parameter GREEN_TIME_B  = 12,
    parameter YELLOW_TIME_B = 3,
    parameter RED_TIME_B    = 2,
    parameter PED_TIME_B    = 5
) (
    input  wire       clk,
    input  wire       rst,
    input  wire       emergency_override,
    input  wire       ped_req_a,
    input  wire       ped_req_b,
    output wire [2:0] lights_ns_a,
    output wire [2:0] lights_ew_a,
    output wire       ped_light_a,
    output wire [2:0] lights_ns_b,
    output wire [2:0] lights_ew_b,
    output wire       ped_light_b
);

    // Internal coordination and handshake signals
    wire ped_grant_a;
    wire ped_grant_b;
    wire ped_done_a;
    wire ped_done_b;
    wire ns_green_a;
    wire ns_green_b;
    wire jb_green_en;

    // Shared Fair Pedestrian Arbiter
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

    // Green-Wave Coordinator (Junction A NS Green -> delayed enable for Junction B)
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

    // Junction A Controller (Green-Wave Master: ns_green_enable tied high)
    junction_controller #(
        .GREEN_TIME    (GREEN_TIME_A),
        .YELLOW_TIME   (YELLOW_TIME_A),
        .RED_TIME      (RED_TIME_A),
        .PED_TIME      (PED_TIME_A),
        .COUNTER_WIDTH (COUNTER_WIDTH)
    ) u_junction_a (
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

    // Junction B Controller (Green-Wave Slave: gated by jb_green_en)
    junction_controller #(
        .GREEN_TIME    (GREEN_TIME_B),
        .YELLOW_TIME   (YELLOW_TIME_B),
        .RED_TIME      (RED_TIME_B),
        .PED_TIME      (PED_TIME_B),
        .COUNTER_WIDTH (COUNTER_WIDTH)
    ) u_junction_b (
        .clk                (clk),
        .rst                (rst),
        .emergency_override (emergency_override),
        .ped_grant          (ped_grant_b),
        .ns_green_enable    (jb_green_en),
        .lights_ns          (lights_ns_b),
        .lights_ew          (lights_ew_b),
        .ped_light          (ped_light_b),
        .ped_done           (ped_done_b),
        .ns_green           (ns_green_b)
    );

endmodule
