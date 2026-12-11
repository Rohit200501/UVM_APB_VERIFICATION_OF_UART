//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : apb_driver.svh
//  Desc    : APB4 master driver.
//            IDLE -> SETUP (PSEL=1, PENABLE=0) -> ACCESS (PENABLE=1, wait
//            for PREADY) -> back to IDLE or straight into the next SETUP.
//            Read data / PSLVERR are written back into the request item so
//            the register-layer adapter can pick them up.
//=============================================================================
class apb_driver extends uvm_driver #(apb_seq_item);

  `uvm_component_utils(apb_driver)

  virtual apb_if vif;
  apb_agent_cfg  cfg;
  int unsigned   num_xfers;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(apb_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("NOCFG", "apb_agent_cfg not found")
    vif = cfg.vif;
  endfunction

  virtual task run_phase(uvm_phase phase);
    drive_idle();
    @(posedge vif.PRESETn);
    @(vif.drv_cb);
    forever begin
      seq_item_port.get_next_item(req);
      drive_xfer(req);
      seq_item_port.item_done();
    end
  endtask

  // Bus idle values
  virtual task drive_idle();
    vif.drv_cb.PSEL    <= 1'b0;
    vif.drv_cb.PENABLE <= 1'b0;
    vif.drv_cb.PWRITE  <= 1'b0;
    vif.drv_cb.PADDR   <= '0;
    vif.drv_cb.PWDATA  <= '0;
    vif.drv_cb.PSTRB   <= '0;
  endtask

  virtual task drive_xfer(apb_seq_item t);
    // optional idle cycles between transfers
    if (t.idle_cycles > 0) begin
      drive_idle();
      repeat (t.idle_cycles) @(vif.drv_cb);
    end

    // ---- SETUP phase -------------------------------------------------------
    vif.drv_cb.PSEL    <= 1'b1;
    vif.drv_cb.PENABLE <= 1'b0;
    vif.drv_cb.PADDR   <= t.addr;
    vif.drv_cb.PWRITE  <= (t.dir == APB_WRITE);
    vif.drv_cb.PWDATA  <= (t.dir == APB_WRITE) ? t.data : 32'h0;
    vif.drv_cb.PSTRB   <= (t.dir == APB_WRITE) ? t.strb : 4'h0;
    @(vif.drv_cb);

    // ---- ACCESS phase ------------------------------------------------------
    vif.drv_cb.PENABLE <= 1'b1;
    @(vif.drv_cb);
    t.wait_cycles = 0;
    while (vif.drv_cb.PREADY !== 1'b1) begin
      t.wait_cycles++;
      @(vif.drv_cb);
    end

    // ---- capture response --------------------------------------------------
    if (t.dir == APB_READ) t.data = vif.drv_cb.PRDATA;
    t.slverr = vif.drv_cb.PSLVERR;
    num_xfers++;

    // ---- return to IDLE ----------------------------------------------------
    vif.drv_cb.PSEL    <= 1'b0;
    vif.drv_cb.PENABLE <= 1'b0;
    vif.drv_cb.PSTRB   <= 4'h0;

    `uvm_info("APB_DRV", t.convert2string(), UVM_HIGH)
  endtask

  virtual function void report_phase(uvm_phase phase);
    `uvm_info("APB_DRV", $sformatf("Driven %0d APB transfers", num_xfers), UVM_LOW)
  endfunction

endclass : apb_driver
