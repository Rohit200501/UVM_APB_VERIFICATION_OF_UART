//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : apb_agent_cfg.svh
//  Desc    : Configuration object for the APB agent.
//=============================================================================
class apb_agent_cfg extends uvm_object;

  uvm_active_passive_enum is_active    = UVM_ACTIVE;
  bit                     has_coverage = 1;
  virtual apb_if          vif;

  `uvm_object_utils(apb_agent_cfg)

  function new(string name = "apb_agent_cfg");
    super.new(name);
  endfunction

endclass : apb_agent_cfg
