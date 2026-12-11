vlib work
vmap work work

vlog -sv ../sbox.sv
vlog -sv ../sub_bytes.sv
vlog -sv ../shift_rows.sv
vlog -sv ../mix_column.sv
vlog -sv ../mix_columns.sv
vlog -sv ../add_round_key.sv
vlog -sv ../pipe_reg.sv
vlog -sv ../valid_delay.sv
vlog -sv ../aes_round.sv
vlog -sv ../aes_last_round.sv
vlog -sv ../round_key_regs.sv
vlog -sv ../key_schedule.sv
vlog -sv ../aes_cipher.sv
vlog -sv ../aes_core.sv
vlog -sv ../tb_aes_core.sv

vsim -voptargs=+acc work.tb_aes_core

add wave -radix binary  /tb_aes_core/clk
add wave -radix binary  /tb_aes_core/rst
add wave -radix binary  /tb_aes_core/key_load
add wave -radix binary  /tb_aes_core/key_ready

add wave -radix binary  /tb_aes_core/i_valid
add wave -radix hex     /tb_aes_core/i_data

add wave -radix binary  /tb_aes_core/o_valid
add wave -radix hex     /tb_aes_core/o_data


add wave -radix hex     /tb_aes_core/dut/u_cipher/st

add wave -radix binary   /tb_aes_core/dut/u_key_schedule/running
add wave -radix unsigned /tb_aes_core/dut/u_key_schedule/i
add wave -radix hex      /tb_aes_core/dut/u_key_schedule/new_word
add wave -radix binary   /tb_aes_core/dut/u_key_schedule/mem_we
add wave -radix unsigned /tb_aes_core/dut/u_key_schedule/mem_waddr
add wave -radix hex      /tb_aes_core/dut/u_key_schedule/mem_wdata

run -all
wave zoom full
