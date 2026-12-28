//==============================================================================
// Module      : junction_controller
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 2 - Parameterized RTL Module Design
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Description : Parameterized Moore FSM for a 4-way traffic junction.
//               - States: ST_NS_GREEN, ST_NS_YELLOW, ST_ALL_RED,
//                         ST_EW_GREEN, ST_EW_YELLOW, ST_PED_PHASE.
//               - Instantiates generic_timer (no duplicate timer inside FSM).
//               - Supports emergency_override (highest priority, All-Red on
//                 next rising edge, clean restart on release).
//               - Supports ped_grant / ped_done without re-servicing a held
//                 grant.
//               - Supports ns_green_enable gating for Junction B green-wave
//                 integration while preserving mandatory All-Red clearance.
//==============================================================================

module junction_controller #(
    parameter GREEN_TIME    = 10,
    parameter YELLOW_TIME   = 3,
    parameter RED_TIME      = 2,
    parameter PED_TIME      = 5,
    parameter COUNTER_WIDTH = 8
) (
    input  wire       clk,
    input  wire       rst,
    input  wire       emergency_override,
    input  wire       ped_grant,
    input  wire       ns_green_enable,
    output reg  [2:0] lights_ns,
    output reg  [2:0] lights_ew,
    output reg        ped_light,
    output reg        ped_done,
    output reg        ns_green
);

    // One-hot traffic light encoding: [2]=RED, [1]=YELLOW, [0]=GREEN
    localparam [2:0] LIGHT_RED    = 3'b100;
    localparam [2:0] LIGHT_YELLOW = 3'b010;
    localparam [2:0] LIGHT_GREEN  = 3'b001;

    // Explicit Moore FSM states
    localparam [2:0] ST_ALL_RED   = 3'd0;
    localparam [2:0] ST_NS_GREEN  = 3'd1;
    localparam [2:0] ST_NS_YELLOW = 3'd2;
    localparam [2:0] ST_EW_GREEN  = 3'd3;
    localparam [2:0] ST_EW_YELLOW = 3'd4;
    localparam [2:0] ST_PED_PHASE = 3'd5;

    // Parameterized phase durations sized to COUNTER_WIDTH
    localparam [COUNTER_WIDTH-1:0] P_GREEN_TIME  = GREEN_TIME;
    localparam [COUNTER_WIDTH-1:0] P_YELLOW_TIME = YELLOW_TIME;
    localparam [COUNTER_WIDTH-1:0] P_RED_TIME    = (RED_TIME > 0) ? RED_TIME : 1;
    localparam [COUNTER_WIDTH-1:0] P_PED_TIME    = PED_TIME;

    // Internal registers
    reg [2:0] state;
    reg [2:0] next_state;
    reg       next_is_ew;         // 0: next green is NS_GREEN, 1: next green is EW_GREEN
    reg       started;            // Kicks off initial ALL_RED timer after reset/emergency
    reg       ped_serviced;       // Prevents re-servicing a held ped_grant
    reg       all_red_done_held;  // Holds timer_done if waiting for ns_green_enable

    // Timer interface signals
    reg                      timer_start;
    reg  [COUNTER_WIDTH-1:0] count_target;
    wire                     timer_done;
    wire                     timer_rst;

    assign timer_rst = rst | emergency_override;

    // Standalone reusable timer instance (named port connections)
    generic_timer #(
        .COUNTER_WIDTH(COUNTER_WIDTH)
    ) u_timer (
        .clk          (clk),
        .rst          (timer_rst),
        .start        (timer_start),
        .count_target (count_target),
        .done         (timer_done)
    );

    // Combinational next-state and timer control logic
    always @(*) begin
        next_state   = state;
        timer_start  = 1'b0;
        count_target = P_RED_TIME;

        if (!started) begin
            // Initialize timer for initial ST_ALL_RED phase after reset or emergency
            timer_start  = 1'b1;
            count_target = P_RED_TIME;
        end else begin
            case (state)
                ST_ALL_RED: begin
                    if (timer_done || all_red_done_held) begin
                        if (ped_grant && !ped_serviced) begin
                            next_state   = ST_PED_PHASE;
                            timer_start  = 1'b1;
                            count_target = P_PED_TIME;
                        end else if (next_is_ew) begin
                            next_state   = ST_EW_GREEN;
                            timer_start  = 1'b1;
                            count_target = P_GREEN_TIME;
                        end else if (ns_green_enable) begin
                            next_state   = ST_NS_GREEN;
                            timer_start  = 1'b1;
                            count_target = P_GREEN_TIME;
                        end
                    end
                end

                ST_NS_GREEN: begin
                    if (timer_done) begin
                        next_state   = ST_NS_YELLOW;
                        timer_start  = 1'b1;
                        count_target = P_YELLOW_TIME;
                    end
                end

                ST_NS_YELLOW: begin
                    if (timer_done) begin
                        next_state   = ST_ALL_RED;
                        timer_start  = 1'b1;
                        count_target = P_RED_TIME;
                    end
                end

                ST_EW_GREEN: begin
                    if (timer_done) begin
                        next_state   = ST_EW_YELLOW;
                        timer_start  = 1'b1;
                        count_target = P_YELLOW_TIME;
                    end
                end

                ST_EW_YELLOW: begin
                    if (timer_done) begin
                        next_state   = ST_ALL_RED;
                        timer_start  = 1'b1;
                        count_target = P_RED_TIME;
                    end
                end

                ST_PED_PHASE: begin
                    if (timer_done) begin
                        if (next_is_ew) begin
                            next_state   = ST_EW_GREEN;
                            timer_start  = 1'b1;
                            count_target = P_GREEN_TIME;
                        end else if (ns_green_enable) begin
                            next_state   = ST_NS_GREEN;
                            timer_start  = 1'b1;
                            count_target = P_GREEN_TIME;
                        end else begin
                            // Preserve All-Red while waiting for ns_green_enable
                            next_state   = ST_ALL_RED;
                            timer_start  = 1'b0;
                            count_target = P_RED_TIME;
                        end
                    end
                end

                default: begin
                    next_state   = ST_ALL_RED;
                    timer_start  = 1'b1;
                    count_target = P_RED_TIME;
                end
            endcase
        end
    end

    // Sequential state, direction tracking, pedestrian handshake, and reset/emergency
    always @(posedge clk) begin
        if (rst || emergency_override) begin
            state             <= ST_ALL_RED;
            next_is_ew        <= 1'b0;
            started           <= 1'b0;
            ped_serviced      <= 1'b0;
            all_red_done_held <= 1'b0;
            ped_done          <= 1'b0;
        end else begin
            started  <= 1'b1;
            state    <= next_state;
            ped_done <= 1'b0;

            // Track alternating NS <-> EW direction across ALL_RED
            if (state == ST_NS_YELLOW && timer_done) begin
                next_is_ew <= 1'b1;
            end else if (state == ST_EW_YELLOW && timer_done) begin
                next_is_ew <= 1'b0;
            end

            // Prevent re-servicing a held ped_grant.
            // Policy: ped_grant asserted during Green or Yellow is deferred
            // until ST_ALL_RED completes, ensuring full vehicular clearance.
            if (!ped_grant) begin
                ped_serviced <= 1'b0;
            end else if (next_state == ST_PED_PHASE && state != ST_PED_PHASE) begin
                ped_serviced <= 1'b1;
            end

            // Hold ALL_RED completion if waiting for ns_green_enable
            if (next_state != ST_ALL_RED) begin
                all_red_done_held <= 1'b0;
            end else if (state == ST_ALL_RED && timer_done) begin
                all_red_done_held <= 1'b1;
            end else if (state == ST_PED_PHASE && timer_done && !next_is_ew && !ns_green_enable) begin
                all_red_done_held <= 1'b1;
            end

            // One-cycle pedestrian completion pulse
            if (state == ST_PED_PHASE && timer_done) begin
                ped_done <= 1'b1;
            end
        end
    end

    // Moore output logic (purely dependent on current state)
    always @(*) begin
        lights_ns = LIGHT_RED;
        lights_ew = LIGHT_RED;
        ped_light = 1'b0;
        ns_green  = 1'b0;

        case (state)
            ST_ALL_RED: begin
                lights_ns = LIGHT_RED;
                lights_ew = LIGHT_RED;
                ped_light = 1'b0;
                ns_green  = 1'b0;
            end

            ST_NS_GREEN: begin
                lights_ns = LIGHT_GREEN;
                lights_ew = LIGHT_RED;
                ped_light = 1'b0;
                ns_green  = 1'b1;
            end

            ST_NS_YELLOW: begin
                lights_ns = LIGHT_YELLOW;
                lights_ew = LIGHT_RED;
                ped_light = 1'b0;
                ns_green  = 1'b0;
            end

            ST_EW_GREEN: begin
                lights_ns = LIGHT_RED;
                lights_ew = LIGHT_GREEN;
                ped_light = 1'b0;
                ns_green  = 1'b0;
            end

            ST_EW_YELLOW: begin
                lights_ns = LIGHT_RED;
                lights_ew = LIGHT_YELLOW;
                ped_light = 1'b0;
                ns_green  = 1'b0;
            end

            ST_PED_PHASE: begin
                lights_ns = LIGHT_RED;
                lights_ew = LIGHT_RED;
                ped_light = 1'b1;
                ns_green  = 1'b0;
            end

            default: begin
                lights_ns = LIGHT_RED;
                lights_ew = LIGHT_RED;
                ped_light = 1'b0;
                ns_green  = 1'b0;
            end
        endcase
    end

endmodule
