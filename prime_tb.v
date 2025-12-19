// prime_tb.v
// Testbench for prime_top_de0_cv

`timescale 1ns / 1ps

module prime_tb;

    // Inputs
    reg CLOCK_50;
    reg nRESET;
    reg [9:0] SW;
    reg KEY0;
    reg KEY1;

    // Outputs
    wire [7:0] LEDR;

    // Instantiate the Unit Under Test (UUT)
    prime_top_de0_cv uut (
        .CLOCK_50(CLOCK_50),
        .nRESET(nRESET),
        .SW(SW),
        .KEY0(KEY0),
        .KEY1(KEY1),
        .LEDR(LEDR)
    );

	 
	 
    // Clock generation
    initial begin
        CLOCK_50 = 0;
        forever #10 CLOCK_50 = ~CLOCK_50; // 50MHz clock (20ns period)
    end

    // Stimulus
    initial begin
        // Initialize Inputs
        nRESET = 1; // Not in reset
        SW = 10'b0000000000; // Mode IDLE, Data 0
        KEY0 = 1'b1; // Not pressed
        KEY1 = 1'b1; // Not pressed

        // Apply reset
        #5 nRESET = 0;
        #25 nRESET = 1; // Release reset (after >1 clock cycle)
        #50; // Wait for FSM to settle in S_IDLE

        $display("TB: === Test 1: IDLE Mode ===");
        SW[9:8] = 2'b00; // Mode IDLE
        #100;
        $display("TB: LEDR in IDLE: %h", LEDR); // Expected 00

        $display("TB: === Test 2: RAM RESET Mode ===");
        SW[9:8] = 2'b11; // Mode RAM_RESET
        #5; // Allow mode change to register
        $display("TB: Switched to RAM_RESET mode. LEDR: %h (should be AA)", LEDR);
        // Wait for RAM reset to complete (128 addresses * 2 states per addr approx + setup)
        // Each address takes S_RESET_RAM_WRITE_ZERO and S_RESET_RAM_NEXT_ADDR
        // So, 128 * 2 * 20ns = 5120ns. Add some buffer.
        #6000;
        $display("TB: RAM RESET complete. LEDR: %h (should be 00 if back to IDLE, or AA if still in reset state before op_mode change takes effect)", LEDR);
        // Ensure it goes to IDLE if switches are changed, or stays resetting if SW[9:8] is 2'b11
        // For this test, assume it completes and would go to IDLE if op_mode changed.
        // The internal ram_write_addr_ptr and ram_read_addr_ptr should be 0. (Cannot check directly from here)

        $display("TB: === Test 3: RAM WRITE Mode ===");
        SW[9:8] = 2'b01; // Mode RAM_WRITE
        #50; // Settle into S_WRITE_SETUP / S_WRITE_WAIT_KEY
        $display("TB: Switched to RAM_WRITE mode. LEDR: %h (should be F0)", LEDR);

        // Write first number: 7 (prime) to address 0
        SW[7:0] = 8'd7;
        #10;
        KEY1 = 0; // Press KEY1
        #20;      // Hold for one clock cycle
        KEY1 = 1; // Release KEY1
        #100;     // Wait for write cycle to complete and FSM to return to S_WRITE_WAIT_KEY
        $display("TB: Wrote 7 to RAM. LEDR: %h (should be F0)", LEDR);

        // Write second number: 10 (not prime) to address 1
        SW[7:0] = 8'd10;
        #10;
        KEY1 = 0; // Press KEY1
        #20;
        KEY1 = 1; // Release KEY1
        #100;
        $display("TB: Wrote 10 to RAM. LEDR: %h (should be F0)", LEDR);

        // Write third number: 13 (prime) to address 2
        SW[7:0] = 8'd13;
        #10;
        KEY1 = 0; // Press KEY1
        #20;
        KEY1 = 1; // Release KEY1
        #100;
        $display("TB: Wrote 13 to RAM. LEDR: %h (should be F0)", LEDR);

        $display("TB: === Test 4: RAM READ & PRIME CHECK Mode ===");
        SW[9:8] = 2'b10; // Mode RAM_READ
        #50; // Settle into S_READ_SETUP / S_READ_WAIT_KEY
        $display("TB: Switched to RAM_READ mode. LEDR: %h (should be 0F)", LEDR);

        // Read and check first number (7)
        $display("TB: Pressing KEY0 to read first number (7)...");
        KEY0 = 0; // Press KEY0
        #20;
        KEY0 = 1; // Release KEY0
        // Wait for RAM read, prime check (can take many cycles for prime_number_checker)
        // Prime check for 7: Divisors 3, 5. (3*3=9 > 7). Fast.

        #2000; // Wait for result. Adjust if prime checker is slow.
        $display("TB: Result for 7 (prime): LEDR = %h (Expected FF)", LEDR);

        // Read and check second number (10)
        $display("TB: Pressing KEY0 to read second number (10)...");
        KEY0 = 0; // Press KEY0
        #20;
        KEY0 = 1; // Release KEY0
        #2000; // Wait for result
        $display("TB: Result for 10 (not prime): LEDR = %h (Expected 07)", LEDR);

        // Read and check third number (13)
        $display("TB: Pressing KEY0 to read third number (13)...");
        KEY0 = 0; // Press KEY0
        #20;
        KEY0 = 1; // Release KEY0
        #2000; // Wait for result
        $display("TB: Result for 13 (prime): LEDR = %h (Expected FF)", LEDR);

        $display("TB: === Test 5: Mode change during operation (e.g., to IDLE) ===");
        SW[9:8] = 2'b00; // Switch to IDLE mode
        #100;
        $display("TB: Switched to IDLE mode. LEDR: %h (Expected 00)", LEDR);

        $display("TB: === Test Bench Finished ===");
        #100;
        $finish;
    end

endmodule
