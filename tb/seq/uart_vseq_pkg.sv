//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_vseq_pkg.sv
//  Desc    : Virtual sequence package.
//=============================================================================
package uart_vseq_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import apb_pkg::*;
  import uart_pkg::*;
  import uart_reg_pkg::*;
  import uart_env_pkg::*;

  `include "uart_base_vseq.svh"
  `include "uart_vseq_lib.svh"
endpackage : uart_vseq_pkg
