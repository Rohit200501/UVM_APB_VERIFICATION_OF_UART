//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : apb_monitor.svh
//  Desc    : Passive APB4 monitor. Publishes every completed transfer on
//            its analysis port (scoreboard, coverage, register predictor)
//            and updates the ASCII waveform helpers in apb_if.
//=============================================================================
class apb_monitor extends uvm_monitor;

  `uvm_component_utils(apb_monitor)

  virtual apb_if                    vif;
  apb_agent_cfg                     cfg;
  uvm_analysis_port #(apb_seq_item) ap;

  int unsigned num_wr, num_rd, num_err;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(apb_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("NOCFG", "apb_agent_cfg not found")
    vif = cfg.vif;
  endfunction

  virtual task run_phase(uvm_phase phase);
    int unsigned waits;
    @(posedge vif.PRESETn);
    forever begin
      @(vif.mon_cb);
      if (vif.mon_cb.PSEL && vif.mon_cb.PENABLE) begin
        if (vif.mon_cb.PREADY !== 1'b1) begin
          waits++;
        end else begin
          apb_seq_item t = apb_seq_item::type_id::create("apb_mon_item");
          t.dir         = vif.mon_cb.PWRITE ? APB_WRITE : APB_READ;
          t.addr        = vif.mon_cb.PADDR;
          t.data        = vif.mon_cb.PWRITE ? vif.mon_cb.PWDATA : vif.mon_cb.PRDATA;
          t.strb        = vif.mon_cb.PSTRB;
          t.slverr      = vif.mon_cb.PSLVERR;
          t.wait_cycles = waits;
          waits = 0;
          update_counters(t);
          update_waveform(t);
          `uvm_info("APB_MON", t.convert2string(), UVM_HIGH)
          ap.write(t);
        end
      end
    end
  endtask

  function void update_counters(apb_seq_item t);
    if (t.dir == APB_WRITE) num_wr++; else num_rd++;
    if (t.slverr) num_err++;
    vif.txn_count = vif.txn_count + 1;
  endfunction

  // Mirror the character stream into the interface for ASCII waveforms
  function void update_waveform(apb_seq_item t);
    if (t.slverr) return;
    if (t.dir == APB_WRITE && t.addr == 12'h000 && t.strb[0])
      vif.note_tx_write(t.data[7:0]);
    else if (t.dir == APB_READ && t.addr == 12'h004 && t.data[7:0] != 8'h00)
      vif.note_rx_read(t.data[7:0]);
  endfunction

  virtual function void report_phase(uvm_phase phase);
    `uvm_info("APB_MON", $sformatf("Observed %0d writes, %0d reads, %0d PSLVERR responses",
                                    num_wr, num_rd, num_err), UVM_LOW)
  endfunction

endclass : apb_monitor
