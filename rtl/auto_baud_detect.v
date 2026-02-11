// Auto baud rate detector
// Measures minimum pulse width on RX line, matches to standard baud rates
// Locks after LOCK_THRESHOLD consecutive matches
module auto_baud_detect #(
    parameter CLK_FREQ       = 50_000_000,
    parameter LOCK_THRESHOLD = 3
)(
    input  wire        clk,
    input  wire        rst_n,
    input  wire        rxd,          // raw UART RX input (already synchronized)
    output reg         baud_locked,
    output reg  [15:0] baud_div,     // divisor for baud_gen (CLK_FREQ / baud / 16)
    output reg  [2:0]  baud_index    // 0=9600,1=19200,2=38400,3=57600,4=115200
);

    // Expected full-bit widths at each baud rate (CLK_FREQ / baud)
    // 9600:   5208,  19200: 2604,  38400: 1302,  57600: 868,  115200: 434
    // Tolerance: +/- 4%
    localparam [15:0] WIDTH_115200 = CLK_FREQ / 115200;
    localparam [15:0] WIDTH_57600  = CLK_FREQ / 57600;
    localparam [15:0] WIDTH_38400  = CLK_FREQ / 38400;
    localparam [15:0] WIDTH_19200  = CLK_FREQ / 19200;
    localparam [15:0] WIDTH_9600   = CLK_FREQ / 9600;

    // Divisor values (CLK_FREQ / baud / 16)
    localparam [15:0] DIV_115200 = CLK_FREQ / 115200 / 16;
    localparam [15:0] DIV_57600  = CLK_FREQ / 57600  / 16;
    localparam [15:0] DIV_38400  = CLK_FREQ / 38400  / 16;
    localparam [15:0] DIV_19200  = CLK_FREQ / 19200  / 16;
    localparam [15:0] DIV_9600   = CLK_FREQ / 9600   / 16;

    // State
    reg        rxd_prev;
    reg [15:0] pulse_count;
    reg [15:0] min_width;
    reg        measuring;
    reg [2:0]  match_count;
    reg [2:0]  last_match_index;

    // Edge detection
    wire falling_edge = rxd_prev & ~rxd;
    wire rising_edge  = ~rxd_prev & rxd;
    wire any_edge     = falling_edge | rising_edge;

    // Baud rate matching function - finds closest standard baud rate
    // Returns index: 0=9600, 1=19200, 2=38400, 3=57600, 4=115200, 5=no match
    reg [2:0]  matched_index;
    reg [15:0] matched_div;

    always @(*) begin
        // Check minimum width against known baud rates (4% tolerance)
        if (min_width >= WIDTH_115200 * 96 / 100 && min_width <= WIDTH_115200 * 104 / 100) begin
            matched_index = 3'd4;
            matched_div   = DIV_115200;
        end else if (min_width >= WIDTH_57600 * 96 / 100 && min_width <= WIDTH_57600 * 104 / 100) begin
            matched_index = 3'd3;
            matched_div   = DIV_57600;
        end else if (min_width >= WIDTH_38400 * 96 / 100 && min_width <= WIDTH_38400 * 104 / 100) begin
            matched_index = 3'd2;
            matched_div   = DIV_38400;
        end else if (min_width >= WIDTH_19200 * 96 / 100 && min_width <= WIDTH_19200 * 104 / 100) begin
            matched_index = 3'd1;
            matched_div   = DIV_19200;
        end else if (min_width >= WIDTH_9600 * 96 / 100 && min_width <= WIDTH_9600 * 104 / 100) begin
            matched_index = 3'd0;
            matched_div   = DIV_9600;
        end else begin
            matched_index = 3'd5;  // no match
            matched_div   = 16'd0;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rxd_prev         <= 1'b1;
            pulse_count      <= 16'd0;
            min_width        <= 16'hFFFF;
            measuring        <= 1'b0;
            match_count      <= 3'd0;
            last_match_index <= 3'd5;
            baud_locked      <= 1'b0;
            baud_div         <= 16'd0;
            baud_index       <= 3'd0;
        end else begin
            rxd_prev <= rxd;

            if (baud_locked) begin
                // Stay locked until reset
            end else if (falling_edge && !measuring) begin
                // Start measuring on falling edge (idle->start bit)
                measuring   <= 1'b1;
                pulse_count <= 16'd1;
            end else if (measuring) begin
                if (any_edge) begin
                    // End of pulse - record width
                    if (pulse_count < min_width)
                        min_width <= pulse_count;

                    // Check if we have a valid match now
                    if (matched_index != 3'd5) begin
                        if (matched_index == last_match_index) begin
                            match_count <= match_count + 1'b1;
                            if (match_count + 1'b1 >= LOCK_THRESHOLD) begin
                                baud_locked <= 1'b1;
                                baud_div    <= matched_div;
                                baud_index  <= matched_index;
                            end
                        end else begin
                            last_match_index <= matched_index;
                            match_count      <= 3'd1;
                        end
                    end

                    // Start counting next pulse
                    pulse_count <= 16'd1;
                end else begin
                    // Continue counting current pulse
                    if (pulse_count < 16'hFFFE)
                        pulse_count <= pulse_count + 1'b1;
                end
            end
        end
    end

endmodule
