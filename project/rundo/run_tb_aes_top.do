set RTL        ".."
set GEN        "../out_dir_regs"
set TOP_TB     "tb_aes_top"

set FILES [list \
    $RTL/sbox.sv \
    $RTL/sub_bytes.sv \
    $RTL/shift_rows.sv \
    $RTL/mix_column.sv \
    $RTL/mix_columns.sv \
    $RTL/add_round_key.sv \
    $RTL/pipe_reg.sv \
    $RTL/valid_delay.sv \
    $RTL/aes_round.sv \
    $RTL/aes_last_round.sv \
    $RTL/round_key_regs.sv \
    $RTL/key_schedule.sv \
    $RTL/aes_cipher.sv \
    $RTL/aes_core.sv \
    $RTL/ram.sv \
    $RTL/fifo_fwft.sv \
    $GEN/aes_regs_pkg.sv \
    $RTL/avalon_mm_intf.sv \
    $GEN/aes_regs.sv \
    $RTL/aes_regs_wrapper.sv \
    $RTL/aes_ctrl.sv \
    $RTL/aes_top.sv \
    $RTL/tb_aes_top.sv ]

set missing 0
foreach f $FILES {
    if {![file exists $f]} {
        echo "MISSING FILE: $f"
        incr missing
    }
}

if {$missing > 0} {
    echo "-------------------------------------------------------------"
    echo "$missing file(s) not found. Fix the paths at the top of run_tb_aes_top.do"
    echo "-------------------------------------------------------------"
} else {

    foreach d {memfile.dat expected.dat} {
        if {![file exists $d]} {
            if {[file exists ../$d]} {
                file copy ../$d $d
                echo "$d copied from .."
            } else {
                echo "MISSING DATA FILE: $d (run gen_memfile.py)"
            }
        }
    }

    catch {quit -sim}
    if {[file exists work]} {
        vdel -lib work -all
    }
    vlib work
    vmap work work

    set failed [list]
    foreach f $FILES {
        if {[catch {vlog -sv -work work $f} res]} {
            lappend failed $f
        }
    }

    if {[llength $failed] > 0} {
        echo "============================================================="
        echo "COMPILE FAILED in [llength $failed] file(s):"
        foreach f $failed {
            echo "    $f"
        }
        echo "Fix them (the first error of each file is the real one) and run again."
        echo "============================================================="
    } else {


    vsim -novopt -t ps work.$TOP_TB

    add wave -divider TB
    add wave -noupdate /$TOP_TB/clk
    add wave -noupdate /$TOP_TB/rst_n
    add wave -noupdate -radix unsigned /$TOP_TB/cyc

    add wave -divider AVALON
    catch {add wave -noupdate -radix hexadecimal /$TOP_TB/avs/*}

    add wave -divider CONTROL
    add wave -noupdate -radix unsigned /$TOP_TB/dut/ctrl_inst/state
    add wave -noupdate /$TOP_TB/dut/soft_reset
    add wave -noupdate /$TOP_TB/dut/rst_core
    add wave -noupdate /$TOP_TB/dut/cmd_key_load
    add wave -noupdate /$TOP_TB/dut/cmd_start
    add wave -noupdate /$TOP_TB/dut/ready
    add wave -noupdate /$TOP_TB/dut/busy
    add wave -noupdate /$TOP_TB/dut/done

    add wave -divider KEY_SCHEDULE
    add wave -noupdate /$TOP_TB/dut/key_load
    add wave -noupdate /$TOP_TB/dut/key_ready

    add wave -divider RAM
    add wave -noupdate /$TOP_TB/dut/data_in_wr
    add wave -noupdate /$TOP_TB/dut/ram_wren
    add wave -noupdate -radix unsigned /$TOP_TB/dut/ram_waddr
    add wave -noupdate -radix unsigned /$TOP_TB/dut/ram_raddr
    add wave -noupdate -radix hexadecimal /$TOP_TB/dut/ram_q

    add wave -divider CORE
    add wave -noupdate /$TOP_TB/dut/core_valid
    add wave -noupdate /$TOP_TB/dut/cipher_valid
    add wave -noupdate -radix hexadecimal /$TOP_TB/dut/cipher_data

    add wave -divider FIFO
    add wave -noupdate /$TOP_TB/dut/fifo_empty
    add wave -noupdate /$TOP_TB/dut/fifo_full
    add wave -noupdate /$TOP_TB/dut/data_out_rd
    add wave -noupdate /$TOP_TB/dut/fifo_rd_en
    add wave -noupdate -radix hexadecimal /$TOP_TB/dut/fifo_data

    add wave -divider ERRORS
    add wave -noupdate /$TOP_TB/dut/err_start_busy
    add wave -noupdate /$TOP_TB/dut/err_key_not_loaded
    add wave -noupdate /$TOP_TB/dut/err_write_busy
    add wave -noupdate /$TOP_TB/dut/err_empty_fifo
    add wave -noupdate /$TOP_TB/dut/err_fifo_overflow

    run -all
    wave zoom full
    echo "Done. Send the whole console text or the file 'transcript' from this folder."
    }
}
