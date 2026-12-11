//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_monitor.svh
//  Desc    : Passive serial-line decoder. One instance watches uart_txd
//            (DUT transmitter), a second watches uart_rxd (stimulus into
//            the DUT receiver). Each bit is sampled in the middle of its
//            bit period; parity and stop bits are checked.
//            The frame is published at the middle of the (first) stop bit.
//=============================================================================
class uart_monitor extends uvm_monitor;

  `uvm_component_utils(uart_monitor)

  virtual uart_if                    vif;
  uart_cfg                           cfg;
  uart_dir_e                         dir = UART_DIR_TX;
  uvm_analysis_port #(uart_seq_item) ap;

  int unsigned num_frames, num_perr, num_ferr;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(uart_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("NOCFG", "uart_cfg not found")
    vif = cfg.vif;
  endfunction

  function bit is_tx();
    return dir == UART_DIR_TX;
  endfunction

  function bit line();
    return is_tx() ? vif.mon_cb.txd : vif.mon_cb.rxd;
  endfunction

  int unsigned m_bp;   // bit period (clocks) of the frame being decoded

  // advance n clocks and take a sample (pulse visible in the waveform)
  task sample_after(int unsigned n, output bit v);
    repeat (n) @(vif.mon_cb);
    v = line();
    vif.set_sample(is_tx(), 1'b1);
    @(vif.mon_cb);
    vif.set_sample(is_tx(), 1'b0);
  endtask

  // From one mid-bit sample (+1 clock) to the next: move to the bit
  // boundary, label the bit (waveform), then sample in its middle.
  task next_bit(string name, output bit v);
    repeat (m_bp/2 - 1) @(vif.mon_cb);
    vif.set_field(is_tx(), name);
    sample_after(m_bp/2, v);
  endtask

  virtual task run_phase(uvm_phase phase);
    @(posedge vif.rst_n);
    forever monitor_frame();
  endtask

  virtual task monitor_frame();
    uart_seq_item t;
    bit           b;
    bit [7:0]     d;

    // wait for idle (mark) and then for the start-bit falling edge
    do @(vif.mon_cb); while (line() !== 1'b1);
    do @(vif.mon_cb); while (line() !== 1'b0);

    m_bp = cfg.bit_period();
    t    = uart_seq_item::type_id::create(is_tx() ? "uart_tx_item" : "uart_rx_item");
    t.dir        = dir;
    t.data_bits  = cfg.data_bits;
    t.start_time = $realtime;

    // middle of the start bit (we are already 1 clock into it)
    vif.set_field(is_tx(), "START");
    sample_after(m_bp/2 - 1, b);
    if (b !== 1'b0) begin
      if (is_tx()) `uvm_error("UART_MON", "DUT TX line glitched low (false start bit)")
      else         `uvm_info ("UART_MON", "RX line: glitch / false start bit ignored", UVM_MEDIUM)
      vif.set_field(is_tx(), "IDLE");
      return;
    end

    // data bits, LSB first
    d = '0;
    for (int i = 0; i < cfg.data_bits; i++) begin
      next_bit($sformatf("D%0d", i), b);
      d[i] = b;
    end
    t.data = d;

    // parity
    if (cfg.parity_en) begin
      next_bit("PARITY", b);
      t.parity_bit = b;
      t.parity_err = (b != ((^d) ^ cfg.parity_odd));
    end

    // stop bit (publish here, in the middle of the stop bit)
    next_bit("STOP", b);
    t.frame_err = (b !== 1'b1);

    num_frames++;
    if (t.parity_err) num_perr++;
    if (t.frame_err)  num_ferr++;
    vif.note_char(is_tx(), d);
    `uvm_info("UART_MON", {"Captured ", t.convert2string()}, UVM_MEDIUM)
    ap.write(t);

    // 2nd stop bit (only checked on the DUT transmitter)
    if (cfg.stop_bits == 2 && !t.frame_err) begin
      next_bit("STOP2", b);
      if (is_tx() && b !== 1'b1)
        `uvm_error("UART_MON", "DUT TX: second stop bit is not 1")
    end
    vif.set_field(is_tx(), "IDLE");
  endtask

  virtual function void report_phase(uvm_phase phase);
    `uvm_info("UART_MON", $sformatf("[%s line] %0d frames, %0d parity errors, %0d framing errors",
              is_tx() ? "TX" : "RX", num_frames, num_perr, num_ferr), UVM_LOW)
  endfunction

endclass : uart_monitor
