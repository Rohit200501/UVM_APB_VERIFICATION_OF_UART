//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_env_cfg.svh
//  Desc    : Environment configuration (holds the agent configs).
//=============================================================================
class uart_env_cfg extends uvm_object;

  apb_agent_cfg apb_cfg;
  uart_cfg      ucfg;

  bit           has_scoreboard     = 1;
  bit           has_coverage       = 1;
  bit           check_empty_at_end = 1;   // all expected bytes consumed?
  int unsigned  fifo_depth         = 16;
  string        message            = "Rohit RVCE";

  `uvm_object_utils(uart_env_cfg)

  function new(string name = "uart_env_cfg");
    super.new(name);
  endfunction

endclass : uart_env_cfg
