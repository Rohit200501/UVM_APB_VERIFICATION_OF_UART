//=============================================================================
//  Project     : UVM-Based Verification of an APB Peripheral with UART
//  Author      : Rohit, RV College of Engineering (RVCE)
//  File        : tb_top.sv
//  Description : Testbench top module.
//                * 50 MHz PCLK, active-low PRESETn
//                * APB-UART DUT + SVA protocol checker (bind)
//                * Virtual interfaces published to the UVM config DB
//                * Waveform dump (VCD or FST, selected at build time)
//                * "Rohit RVCE" banner signal for the waveform
//
//  Run-time plusargs
//    +UVM_TESTNAME=<test>        test to run (default uart_rohit_rvce_test)
//    +WAVE=<file>                waveform file name
//    +NOWAVES                    disable waveform dumping
//=============================================================================
`timescale 1ns/1ps

module tb_top;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import uart_test_pkg::*;

  parameter int WAIT_STATES = 0;

  //--------------------------------------------------------------------------
  // Clock & reset
  //--------------------------------------------------------------------------
  logic PCLK    = 1'b0;
  logic PRESETn = 1'b0;

  always #10 PCLK = ~PCLK;               // 20 ns period -> 50 MHz

  initial begin
    PRESETn = 1'b0;
    repeat (10) @(posedge PCLK);
    PRESETn <= 1'b1;
  end

  //--------------------------------------------------------------------------
  // Waveform banner: set the radix of these signals to ASCII in the viewer
  //--------------------------------------------------------------------------
  logic [8*10-1:0] banner_name    = "Rohit RVCE";
  logic [8*24-1:0] banner_project = "APB-UART UVM Verilator  ";
  logic [8*32-1:0] test_name;

  //--------------------------------------------------------------------------
  // Interfaces
  //--------------------------------------------------------------------------
  apb_if  apb  (.PCLK (PCLK), .PRESETn (PRESETn));
  uart_if uart (.clk  (PCLK), .rst_n   (PRESETn));

  //--------------------------------------------------------------------------
  // DUT
  //--------------------------------------------------------------------------
  apb_uart #(
    .FIFO_DEPTH  (16),
    .WAIT_STATES (WAIT_STATES)
  ) dut (
    .PCLK     (PCLK),
    .PRESETn  (PRESETn),
    .PSEL     (apb.PSEL),
    .PENABLE  (apb.PENABLE),
    .PWRITE   (apb.PWRITE),
    .PADDR    (apb.PADDR),
    .PWDATA   (apb.PWDATA),
    .PSTRB    (apb.PSTRB),
    .PRDATA   (apb.PRDATA),
    .PREADY   (apb.PREADY),
    .PSLVERR  (apb.PSLVERR),
    .uart_txd (uart.txd),
    .uart_rxd (uart.rxd),
    .irq      (uart.irq)
  );

  //--------------------------------------------------------------------------
  // Assertions (bound into the DUT instance)
  //--------------------------------------------------------------------------
  bind apb_uart apb_uart_sva u_sva (
    .PCLK     (PCLK),
    .PRESETn  (PRESETn),
    .PSEL     (PSEL),
    .PENABLE  (PENABLE),
    .PWRITE   (PWRITE),
    .PADDR    (PADDR),
    .PWDATA   (PWDATA),
    .PSTRB    (PSTRB),
    .PRDATA   (PRDATA),
    .PREADY   (PREADY),
    .PSLVERR  (PSLVERR),
    .uart_txd (uart_txd),
    .uart_rxd (uart_rxd),
    .irq      (irq)
  );

  //--------------------------------------------------------------------------
  // UVM start-up
  //--------------------------------------------------------------------------
  initial begin
    string tn;
    if (!$value$plusargs("UVM_TESTNAME=%s", tn)) tn = "uart_rohit_rvce_test";
    test_name = '0;
    foreach (tn[i]) if (i < 32) test_name[8*(31-i) +: 8] = tn[i];

    uvm_config_db #(virtual apb_if )::set(null, "uvm_test_top", "apb_vif",  apb);
    uvm_config_db #(virtual uart_if)::set(null, "uvm_test_top", "uart_vif", uart);
    run_test("uart_rohit_rvce_test");
  end

  //--------------------------------------------------------------------------
  // Waveform dump
  //--------------------------------------------------------------------------
  initial begin
    string wave_file;
    if (!$test$plusargs("NOWAVES")) begin
      if (!$value$plusargs("WAVE=%s", wave_file)) wave_file = "waves.vcd";
      $display("[TB_TOP] Dumping waveform to %s", wave_file);
      $dumpfile(wave_file);
      $dumpvars(0, tb_top);
    end
  end

endmodule : tb_top
