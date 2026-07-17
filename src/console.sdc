create_clock -name I_clk -period 20 -waveform {0 10} [get_ports {I_clk}] -add
create_generated_clock -name clk -source [get_ports {I_clk}] -master_clock I_clk -multiply_by 40 -divide_by 50 [get_nets {clk}]
create_generated_clock -name fmclk -source [get_ports {I_clk}] -master_clock I_clk -multiply_by 120 -divide_by 50 [get_nets {fmclk}]
set_clock_groups -asynchronous
	-group [get_clocks {I_clk}] 
	-group [get_clocks {clk}]
	-group [get_clocks {fmclk}]
set_false_path -from [get_clocks {fmclk}] -through [get_pins {fm8/run_s1/Q}] -to [get_clocks {fmclk}]
