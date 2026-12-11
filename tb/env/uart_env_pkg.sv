//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_env_pkg.sv
//  Desc    : Environment package.
//=============================================================================
package uart_env_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import apb_pkg::*;
  import uart_pkg::*;
  import uart_reg_pkg::*;

  `include "uart_env_cfg.svh"
  `include "uart_scoreboard.svh"
  `include "uart_coverage.svh"
  `include "uart_virtual_sequencer.svh"
  `include "uart_env.svh"
endpackage : uart_env_pkg
