// Adaptive baud rate UART transceiver - top level
// Features: auto baud detection, 16x oversampling, loopback echo
module uart_top #(
    parameter CLK_FREQ = 50_000_000
)(
    input  wire       clk,
    input  wire       rst_n,
    // UART interface
    input  wire       uart_rxd,
    output wire       uart_txd,
    // Status LEDs
    output wire       led_locked,     // LED[0]: baud rate locked
    output wire       led_rx_active,  // LED[1]: RX activity
    output wire       led_tx_active,  // LED[2]: TX activity
    output wire       led_frame_err   // LED[3]: frame error
);

    // Internal signals
    wire        baud_locked;
    wire [15:0] baud_div;
    wire [2:0]  baud_index;
    wire        rx_tick, tx_tick;
    wire [7:0]  rx_data;
    wire        data_valid;
    wire        frame_error;
    wire        tx_busy;

    // Double-FF synchronizer for RX input (used by auto_baud_detect)
    reg rxd_meta, rxd_sync;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rxd_meta <= 1'b1;
            rxd_sync <= 1'b1;
        end else begin
            rxd_meta <= uart_rxd;
            rxd_sync <= rxd_meta;
        end
    end

    // Auto baud rate detection
    auto_baud_detect #(
        .CLK_FREQ       (CLK_FREQ),
        .LOCK_THRESHOLD (3)
    ) abd (
        .clk         (clk),
        .rst_n       (rst_n),
        .rxd         (rxd_sync),
        .baud_locked (baud_locked),
        .baud_div    (baud_div),
        .baud_index  (baud_index)
    );

    // RX baud generator
    baud_gen rx_baud (
        .clk     (clk),
        .rst_n   (rst_n),
        .divisor (baud_div),
        .enable  (baud_locked),
        .tick    (rx_tick)
    );

    // TX baud generator (same divisor)
    baud_gen tx_baud (
        .clk     (clk),
        .rst_n   (rst_n),
        .divisor (baud_div),
        .enable  (baud_locked),
        .tick    (tx_tick)
    );

    // UART Receiver
    uart_rx rx (
        .clk         (clk),
        .rst_n       (rst_n),
        .rxd         (uart_rxd),
        .tick        (rx_tick),
        .enable      (baud_locked),
        .rx_data     (rx_data),
        .data_valid  (data_valid),
        .frame_error (frame_error)
    );

    // UART Transmitter (loopback: echo received data)
    uart_tx tx (
        .clk      (clk),
        .rst_n    (rst_n),
        .tick     (tx_tick),
        .tx_start (data_valid & ~tx_busy),  // auto-send on receive
        .tx_data  (rx_data),
        .txd      (uart_txd),
        .tx_busy  (tx_busy)
    );

    // LED outputs
    assign led_locked   = baud_locked;
    assign led_frame_err = frame_error;

    // Activity indicators (active-high pulse stretchers)
    reg [19:0] rx_activity_cnt;
    reg [19:0] tx_activity_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_activity_cnt <= 20'd0;
            tx_activity_cnt <= 20'd0;
        end else begin
            // RX activity: extend pulse for ~20ms at 50MHz
            if (data_valid)
                rx_activity_cnt <= 20'hFFFFF;
            else if (rx_activity_cnt != 20'd0)
                rx_activity_cnt <= rx_activity_cnt - 1'b1;

            // TX activity
            if (data_valid & ~tx_busy)
                tx_activity_cnt <= 20'hFFFFF;
            else if (tx_activity_cnt != 20'd0)
                tx_activity_cnt <= tx_activity_cnt - 1'b1;
        end
    end

    assign led_rx_active = (rx_activity_cnt != 20'd0);
    assign led_tx_active = (tx_activity_cnt != 20'd0);

endmodule
