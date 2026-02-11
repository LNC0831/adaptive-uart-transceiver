# Clock - 50 MHz
create_clock -period 20.000 -name sys_clk [get_ports clk]

# Reset - Active low pushbutton (BTN0 on PYNQ-Z2 = D19)
set_property PACKAGE_PIN D19 [get_ports rst_n]
set_property IOSTANDARD LVCMOS33 [get_ports rst_n]

# Clock pin
set_property PACKAGE_PIN H16 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]

# UART RX/TX via PMODA header
set_property PACKAGE_PIN Y18 [get_ports uart_rxd]
set_property IOSTANDARD LVCMOS33 [get_ports uart_rxd]

set_property PACKAGE_PIN Y19 [get_ports uart_txd]
set_property IOSTANDARD LVCMOS33 [get_ports uart_txd]

# LEDs (PYNQ-Z2 LED0-LED3)
set_property PACKAGE_PIN R14 [get_ports led_locked]
set_property IOSTANDARD LVCMOS33 [get_ports led_locked]

set_property PACKAGE_PIN P14 [get_ports led_rx_active]
set_property IOSTANDARD LVCMOS33 [get_ports led_rx_active]

set_property PACKAGE_PIN N16 [get_ports led_tx_active]
set_property IOSTANDARD LVCMOS33 [get_ports led_tx_active]

set_property PACKAGE_PIN M14 [get_ports led_frame_err]
set_property IOSTANDARD LVCMOS33 [get_ports led_frame_err]

# Input delay constraints (UART RX is asynchronous)
set_input_delay -clock sys_clk -max 10.0 [get_ports uart_rxd]
set_input_delay -clock sys_clk -min 0.0  [get_ports uart_rxd]

# Output delay for UART TX (asynchronous receiver, relaxed constraint)
set_output_delay -clock sys_clk -max 2.0 [get_ports uart_txd]
set_output_delay -clock sys_clk -min 0.0 [get_ports uart_txd]

# LEDs are pure indicators - no timing requirement (false path)
set_false_path -to [get_ports {led_locked led_rx_active led_tx_active led_frame_err}]
