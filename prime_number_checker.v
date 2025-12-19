// prime_checker.v
// Module to check if a given N_BITS integer is a prime number.

module prime_number_checker #(
    parameter N_BITS = 8 // Width of the input number (e.g., 8 for 0-255)
) (
    input clk,               // Clock signal
    input rst_n,             // Asynchronous reset (active low)
    input start,             // Signal to start checking the num_in
    input [N_BITS-1:0] num_in, // The integer to check

    output reg is_prime,       // Output: 1 if num_in is prime, 0 otherwise
    output reg done            // Output: 1 when checking is complete for one num_in
);

    // Internal registers to store the number being checked and current divisor
    reg [N_BITS-1:0] s_num;      // Stored number to check
    reg [N_BITS-1:0] s_divisor;  // Current divisor being tested
    reg s_is_prime_temp;         // Temporary prime status during calculation

    // States for the Finite State Machine (FSM)
    localparam S_IDLE   = 3'b000; // Waiting for start signal
    localparam S_INIT   = 3'b001; // Initialize checks (handle 0, 1, 2, 3, evens)
    localparam S_CHECK  = 3'b010; // Actively checking for divisors
    localparam S_FINISH = 3'b011; // Calculation finished, output ready

    reg [2:0] current_state, next_state; // State registers

    // FSM State Register: Transitions on clock edge or reset
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            current_state <= S_IDLE; // Reset to IDLE state
        end else begin
            current_state <= next_state; // Transition to the calculated next state
        end
    end

    // Data Path Logic: Registers update based on current state and inputs
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // Reset all internal registers and outputs
            s_num <= 0;
            s_divisor <= 0;
            is_prime <= 0;
            s_is_prime_temp <= 0;
            done <= 0;
        end else begin
            done <= 0; // 'done' is typically asserted for one cycle in S_FINISH

            case (current_state)
                S_IDLE: begin
                    if (next_state == S_INIT) begin // Triggered by 'start' signal
                        s_num <= num_in;          // Latch the input number
                        s_is_prime_temp <= 0;     // Initialize temporary prime flag
                        is_prime <= 0;            // Ensure output is low until result is known
                    end
                end

                S_INIT: begin
                    // Handle trivial cases for primality
                    if (s_num < 2) begin
                        s_is_prime_temp <= 0; // Numbers less than 2 are not prime
                    end else if (s_num == 2 || s_num == 3) begin
                        s_is_prime_temp <= 1; // 2 and 3 are prime
                    end else if (s_num % 2 == 0) begin
                        s_is_prime_temp <= 0; // Even numbers (other than 2) are not prime
                    end else begin
                        // For odd numbers >= 5, assume prime initially and start checking
                        s_is_prime_temp <= 1;
                        s_divisor <= 3;       // Start checking with the first odd divisor (3)
                    end
                end

                S_CHECK: begin
                    // This state is reached for odd s_num >= 5
                    // s_is_prime_temp is 1 at the beginning of this state's processing
                    if (s_is_prime_temp) begin // Only proceed if still considered prime
                        if (s_num % s_divisor == 0) begin
                            s_is_prime_temp <= 0; // Found a divisor, so it's not prime
                        // No change to s_divisor, will go to S_FINISH via next_state logic
                        end else if ((s_divisor * s_divisor) > s_num) begin
                            // If divisor squared is greater than num, all potential factors checked
                            // s_is_prime_temp remains 1. No change to s_divisor. Will go to S_FINISH.
                        end else begin
                            // Not divisible by current s_divisor, and haven't checked all divisors yet
                            s_divisor <= s_divisor + 2; // Move to the next odd divisor
                            // s_is_prime_temp remains 1.
                        end
                    end
                end

                S_FINISH: begin
                    // Calculation is complete
                    is_prime <= s_is_prime_temp; // Set the final output
                    done <= 1;                   // Signal completion
                end
            endcase
        end
    end

    // Next State Logic (Combinational)
    always @(*) begin
        next_state = current_state; // Default: stay in the same state

        case (current_state)
            S_IDLE: begin
                if (start) begin
                    next_state = S_INIT; // If 'start' is asserted, move to S_INIT
                end
            end

            S_INIT: begin
                // After initialization, decide whether to check further or finish
                if (s_num < 2 || s_num == 2 || s_num == 3 || (s_num % 2 == 0 && s_num > 2) ) begin
                    // For 0, 1, 2, 3, and even numbers > 2, result is known
                    next_state = S_FINISH;
                end else begin
                    // For odd numbers >= 5, proceed to check divisors
                    next_state = S_CHECK;
                end
            end

            S_CHECK: begin
                // This logic determines transition from S_CHECK based on current values
                // Assumes s_is_prime_temp is 1 if we are in S_CHECK and no divisor found yet.
                if (!s_is_prime_temp) begin 
                    // This case handles if s_is_prime_temp was set to 0 in the current clock cycle's data path update
                    // (e.g. s_num % s_divisor == 0 was true)
                    next_state = S_FINISH;
				end
                else if (s_num % s_divisor == 0) begin
                    // If divisible by current s_divisor (and s_is_prime_temp was 1)
                    next_state = S_FINISH; // s_is_prime_temp will be set to 0 in data path
				end
                else if ((s_divisor * s_divisor) > s_num) begin
                    // If all necessary divisors have been checked (d*d > num)
                    next_state = S_FINISH; // s_is_prime_temp remains 1 (it's prime)
				end
                else begin
                    // Otherwise, continue checking with the next divisor
                    next_state = S_CHECK; // s_divisor will be incremented in data path
				end
                
            end

            S_FINISH: begin
                // After finishing, return to IDLE to be ready for a new 'start'
                // 'done' is high for one cycle. If 'start' is held high, it might restart.
                // This design assumes 'start' is a pulse or external controller handles it.
                next_state = S_IDLE;
            end

            default: begin
                next_state = S_IDLE; // Default to IDLE for any undefined states
            end
        endcase
    end

endmodule
