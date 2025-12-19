// ram_128x8_writable.v
// Behavioral model for a 128x8 Synchronous RAM with write capability.

module ram_128x8_writable (
    input clk,                // Clock
    input we,                 // Write enable
    input [6:0] addr,         // 7-bit address for 128 locations
    input [7:0] din,          // 8-bit data input
    output reg [7:0] dout     // 8-bit data output
);

    // Declare the RAM array: 128 locations, each 8 bits wide
    reg [7:0] memory [0:127];
    integer i;

    // Initialize memory to 0 
    initial begin
        for (i = 0; i < 128; i = i + 1) begin
            memory[i] = 8'd0;
        end
    end

    always @(posedge clk) begin
        // Write operation
        if (we) begin
            memory[addr] <= din;
        end
        dout <= memory[addr];
    end

endmodule
