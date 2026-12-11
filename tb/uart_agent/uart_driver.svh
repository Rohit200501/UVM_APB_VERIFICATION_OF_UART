//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_driver.svh
//  Desc    : Drives serial frames onto the DUT receive pin (uart_rxd).
//            Bit timing is clock-accurate: every bit is bit_period() clocks.
//            Supports parity / framing error injection.
//=============================================================================
class uart_driver extends uvm_driver #(uart_seq_item);

  `uvm_component_utils(uart_driver)

  virtual uart_if vif;
  uart_cfg        cfg;
  int unsigned    num_frames;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(uart_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("NOCFG", "uart_cfg not found")
    vif = cfg.vif;
  endfunction

  virtual task run_phase(uvm_phase phase);
    vif.drv_cb.rxd <= 1'b1;                       // idle = mark
    @(posedge vif.rst_n);
    forever begin
      seq_item_port.get_next_item(req);
      drive_frame(req);
      seq_item_port.item_done();
    end
  endtask

  // hold the line at 'level' for one bit period
  task drive_bit(bit level, string field);
    vif.drv_cb.rxd <= level;
    vif.set_field(0, field);
    repeat (cfg.bit_period()) @(vif.drv_cb);
  endtask

  virtual task drive_frame(uart_seq_item t);
    bit parity;
    bit [7:0] d = t.data & cfg.data_mask();

    // idle time before the frame
    vif.set_field(0, "IDLE");
    repeat (t.idle_bits * cfg.bit_period()) @(vif.drv_cb);

    if (t.inject_glitch) begin                 // 1/4-bit low pulse: must be rejected
      `uvm_info("UART_DRV", "Driving a 1/4-bit glitch on the RX line", UVM_MEDIUM)
      vif.drv_cb.rxd <= 1'b0;
      vif.set_field(0, "GLITCH");
      repeat (cfg.bit_period() / 4) @(vif.drv_cb);
      vif.drv_cb.rxd <= 1'b1;
      vif.set_field(0, "IDLE");
      repeat (2 * cfg.bit_period()) @(vif.drv_cb);
      return;
    end

    `uvm_info("UART_DRV", $sformatf("Driving %s on RX line (%s)",
              uart_seq_item::printable(d), cfg.format_str()), UVM_MEDIUM)

    drive_bit(1'b0, "START");
    for (int i = 0; i < cfg.data_bits; i++)
      drive_bit(d[i], $sformatf("D%0d", i));
    if (cfg.parity_en) begin
      parity = (^d) ^ cfg.parity_odd ^ t.inject_parity_err;
      drive_bit(parity, "PARITY");
    end
    drive_bit(t.inject_frame_err ? 1'b0 : 1'b1, "STOP");
    if (cfg.stop_bits == 2) drive_bit(1'b1, "STOP2");

    vif.drv_cb.rxd <= 1'b1;
    vif.set_field(0, "IDLE");
    num_frames++;
  endtask

  virtual function void report_phase(uvm_phase phase);
    `uvm_info("UART_DRV", $sformatf("Driven %0d frames into DUT RX", num_frames), UVM_LOW)
  endfunction

endclass : uart_driver
