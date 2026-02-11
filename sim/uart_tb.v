`timescale 1ns / 1ps

module uart_tb;

    reg         clk;
    reg         rst_n;
    reg         uart_rxd;
    wire        uart_txd;
    wire        led_locked;
    wire        led_rx_active;
    wire        led_tx_active;
    wire        led_frame_err;

    `include "mcp_report.vh"

    // DUT
    uart_top #(.CLK_FREQ(50_000_000)) dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .uart_rxd      (uart_rxd),
        .uart_txd      (uart_txd),
        .led_locked    (led_locked),
        .led_rx_active (led_rx_active),
        .led_tx_active (led_tx_active),
        .led_frame_err (led_frame_err)
    );

    // 50 MHz clock (20 ns period)
    initial clk = 0;
    always #10 clk = ~clk;

    // Bit period in ns for each baud rate
    localparam integer BP_115200 = 8681;
    localparam integer BP_9600   = 104167;
    localparam integer BP_38400  = 26042;

    // Frame error sticky flag with manual clear
    reg frame_error_seen;
    reg clear_fe;
    always @(posedge clk) begin
        if (!rst_n || clear_fe)
            frame_error_seen <= 1'b0;
        else if (dut.rx.frame_error)
            frame_error_seen <= 1'b1;
    end

    // TX echo capture
    reg [7:0] tx_captured;

    // Task: send one UART byte (8N1, LSB first)
    task send_byte;
        input [7:0] data;
        input integer bp;
        integer i;
        begin
            uart_rxd = 0;           // start bit
            #(bp);
            for (i = 0; i < 8; i = i + 1) begin
                uart_rxd = data[i]; // data bits LSB first
                #(bp);
            end
            uart_rxd = 1;           // stop bit
            #(bp);
        end
    endtask

    // Task: send byte with invalid stop bit
    task send_byte_bad_stop;
        input [7:0] data;
        input integer bp;
        integer i;
        begin
            uart_rxd = 0;
            #(bp);
            for (i = 0; i < 8; i = i + 1) begin
                uart_rxd = data[i];
                #(bp);
            end
            uart_rxd = 0;           // BAD stop bit
            #(bp);
            uart_rxd = 1;           // return to idle
        end
    endtask

    // Task: capture one echoed byte from uart_txd
    task capture_tx;
        input integer bp;
        integer i;
        begin
            @(negedge uart_txd);    // wait for TX start bit falling edge
            #(bp * 3 / 2);         // advance to midpoint of D0 (1.5 bit periods)
            for (i = 0; i < 8; i = i + 1) begin
                tx_captured[i] = uart_txd;
                if (i < 7) #(bp);
            end
            #(bp);                  // wait through stop bit
        end
    endtask

    // Main test sequence
    initial begin
        `MCP_INIT

        rst_n       = 0;
        uart_rxd    = 1;
        tx_captured = 0;
        clear_fe    = 0;

        #200;
        rst_n = 1;
        #200;

        // ============================================================
        // G1: Auto baud detection at 115200
        // ============================================================
        `MCP_GROUP_BEGIN("G1: Baud detect 115200")
        `MCP_LOG("Sending 3x 0x55 at 115200 baud")

        send_byte(8'h55, BP_115200);
        send_byte(8'h55, BP_115200);
        send_byte(8'h55, BP_115200);
        #(BP_115200 * 2);

        `MCP_ASSERT("Baud locked", dut.abd.baud_locked === 1'b1)
        `MCP_ASSERT_EQ("Baud index=4 (115200)", dut.abd.baud_index, 3'd4)
        `MCP_SIGNAL_DEC("baud_div", dut.abd.baud_div)
        `MCP_SIGNAL_DEC("min_width", dut.abd.min_width)
        `MCP_GROUP_END("G1: Baud detect 115200")

        // Drain any pending TX echo from detection phase
        #(BP_115200 * 15);
        wait(dut.tx.tx_busy === 1'b0);
        #(BP_115200 * 5);

        // ============================================================
        // G2: Loopback echo verification at 115200
        // ============================================================
        `MCP_GROUP_BEGIN("G2: Loopback 115200")

        `MCP_LOG("Echo test: 0xA5")
        fork
            send_byte(8'hA5, BP_115200);
            capture_tx(BP_115200);
        join
        `MCP_ASSERT_EQ("Echo 0xA5", tx_captured, 8'hA5)

        wait(dut.tx.tx_busy === 1'b0);
        #(BP_115200 * 3);

        `MCP_LOG("Echo test: 0x3C")
        fork
            send_byte(8'h3C, BP_115200);
            capture_tx(BP_115200);
        join
        `MCP_ASSERT_EQ("Echo 0x3C", tx_captured, 8'h3C)

        wait(dut.tx.tx_busy === 1'b0);
        #(BP_115200 * 3);

        `MCP_LOG("Echo test: 0xFF")
        fork
            send_byte(8'hFF, BP_115200);
            capture_tx(BP_115200);
        join
        `MCP_ASSERT_EQ("Echo 0xFF", tx_captured, 8'hFF)

        `MCP_GROUP_END("G2: Loopback 115200")

        // ============================================================
        // G3: Reset and detect 9600 baud
        // ============================================================
        `MCP_GROUP_BEGIN("G3: Baud detect 9600")
        `MCP_LOG("Reset then 3x 0x55 at 9600 baud")

        rst_n = 0;
        uart_rxd = 1;
        #500;
        rst_n = 1;
        #500;

        send_byte(8'h55, BP_9600);
        send_byte(8'h55, BP_9600);
        send_byte(8'h55, BP_9600);
        #(BP_9600 * 2);

        `MCP_ASSERT("Baud locked 9600", dut.abd.baud_locked === 1'b1)
        `MCP_ASSERT_EQ("Baud index=0 (9600)", dut.abd.baud_index, 3'd0)
        `MCP_SIGNAL_DEC("baud_div_9600", dut.abd.baud_div)
        `MCP_SIGNAL_DEC("min_width_9600", dut.abd.min_width)
        `MCP_GROUP_END("G3: Baud detect 9600")

        #(BP_9600 * 15);
        wait(dut.tx.tx_busy === 1'b0);
        #(BP_9600 * 5);

        // ============================================================
        // G4: Edge case data patterns at 9600
        // ============================================================
        `MCP_GROUP_BEGIN("G4: Edge cases 9600")

        `MCP_LOG("Echo test: 0x00 (all zeros)")
        fork
            send_byte(8'h00, BP_9600);
            capture_tx(BP_9600);
        join
        `MCP_ASSERT_EQ("Echo 0x00", tx_captured, 8'h00)

        wait(dut.tx.tx_busy === 1'b0);
        #(BP_9600 * 3);

        `MCP_LOG("Echo test: 0xFF (all ones)")
        fork
            send_byte(8'hFF, BP_9600);
            capture_tx(BP_9600);
        join
        `MCP_ASSERT_EQ("Echo 0xFF @9600", tx_captured, 8'hFF)

        wait(dut.tx.tx_busy === 1'b0);
        #(BP_9600 * 3);

        `MCP_LOG("Echo test: 0xAA (alternating)")
        fork
            send_byte(8'hAA, BP_9600);
            capture_tx(BP_9600);
        join
        `MCP_ASSERT_EQ("Echo 0xAA", tx_captured, 8'hAA)

        `MCP_GROUP_END("G4: Edge cases 9600")

        // ============================================================
        // G5: Reset and detect 38400 baud
        // ============================================================
        `MCP_GROUP_BEGIN("G5: Baud detect 38400")
        `MCP_LOG("Reset then 3x 0x55 at 38400 baud")

        rst_n = 0;
        uart_rxd = 1;
        #500;
        rst_n = 1;
        #500;

        send_byte(8'h55, BP_38400);
        send_byte(8'h55, BP_38400);
        send_byte(8'h55, BP_38400);
        #(BP_38400 * 2);

        `MCP_ASSERT("Baud locked 38400", dut.abd.baud_locked === 1'b1)
        `MCP_ASSERT_EQ("Baud index=2 (38400)", dut.abd.baud_index, 3'd2)
        `MCP_SIGNAL_DEC("baud_div_38400", dut.abd.baud_div)
        `MCP_GROUP_END("G5: Baud detect 38400")

        #(BP_38400 * 15);
        wait(dut.tx.tx_busy === 1'b0);
        #(BP_38400 * 5);

        // ============================================================
        // G6: Frame error detection
        // ============================================================
        `MCP_GROUP_BEGIN("G6: Frame error")
        `MCP_LOG("Sending frame with bad stop bit")

        // Clear sticky flag
        clear_fe = 1;
        @(posedge clk); @(posedge clk);
        clear_fe = 0;

        send_byte_bad_stop(8'h55, BP_38400);

        // Wait for false frame reception + possible echo to fully complete
        #(BP_38400 * 25);
        wait(dut.rx.state === 2'd0);   // RX back to IDLE
        wait(dut.tx.tx_busy === 1'b0); // TX done echoing false frame
        #(BP_38400 * 5);

        `MCP_ASSERT("Frame error detected", frame_error_seen === 1'b1)

        // Verify recovery with valid frame
        `MCP_LOG("Recovery test: sending valid 0xBE")

        fork
            send_byte(8'hBE, BP_38400);
            capture_tx(BP_38400);
        join
        `MCP_ASSERT_EQ("Recovery echo 0xBE", tx_captured, 8'hBE)

        `MCP_GROUP_END("G6: Frame error")

        // ============================================================
        // Done
        // ============================================================
        #5000;
        `MCP_FINISH
        $finish;
    end

    // Watchdog timeout
    initial begin
        #80_000_000;  // 80 ms
        `MCP_ERROR("Simulation timeout at 80ms")
        `MCP_FINISH
        $finish;
    end

endmodule
