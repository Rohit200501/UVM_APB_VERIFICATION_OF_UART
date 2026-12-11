//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_test_pkg.sv
//  Desc    : Test package.
//=============================================================================
package uart_test_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import apb_pkg::*;
  import uart_pkg::*;
  import uart_reg_pkg::*;
  import uart_env_pkg::*;
  import uart_vseq_pkg::*;

  `include "uart_base_test.svh"
  `include "uart_tests.svh"
endpackage : uart_test_pkg
