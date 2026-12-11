// ---------------------------------------------------------------------------
// File list (paths relative to the project root). UVM itself is added by the
// Makefile from $(UVM_HOME). Order matters: packages before their users.
// ---------------------------------------------------------------------------

// include directories
+incdir+tb/interfaces
+incdir+tb/assertions
+incdir+tb/apb_agent
+incdir+tb/uart_agent
+incdir+tb/ral
+incdir+tb/env
+incdir+tb/seq
+incdir+tb/tests

// ---- RTL (DUT) ----
rtl/apb_uart_pkg.sv
rtl/sync_fifo.sv
rtl/uart_baud_gen.sv
rtl/uart_tx.sv
rtl/uart_rx.sv
rtl/apb_uart_regs.sv
rtl/apb_uart.sv

// ---- Interfaces & assertions ----
tb/interfaces/apb_if.sv
tb/interfaces/uart_if.sv
tb/assertions/apb_uart_sva.sv

// ---- UVM packages ----
tb/apb_agent/apb_pkg.sv
tb/uart_agent/uart_pkg.sv
tb/ral/uart_reg_pkg.sv
tb/env/uart_env_pkg.sv
tb/seq/uart_vseq_pkg.sv
tb/tests/uart_test_pkg.sv

// ---- Top ----
tb/top/tb_top.sv
