//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_base_test.svh
//  Desc    : Base test: builds the configuration objects and the env,
//            runs the virtual sequence returned by create_vseq(), and
//            prints a PASS/FAIL banner from the UVM report server.
//=============================================================================
class uart_base_test extends uvm_test;

  `uvm_component_utils(uart_base_test)

  uart_env     env;
  uart_env_cfg cfg;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  //--------------------------------------------------------------------------
  virtual function void build_phase(uvm_phase phase);
    virtual apb_if  apb_vif;
    virtual uart_if uart_vif;
    super.build_phase(phase);

    if (!uvm_config_db #(virtual apb_if)::get(this, "", "apb_vif", apb_vif))
      `uvm_fatal("NOVIF", "virtual apb_if 'apb_vif' not found in config_db")
    if (!uvm_config_db #(virtual uart_if)::get(this, "", "uart_vif", uart_vif))
      `uvm_fatal("NOVIF", "virtual uart_if 'uart_vif' not found in config_db")

    cfg              = uart_env_cfg ::type_id::create("cfg");
    cfg.apb_cfg      = apb_agent_cfg::type_id::create("apb_cfg");
    cfg.ucfg         = uart_cfg     ::type_id::create("ucfg");
    cfg.apb_cfg.vif  = apb_vif;
    cfg.ucfg.vif     = uart_vif;
    void'($value$plusargs("MSG=%s", cfg.message));         // +MSG=<text> override
    configure_test(cfg);                                   // test-specific knobs

    uvm_config_db #(uart_env_cfg)::set(this, "env", "cfg", cfg);
    env = uart_env::type_id::create("env", this);

    uvm_root::get().set_timeout(200ms, 1);

    // Reading a volatile field's mirror (done by check-on-read for STATUS,
    // RXDATA, ISR) is expected here - silence the informational warning.
    uvm_root::get().set_report_id_action("UVM/FLD/GET_MIRRORED_VAL/VOL", UVM_NO_ACTION);
  endfunction

  // Hook for derived tests
  virtual function void configure_test(uart_env_cfg c);
  endfunction

  // Hook for derived tests: which virtual sequence to run
  virtual function uart_base_vseq create_vseq();
    return rohit_rvce_vseq::type_id::create("vseq");
  endfunction

  //--------------------------------------------------------------------------
  virtual function void end_of_elaboration_phase(uvm_phase phase);
    print_banner();
    if (uvm_report_enabled(UVM_HIGH, UVM_INFO, "TOPO"))
      uvm_root::get().print_topology();
  endfunction

  function void print_banner();
    string s;
    s = {s, "\n  ###################################################################"};
    s = {s, "\n  #                                                                 #"};
    s = {s, "\n  #     UVM-Based Verification of an APB Peripheral with UART       #"};
    s = {s, "\n  #                 Simulator : Verilator + UVM 2020                #"};
    s = {s, "\n  #                                                                 #"};
    s = {s, "\n  #        Designed & Verified by :  R o h i t   ,   R V C E        #"};
    s = {s, "\n  #                                                                 #"};
    s = {s, "\n  ###################################################################"};
    s = {s, $sformatf("\n  TEST : %s", get_type_name())};
    `uvm_info("BANNER", s, UVM_NONE)
  endfunction

  //--------------------------------------------------------------------------
  virtual task run_phase(uvm_phase phase);
    uart_base_vseq vseq;
    phase.raise_objection(this, "test sequence running");
    phase.get_objection().set_drain_time(this, 5us);

    // let reset complete
    @(posedge cfg.ucfg.vif.rst_n);
    repeat (5) @(posedge cfg.ucfg.vif.clk);

    vseq = create_vseq();
    `uvm_info("TEST", $sformatf("Starting virtual sequence %s", vseq.get_type_name()), UVM_LOW)
    vseq.start(env.vsqr);

    repeat (200) @(posedge cfg.ucfg.vif.clk);
    phase.drop_objection(this, "test sequence done");
  endtask

  //--------------------------------------------------------------------------
  virtual function void report_phase(uvm_phase phase);
    uvm_report_server svr = uvm_report_server::get_server();
    int n_err   = svr.get_severity_count(UVM_ERROR);
    int n_fatal = svr.get_severity_count(UVM_FATAL);
    string s;
    if (n_err == 0 && n_fatal == 0) begin
      s = {s, "\n  *****************************************************"};
      s = {s, $sformatf("\n  ***  TEST PASSED : %-32s ***", get_type_name())};
      s = {s, "\n  ***  APB-UART UVM Verification  |  Rohit, RVCE    ***"};
      s = {s, "\n  *****************************************************"};
    end else begin
      s = {s, "\n  *****************************************************"};
      s = {s, $sformatf("\n  ***  TEST FAILED : %-32s ***", get_type_name())};
      s = {s, $sformatf("\n  ***  UVM_ERROR = %-4d  UVM_FATAL = %-4d             ***", n_err, n_fatal)};
      s = {s, "\n  *****************************************************"};
    end
    `uvm_info("RESULT", s, UVM_NONE)
  endfunction

endclass : uart_base_test
