// prime_top_de0_cv.v
// Top-level module for DE0-CV FPGA with RAM write/read and prime checking.
// SW[9:8]: Operation mode (00:Idle, 01:Write, 10:Read/Check, 11:Reset RAM)
// SW[7:0]: Data input for RAM write
// KEY0: Trigger for next read/check
// KEY1: Register data to RAM in write mode
// LEDR[7:0]: Output display

module prime_top_de0_cv (
    input CLOCK_50,          // 50 MHz clock
    input nRESET,            // Active-low global reset
    input [9:0] SW,          // Switches: SW[9:8] for mode, SW[7:0] for data
    input KEY0,              // Active-low push button 0
    input KEY1,              // Active-low push button 1
    output reg [7:0] LEDR    // 8 LEDs for output
);

    // Operation Modes from SW[9:8]
    localparam MODE_IDLE        = 2'b00;
    localparam MODE_RAM_WRITE   = 2'b01;
    localparam MODE_RAM_READ    = 2'b11;
    localparam MODE_RAM_RESET   = 2'b10;

    // FSM States
    localparam S_INIT                   = 4'b0000;
    localparam S_IDLE                   = 4'b0001;
    // RAM Write States
    localparam S_WRITE_SETUP            = 4'b0010;
    localparam S_WRITE_WAIT_KEY         = 4'b0011;
    localparam S_WRITE_EXECUTE          = 4'b0100;
    localparam S_WRITE_DONE             = 4'b0101;
    // RAM Read & Prime Check States
    localparam S_READ_SETUP             = 4'b0110;
    localparam S_READ_WAIT_KEY          = 4'b0111; // Wait for KEY0 to start/continue read
    localparam S_READ_REQUEST_RAM       = 4'b1000;
    localparam S_READ_WAIT_RAM_DATA     = 4'b1001; // Wait 1 cycle for RAM output
    localparam S_PRIME_CHECK_START      = 4'b1010;
    localparam S_PRIME_CHECK_WAIT_DONE  = 4'b1011;
    localparam S_SHOW_RESULT            = 4'b1100;
    // RAM Reset States
    localparam S_RESET_RAM_START        = 4'b1101;
    localparam S_RESET_RAM_WRITE_ZERO   = 4'b1110;
    localparam S_RESET_RAM_NEXT_ADDR    = 4'b1111;

    reg [3:0] current_state, next_state;

    // Registered versions of inputs
    reg [1:0] op_mode;
    reg [7:0] data_from_sw;

    // Push button edge detection (active low buttons)
    reg registered_key0, prev_registered_key0;
    reg registered_key1, prev_registered_key1;
    wire key0_pressed_event;
    wire key1_pressed_event;

    // RAM interface
    reg ram_we;
    reg [6:0] ram_addr_reg;      // Register to hold address for RAM
    reg [7:0] ram_din_reg;       // Register to hold data for RAM input
    wire [7:0] ram_dout;

    // RAM address pointers
    reg [6:0] ram_write_addr_ptr;    // Points to next address to write
    reg [7:0] ram_read_addr_ptr;     // Points to next address to read (extended to 8 bits for 128 detection)
    reg [6:0] ram_reset_addr_ptr;    // Used for iterating during RAM reset

    // Prime Number Checker interface
    reg [7:0] pnc_num_in;
    reg  pnc_start;
    wire pnc_is_prime;
    wire pnc_done;

    reg [7:0] data_read_from_ram_reg; // Stores the number read from RAM for PNC
    reg s_result_is_prime;            // Stores the primality result for display 

    // Instantiate RAM
    ram_128x8_writable the_ram (
        .clk(CLOCK_50),
        .we(ram_we),
        .addr(ram_addr_reg),
        .din(ram_din_reg),
        .dout(ram_dout)
    );

    // Instantiate Prime Number Checker
    prime_number_checker #(
        .N_BITS(8)
    ) the_prime_checker (
        .clk(CLOCK_50),
        .rst_n(nRESET), 
        .start(pnc_start),
        .num_in(pnc_num_in),
        .is_prime(pnc_is_prime),
        .done(pnc_done)
    );

    // Debouncer/Edge detector for KEY0 (active low)
    always @(posedge CLOCK_50 or negedge nRESET) begin
        if (!nRESET) begin
            registered_key0      <= 1'b1; 
            prev_registered_key0 <= 1'b1; 
        end else begin
            registered_key0      <= KEY0; 
            prev_registered_key0 <= registered_key0; 
        end
    end
    assign key0_pressed_event = (~registered_key0 && prev_registered_key0); 

    // Debouncer/Edge detector for KEY1 (active low)
    always @(posedge CLOCK_50 or negedge nRESET) begin
        if (!nRESET) begin
            registered_key1      <= 1'b1; 
            prev_registered_key1 <= 1'b1; 
        end else begin
            registered_key1      <= KEY1; 
            prev_registered_key1 <= registered_key1; 
        end
    end
    assign key1_pressed_event = (~registered_key1 && prev_registered_key1); 

    // Register switch inputs
    always @(posedge CLOCK_50 or negedge nRESET) begin
        if (!nRESET) begin
            op_mode <= MODE_IDLE;
            data_from_sw <= 8'd0;
        end else begin
            op_mode <= SW[9:8];
            data_from_sw <= SW[7:0];
        end
    end

    // FSM State Register
    always @(posedge CLOCK_50 or negedge nRESET) begin
        if (!nRESET) begin
            current_state <= S_INIT;
        end else begin
            current_state <= next_state;
        end
    end

    // FSM Output Logic and Register Updates (Data Path)
    always @(posedge CLOCK_50 or negedge nRESET) begin
        if (!nRESET) begin
            LEDR <= 8'h00;
            pnc_start <= 1'b0;
            pnc_num_in <= 8'd0;
            ram_we <= 1'b0;
            ram_addr_reg <= 7'd0;
            ram_din_reg <= 8'd0;
            ram_write_addr_ptr <= 7'd0;
            ram_read_addr_ptr <= 7'd0; // Actual range 0-127, use 128 to indicate end
            ram_reset_addr_ptr <= 7'd0;
            data_read_from_ram_reg <= 8'd0;
            s_result_is_prime <= 1'b0; // Reset added register 
        end else begin
            // Default assignments for signals controlled by FSM
            pnc_start <= 1'b0; 
            ram_we <= 1'b0;

            case (current_state)
                S_INIT: begin
                    LEDR <= 8'h00;
                    ram_write_addr_ptr <= 7'd0;
                    ram_read_addr_ptr <= 7'd0;
                    ram_reset_addr_ptr <= 7'd0;
                    s_result_is_prime <= 1'b0;
                end

                S_IDLE: begin
                    LEDR <= 8'h00; 
                end

                // RAM Write States
                S_WRITE_SETUP: begin
                    LEDR <= 8'hF0; 
                end
                S_WRITE_WAIT_KEY: begin
                    LEDR <= 8'hF0; 
                    ram_addr_reg <= ram_write_addr_ptr; 
                    ram_din_reg <= data_from_sw; 
                end
                S_WRITE_EXECUTE: begin
                    LEDR <= 8'hF0; 
                    ram_we <= 1'b1;                     
                    ram_addr_reg <= ram_write_addr_ptr; 
                    ram_din_reg <= data_from_sw; 
                end
                S_WRITE_DONE: begin
                    LEDR <= 8'hF0; 
                    ram_we <= 1'b0;                    
                    if (ram_write_addr_ptr < 127) begin 
                        ram_write_addr_ptr <= ram_write_addr_ptr + 1;
                    end
                end

                // RAM Read & Prime Check States
                S_READ_SETUP: begin
                    LEDR <= 8'h0F; 
                    ram_read_addr_ptr <= 7'd0; // Reset read pointer for new sequence 
                end
                 S_READ_WAIT_KEY: begin
                    LEDR <= 8'h0F; 
                end
                S_READ_REQUEST_RAM: begin
                    LEDR <= 8'h0F; 
                    ram_addr_reg <= ram_read_addr_ptr[6:0]; // Use 7 bits for actual RAM address
                    ram_we <= 1'b0; 
                end
                S_READ_WAIT_RAM_DATA: begin
                    LEDR <= 8'h0F; 
                end
                S_PRIME_CHECK_START: begin
                    LEDR <= 8'h0F; 
                    data_read_from_ram_reg <= ram_dout; 
                    pnc_num_in <= ram_dout;             
                    pnc_start <= 1'b1;                  
                end
                S_PRIME_CHECK_WAIT_DONE: begin
                    LEDR <= 8'h0F; 
                    pnc_start <= 1'b0; 
                    // Latch result and increment pointer when pnc is done 
                    if (pnc_done) begin 
                        s_result_is_prime <= pnc_is_prime;
                        if (ram_read_addr_ptr <= 127) begin // If current address was <= 127
                           ram_read_addr_ptr <= ram_read_addr_ptr + 1; // Point to next, can become 128
                        end
                    end
                end
                S_SHOW_RESULT: begin // LEDR shows latched result ***
                    if (s_result_is_prime) begin
                        LEDR <= 8'hFF; // All 8 LEDs ON for prime
                    end else begin
                        LEDR <= 8'h07; // Lower 3 LEDs ON for not prime
                    end
                end

                // RAM Reset States
                S_RESET_RAM_START: begin
                    LEDR <= 8'hAA; 
                    ram_reset_addr_ptr <= 7'd0; 
                    ram_write_addr_ptr <= 7'd0; 
                    ram_read_addr_ptr <= 7'd0;  
                end
                S_RESET_RAM_WRITE_ZERO: begin
                    LEDR <= 8'hAA; 
                    ram_addr_reg <= ram_reset_addr_ptr;
                    ram_din_reg <= 8'd0;
                    ram_we <= 1'b1;
                end
                S_RESET_RAM_NEXT_ADDR: begin
                    LEDR <= 8'hAA; 
                    ram_we <= 1'b0;
                    if (ram_reset_addr_ptr < 127) begin
                        ram_reset_addr_ptr <= ram_reset_addr_ptr + 1;
                    end
                end
                default: begin
                    // Should not happen
                end
            endcase
        end
    end

    // FSM Next State Logic (Combinational)
    always @(*) begin
        next_state = current_state; 

        if (current_state != S_INIT && SW[9:8] != op_mode) begin 
             next_state = S_IDLE; 
        end else begin
            case (current_state)
                S_INIT: begin
                    next_state = S_IDLE;
                end

                S_IDLE: begin
                    case (op_mode) 
                        MODE_IDLE:      next_state = S_IDLE;
                        MODE_RAM_WRITE: next_state = S_WRITE_SETUP;
                        MODE_RAM_READ:  next_state = S_READ_SETUP;
                        MODE_RAM_RESET: next_state = S_RESET_RAM_START;
                        default:        next_state = S_IDLE;
                    endcase
                end

                // RAM Write States
                S_WRITE_SETUP: begin
                    next_state = S_WRITE_WAIT_KEY;
                end
                S_WRITE_WAIT_KEY: begin
                    if (key1_pressed_event && ram_write_addr_ptr <= 127) begin 
                        next_state = S_WRITE_EXECUTE;
                    end else begin
                        next_state = S_WRITE_WAIT_KEY; 
                    end
                end
                S_WRITE_EXECUTE: begin
                    next_state = S_WRITE_DONE;
                end
                S_WRITE_DONE: begin
                    next_state = S_WRITE_WAIT_KEY;
                end

                // RAM Read & Prime Check States
                S_READ_SETUP: begin
                    next_state = S_READ_WAIT_KEY;
                end
                S_READ_WAIT_KEY: begin
                    // Check ram_read_addr_ptr (0-127 valid for read) 
                    if (key0_pressed_event && ram_read_addr_ptr <= 127) begin 
                        next_state = S_READ_REQUEST_RAM;
                    end else begin
                        next_state = S_READ_WAIT_KEY; 
                    end
                end
                S_READ_REQUEST_RAM: begin
                    next_state = S_READ_WAIT_RAM_DATA; 
                end
                S_READ_WAIT_RAM_DATA: begin
                    next_state = S_PRIME_CHECK_START; 
                end
                S_PRIME_CHECK_START: begin
                    next_state = S_PRIME_CHECK_WAIT_DONE;
                end
                S_PRIME_CHECK_WAIT_DONE: begin
                    if (pnc_done) begin
                        next_state = S_SHOW_RESULT;
                    end else begin
                        next_state = S_PRIME_CHECK_WAIT_DONE;
                    end
                end
                S_SHOW_RESULT: begin // Stays here until next KEY0 or end of RAM 
                    if (key0_pressed_event) begin
                        // ram_read_addr_ptr now points to the *next* address to read, or 128 if done
                        if (ram_read_addr_ptr <= 127) begin 
                            next_state = S_READ_REQUEST_RAM; // Process next number
                        end else begin // End of RAM (ram_read_addr_ptr is 128)
                            next_state = S_READ_SETUP; // Go to setup, which will reset pointer
                        end
                    end else begin
                        next_state = S_SHOW_RESULT; // Stay and hold LEDR value
                    end
                end

                // RAM Reset States
                S_RESET_RAM_START: begin
                    next_state = S_RESET_RAM_WRITE_ZERO;
                end
                S_RESET_RAM_WRITE_ZERO: begin
                    next_state = S_RESET_RAM_NEXT_ADDR;
                end
                S_RESET_RAM_NEXT_ADDR: begin
                    if (ram_reset_addr_ptr < 127) begin 
                        next_state = S_RESET_RAM_WRITE_ZERO; 
                    end else begin 
                        next_state = S_IDLE; 
                    end
                end
                default: begin
                    next_state = S_IDLE;
                end
            endcase
        end
    end

endmodule