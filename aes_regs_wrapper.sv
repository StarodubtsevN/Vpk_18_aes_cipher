// ============================================================================
// aes_regs_wrapper.sv  --  обёртка над регистровым блоком aes_regs (PeakRDL)
//
// Переводит структуры hwif_in / hwif_out в обычные сигналы, чтобы остальной
// проект не зависел от имён PeakRDL. Шина Avalon-MM подключена к aes_regs.
//
// Слова: o_key       = {KEY3, KEY2, KEY1, KEY0}
//        o_data_in   = значение DATA_IN (128 бит)
//        i_data_out  -> DATA_OUT (128 бит, слово FIFO)
// ============================================================================
module aes_regs_wrapper #(
    parameter [31:0] VERSION_VAL = 32'h0002_0000
) (
    input  logic          clk,
    input  logic          rst,

    avalon_mm_intf.agent  s_avalon,

    // из регистров
    output logic          o_soft_reset,
    output logic          o_cmd_key_load,
    output logic          o_cmd_start,
    output logic [127:0]  o_key,
    output logic          o_key_wr,
    output logic [127:0]  o_data_in,
    output logic          o_data_in_wr,
    output logic          o_data_out_rd,

    // в регистры: статус
    input  logic          i_ready,
    input  logic          i_busy,
    input  logic          i_done,
    input  logic          i_fifo_empty,
    input  logic          i_full,

    // в регистры: ошибки (импульсы)
    input  logic          i_err_start_busy,
    input  logic          i_err_key_not_loaded,
    input  logic          i_err_write_busy,
    input  logic          i_err_empty_fifo,
    input  logic          i_err_fifo_overflow,

    // в регистры: данные
    input  logic [127:0]  i_data_out
);

    aes_regs_pkg::aes_regs__in_t  hwif_in;
    aes_regs_pkg::aes_regs__out_t hwif_out;

    logic err_any;

    aes_regs regs_inst (
        .clk      (clk),
        .rst      (rst),
        .avalon   (s_avalon),
        .hwif_in  (hwif_in),
        .hwif_out (hwif_out)
    );

    // ------------------------------------------------------------------------
    // Из регистров
    // ------------------------------------------------------------------------
    assign o_soft_reset   = hwif_out.SOFT_RESET.RST.value;
    assign o_cmd_key_load = hwif_out.CONTROL.KEY_LOAD.value;
    assign o_cmd_start    = hwif_out.CONTROL.START.value;

    assign o_key = {hwif_out.KEY3.VALUE.value,
                    hwif_out.KEY2.VALUE.value,
                    hwif_out.KEY1.VALUE.value,
                    hwif_out.KEY0.VALUE.value};

    assign o_key_wr = hwif_out.KEY0.VALUE.swmod | hwif_out.KEY1.VALUE.swmod |
                      hwif_out.KEY2.VALUE.swmod | hwif_out.KEY3.VALUE.swmod;

    assign o_data_in     = hwif_out.DATA_IN.VALUE.value;
    assign o_data_in_wr  = hwif_out.DATA_IN.VALUE.swmod;
    assign o_data_out_rd = hwif_out.DATA_OUT.VALUE.swacc;

    // ------------------------------------------------------------------------
    // В регистры
    // ------------------------------------------------------------------------
    assign err_any = hwif_out.ERROR.START_WHILE_BUSY.value |
                     hwif_out.ERROR.KEY_NOT_LOADED.value   |
                     hwif_out.ERROR.WRITE_WHILE_BUSY.value |
                     hwif_out.ERROR.EMPTY_FIFO.value       |
                     hwif_out.ERROR.FIFO_OVERFLOW.value;

    assign hwif_in.VERSION.VALUE.next     = VERSION_VAL;

    assign hwif_in.STATUS.READY.next      = i_ready;
    assign hwif_in.STATUS.BUSY.next       = i_busy;
    assign hwif_in.STATUS.DONE.next       = i_done;
    assign hwif_in.STATUS.ERR_ANY.next    = err_any;
    assign hwif_in.STATUS.FIFO_EMPTY.next = i_fifo_empty;
    assign hwif_in.STATUS.FULL.next       = i_full;

    assign hwif_in.ERROR.START_WHILE_BUSY.next = 1'b1;
    assign hwif_in.ERROR.START_WHILE_BUSY.we   = i_err_start_busy;
    assign hwif_in.ERROR.KEY_NOT_LOADED.next   = 1'b1;
    assign hwif_in.ERROR.KEY_NOT_LOADED.we     = i_err_key_not_loaded;
    assign hwif_in.ERROR.WRITE_WHILE_BUSY.next = 1'b1;
    assign hwif_in.ERROR.WRITE_WHILE_BUSY.we   = i_err_write_busy;
    assign hwif_in.ERROR.EMPTY_FIFO.next       = 1'b1;
    assign hwif_in.ERROR.EMPTY_FIFO.we         = i_err_empty_fifo;
    assign hwif_in.ERROR.FIFO_OVERFLOW.next    = 1'b1;
    assign hwif_in.ERROR.FIFO_OVERFLOW.we      = i_err_fifo_overflow;

    assign hwif_in.DATA_OUT.VALUE.next    = i_data_out;

endmodule
