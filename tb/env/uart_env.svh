//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_env.svh
//  Desc    : Top-level verification environment.
//
//   +---------------------------------------------------------------+
//   | uart_env                                                      |
//   |  vsqr (virtual sequencer) --+--> apb_agt.sqr --> apb_agt.drv  |
//   |                             +--> uart_agt.sqr --> uart_agt.drv |
//   |  regmodel (RAL) <-- predictor <--+                             |
//   |  scoreboard  <-------------------+-- apb_agt.mon               |
//   |  coverage    <-------------------+-- uart_agt.tx_mon / rx_mon  |
//   +---------------------------------------------------------------+
//=============================================================================
class uart_env extends uvm_env;

  `uvm_component_utils(uart_env)

  uart_env_cfg                       cfg;
  apb_agent                          apb_agt;
  uart_agent                         uart_agt;
  uart_scoreboard                    sb;
  uart_coverage                      cov;
  uart_virtual_sequencer             vsqr;

  uart_reg_block                     regmodel;
  reg2apb_adapter                    adapter;
  uvm_reg_predictor #(apb_seq_item)  predictor;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(uart_env_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("NOCFG", "uart_env_cfg not found")

    uvm_config_db #(apb_agent_cfg)::set(this, "apb_agt",  "cfg", cfg.apb_cfg);
    uvm_config_db #(uart_cfg)     ::set(this, "uart_agt", "cfg", cfg.ucfg);
    uvm_config_db #(uart_env_cfg) ::set(this, "sb",       "cfg", cfg);
    uvm_config_db #(uart_env_cfg) ::set(this, "cov",      "cfg", cfg);

    apb_agt  = apb_agent ::type_id::create("apb_agt",  this);
    uart_agt = uart_agent::type_id::create("uart_agt", this);
    vsqr     = uart_virtual_sequencer::type_id::create("vsqr", this);
    if (cfg.has_scoreboard) sb  = uart_scoreboard::type_id::create("sb",  this);
    if (cfg.has_coverage)   cov = uart_coverage  ::type_id::create("cov", this);

    // Register model
    regmodel = uart_reg_block::type_id::create("regmodel");
    regmodel.build();
    regmodel.reset();                       // mirror <- reset values
    adapter   = reg2apb_adapter::type_id::create("adapter");
    predictor = uvm_reg_predictor #(apb_seq_item)::type_id::create("predictor", this);
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    // RAL: front-door through the APB agent, explicit prediction
    regmodel.default_map.set_sequencer(apb_agt.sqr, adapter);
    regmodel.default_map.set_auto_predict(0);
    regmodel.default_map.set_check_on_read(1);
    predictor.map     = regmodel.default_map;
    predictor.adapter = adapter;
    apb_agt.mon.ap.connect(predictor.bus_in);

    // Scoreboard / coverage
    if (cfg.has_scoreboard) begin
      apb_agt.mon.ap.connect(sb.apb_imp);
      uart_agt.tx_mon.ap.connect(sb.tx_imp);
      uart_agt.rx_mon.ap.connect(sb.rx_imp);
    end
    if (cfg.has_coverage) begin
      apb_agt.mon.ap.connect(cov.apb_imp);
      uart_agt.tx_mon.ap.connect(cov.tx_imp);
      uart_agt.rx_mon.ap.connect(cov.rx_imp);
    end

    // Virtual sequencer handles
    vsqr.apb_sqr  = apb_agt.sqr;
    vsqr.uart_sqr = uart_agt.sqr;
    vsqr.regmodel = regmodel;
    vsqr.cfg      = cfg;
    vsqr.uart_vif = cfg.ucfg.vif;
  endfunction

endclass : uart_env
