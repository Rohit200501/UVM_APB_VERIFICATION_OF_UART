//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_virtual_sequencer.svh
//  Desc    : Virtual sequencer: gives virtual sequences access to both
//            agent sequencers, the register model and the configuration.
//=============================================================================
class uart_virtual_sequencer extends uvm_sequencer;

  `uvm_component_utils(uart_virtual_sequencer)

  apb_sequencer   apb_sqr;
  uart_sequencer  uart_sqr;
  uart_reg_block  regmodel;
  uart_env_cfg    cfg;
  virtual uart_if uart_vif;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

endclass : uart_virtual_sequencer
