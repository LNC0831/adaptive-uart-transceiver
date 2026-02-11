// UART Transmitter - 8N1
// Serializes 8-bit data with start and stop bits
module uart_tx (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       tick,       // 16x baud clock tick
    input  wire       tx_start,   // pulse to begin transmission
    input  wire [7:0] tx_data,    // data to transmit
    output reg        txd,        // UART TX output
    output reg        tx_busy     // high during transmission
);

    // States
    localparam S_IDLE  = 2'd0;
    localparam S_START = 2'd1;
    localparam S_DATA  = 2'd2;
    localparam S_STOP  = 2'd3;

    reg [1:0] state;
    reg [3:0] tick_count;
    reg [2:0] bit_count;
    reg [7:0] shift_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= S_IDLE;
            tick_count <= 4'd0;
            bit_count  <= 3'd0;
            shift_reg  <= 8'd0;
            txd        <= 1'b1;   // idle high
            tx_busy    <= 1'b0;
        end else begin
            case (state)
                S_IDLE: begin
                    txd <= 1'b1;
                    if (tx_start) begin
                        state      <= S_START;
                        shift_reg  <= tx_data;
                        tick_count <= 4'd0;
                        tx_busy    <= 1'b1;
                    end
                end

                S_START: begin
                    txd <= 1'b0;  // start bit
                    if (tick) begin
                        if (tick_count == 4'd15) begin
                            tick_count <= 4'd0;
                            bit_count  <= 3'd0;
                            state      <= S_DATA;
                        end else begin
                            tick_count <= tick_count + 1'b1;
                        end
                    end
                end

                S_DATA: begin
                    txd <= shift_reg[0];  // LSB first
                    if (tick) begin
                        if (tick_count == 4'd15) begin
                            tick_count <= 4'd0;
                            shift_reg  <= {1'b0, shift_reg[7:1]};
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
                    txd <= 1'b1;  // stop bit
                    if (tick) begin
                        if (tick_count == 4'd15) begin
                            state   <= S_IDLE;
                            tx_busy <= 1'b0;
                        end else begin
                            tick_count <= tick_count + 1'b1;
                        end
                    end
                end
            endcase
        end
    end

endmodule
