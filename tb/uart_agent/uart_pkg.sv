//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_pkg.sv
//  Desc    : UART serial UVM agent package.
//=============================================================================
package uart_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  `include "uart_cfg.svh"
  `include "uart_seq_item.svh"
  `include "uart_driver.svh"
  `include "uart_monitor.svh"
  `include "uart_agent.svh"
  `include "uart_seq_lib.svh"
endpackage : uart_pkg
