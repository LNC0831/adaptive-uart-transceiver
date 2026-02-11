// UART Receiver - 8N1, 16x oversampling
// Double-FF synchronizer on RX input, midpoint sampling
module uart_rx (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rxd,         // raw UART RX pin
    input  wire       tick,        // 16x baud clock tick
    input  wire       enable,      // enable reception (baud locked)
    output reg  [7:0] rx_data,
    output reg        data_valid,
    output reg        frame_error
);

    // States
    localparam S_IDLE  = 2'd0;
    localparam S_START = 2'd1;
    localparam S_DATA  = 2'd2;
    localparam S_STOP  = 2'd3;

    // Double-FF synchronizer
    reg rxd_meta, rxd_sync;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rxd_meta <= 1'b1;
            rxd_sync <= 1'b1;
        end else begin
            rxd_meta <= rxd;
            rxd_sync <= rxd_meta;
        end
    end

    reg [1:0] state;
    reg [3:0] tick_count;   // 0-15 within each bit
    reg [2:0] bit_count;    // 0-7 for data bits
    reg [7:0] shift_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= S_IDLE;
            tick_count  <= 4'd0;
            bit_count   <= 3'd0;
            shift_reg   <= 8'd0;
            rx_data     <= 8'd0;
            data_valid  <= 1'b0;
            frame_error <= 1'b0;
        end else begin
            data_valid  <= 1'b0;
            frame_error <= 1'b0;

            case (state)
                S_IDLE: begin
                    if (enable && ~rxd_sync) begin
                        // Falling edge detected - possible start bit
                        state      <= S_START;
                        tick_count <= 4'd0;
                    end
                end

                S_START: begin
                    if (tick) begin
                        if (tick_count == 4'd7) begin
                            // Midpoint of start bit
                            if (~rxd_sync) begin
                                // Valid start bit
                                tick_count <= 4'd0;
                                bit_count  <= 3'd0;
                                state      <= S_DATA;
                            end else begin
                                // False start - back to idle
                                state <= S_IDLE;
                            end
                        end else begin
                            tick_count <= tick_count + 1'b1;
                        end
                    end
                end

                S_DATA: begin
                    if (tick) begin
                        if (tick_count == 4'd15) begin
                            tick_count <= 4'd0;
                            // Sample at midpoint (after 15 ticks from previous midpoint)
                            shift_reg <= {rxd_sync, shift_reg[7:1]};  // LSB first
                            if (bit_count == 3'd7) begin
                                state <= S_STOP;
                            end else begin
                                bit_count <= bit_count + 1'b1;
                            end
                        end else begin
                            tick_count <= tick_count + 1'b1;
                        end
                    end
                end

                S_STOP: begin
                    if (tick) begin
                        if (tick_count == 4'd15) begin
                            // Midpoint of stop bit
                            if (rxd_sync) begin
                                // Valid stop bit
                                rx_data    <= shift_reg;
                                data_valid <= 1'b1;
                            end else begin
                                // Frame error - stop bit is 0
                                frame_error <= 1'b1;
                            end
                            state <= S_IDLE;
                        end else begin
                            tick_count <= tick_count + 1'b1;
                        end
                    end
                end
            endcase
        end
    end

endmodule
