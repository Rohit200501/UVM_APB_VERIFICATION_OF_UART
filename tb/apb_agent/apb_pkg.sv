//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : apb_pkg.sv
//  Desc    : APB4 UVM agent package.
//=============================================================================
package apb_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  `include "apb_seq_item.svh"
  `include "apb_agent_cfg.svh"
  `include "apb_driver.svh"
  `include "apb_monitor.svh"
  `include "apb_agent.svh"
  `include "apb_seq_lib.svh"
endpackage : apb_pkg
