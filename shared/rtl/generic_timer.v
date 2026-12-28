//==============================================================================
// Module      : generic_timer
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 2 - Parameterized RTL Module Design
// Standard    : IEEE 1364-2001 (Verilog-2001)
// Description : Standalone, synthesizable, parameterized timer module.
//               - Counts clock cycles from start until count_target is reached,
//                 then asserts done for exactly one clock cycle.
//               - If count_target == 0 when start is asserted, done is asserted
//                 on the next rising clock edge without counter underflow.
//               - If start is asserted while the timer is already counting, the
//                 timer immediately re-initializes (restarts) with the new
//                 count_target and clears any previous count progress.
//               - Synchronous active-high reset clears counter and done.
//==============================================================================

module generic_timer #(
    parameter COUNTER_WIDTH = 8
) (
    input  wire                     clk,
    input  wire                     rst,
    input  wire                     start,
    input  wire [COUNTER_WIDTH-1:0] count_target,
    output reg                      done
);

    localparam [COUNTER_WIDTH-1:0] ZERO_VAL = {COUNTER_WIDTH{1'b0}};
    localparam [COUNTER_WIDTH-1:0] ONE_VAL  = {{(COUNTER_WIDTH-1){1'b0}}, 1'b1};

    reg [COUNTER_WIDTH-1:0] counter;
    reg [COUNTER_WIDTH-1:0] target_reg;
    reg                     active;

    always @(posedge clk) begin
        if (rst) begin
            counter    <= ZERO_VAL;
            target_reg <= ZERO_VAL;
            active     <= 1'b0;
            done       <= 1'b0;
        end else begin
            // Default: done is a single-cycle pulse
            done <= 1'b0;

            if (start) begin
                // Re-initialize immediately on start (even if already active)
                if (count_target == ZERO_VAL || count_target == ONE_VAL) begin
                    // Zero-wait or 1-cycle target: complete on next rising edge
                    counter    <= ZERO_VAL;
                    target_reg <= count_target;
                    active     <= 1'b0;
                    done       <= 1'b1;
                end else begin
                    counter    <= ONE_VAL;
                    target_reg <= count_target;
                    active     <= 1'b1;
                end
            end else if (active) begin
                if (counter >= (target_reg - ONE_VAL)) begin
                    counter <= ZERO_VAL;
                    active  <= 1'b0;
                    done    <= 1'b1;
                end else begin
                    counter <= counter + ONE_VAL;
                end
            end
        end
    end

endmodule
