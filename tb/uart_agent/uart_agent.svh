//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_agent.svh
//  Desc    : UART agent:
//              sqr/drv  : stimulus into the DUT receiver (uart_rxd)
//              tx_mon   : decodes the DUT transmitter     (uart_txd)
//              rx_mon   : decodes what is sent into the DUT (uart_rxd)
//=============================================================================
typedef uvm_sequencer #(uart_seq_item) uart_sequencer;

class uart_agent extends uvm_agent;

  `uvm_component_utils(uart_agent)

  uart_cfg       cfg;
  uart_sequencer sqr;
  uart_driver    drv;
  uart_monitor   tx_mon;
  uart_monitor   rx_mon;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(uart_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("NOCFG", "uart_cfg not found")
    uvm_config_db #(uart_cfg)::set(this, "*", "cfg", cfg);

    tx_mon = uart_monitor::type_id::create("tx_mon", this);
    rx_mon = uart_monitor::type_id::create("rx_mon", this);
    tx_mon.dir = UART_DIR_TX;
    rx_mon.dir = UART_DIR_RX;

    if (cfg.is_active == UVM_ACTIVE) begin
      sqr = uart_sequencer::type_id::create("sqr", this);
      drv = uart_driver::type_id::create("drv", this);
    end
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    if (cfg.is_active == UVM_ACTIVE)
      drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction

endclass : uart_agent
