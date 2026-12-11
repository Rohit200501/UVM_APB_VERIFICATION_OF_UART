//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_base_vseq.svh
//  Desc    : Base virtual sequence with "firmware-like" helper tasks that
//            drive the DUT through the register model (RAL front door).
//=============================================================================
class uart_base_vseq extends uvm_sequence;

  `uvm_object_utils(uart_base_vseq)
  `uvm_declare_p_sequencer(uart_virtual_sequencer)

  uart_reg_block rm;
  uart_cfg       ucfg;
  uart_env_cfg   ecfg;

  // ISR / IER bit masks
  localparam bit [5:0] IRQ_TXE   = 6'b000001;
  localparam bit [5:0] IRQ_RXNE  = 6'b000010;
  localparam bit [5:0] IRQ_PERR  = 6'b000100;
  localparam bit [5:0] IRQ_FERR  = 6'b001000;
  localparam bit [5:0] IRQ_OVR   = 6'b010000;
  localparam bit [5:0] IRQ_TXOVF = 6'b100000;

  function new(string name = "uart_base_vseq");
    super.new(name);
  endfunction

  // Must be called at the start of every body()
  task init();
    rm   = p_sequencer.regmodel;
    ecfg = p_sequencer.cfg;
    ucfg = ecfg.ucfg;
  endtask

  //--------------------------------------------------------------------------
  // Timing helpers
  //--------------------------------------------------------------------------
  task wait_clks(int unsigned n);
    repeat (n) @(posedge p_sequencer.uart_vif.clk);
  endtask

  task wait_bits(int unsigned nbits);
    wait_clks(nbits * ucfg.bit_period());
  endtask

  //--------------------------------------------------------------------------
  // Register access helpers
  //--------------------------------------------------------------------------
  task wr(uvm_reg r, uvm_reg_data_t v);
    uvm_status_e st;
    r.write(st, v, UVM_FRONTDOOR, .parent(this));
    if (st != UVM_IS_OK)
      `uvm_error("VSEQ", $sformatf("write %s = 0x%0h returned %s", r.get_name(), v, st.name()))
  endtask

  task rd(uvm_reg r, output uvm_reg_data_t v);
    uvm_status_e st;
    r.read(st, v, UVM_FRONTDOOR, .parent(this));
    if (st != UVM_IS_OK)
      `uvm_error("VSEQ", $sformatf("read %s returned %s", r.get_name(), st.name()))
  endtask

  //--------------------------------------------------------------------------
  // Configuration helpers
  //--------------------------------------------------------------------------
  function void set_format(int unsigned data_bits, bit parity_en, bit parity_odd,
                           int unsigned stop_bits, int unsigned baud_div);
    ucfg.data_bits  = data_bits;
    ucfg.parity_en  = parity_en;
    ucfg.parity_odd = parity_odd;
    ucfg.stop_bits  = stop_bits;
    ucfg.baud_div   = baud_div;
  endfunction

  task configure_dut(bit tx_en = 1, bit rx_en = 1, bit loopback = 0);
    wr(rm.BAUD, ucfg.baud_div);
    wr(rm.CTRL, ucfg.ctrl_value(tx_en, rx_en, loopback));
    `uvm_info("VSEQ", $sformatf("DUT configured: %s  TX=%0d RX=%0d%s",
              ucfg.convert2string(), tx_en, rx_en, loopback ? "  [LOOPBACK]" : ""), UVM_LOW)
  endtask

  //--------------------------------------------------------------------------
  // Transmit helpers (CPU -> TXDATA)
  //--------------------------------------------------------------------------
  task tx_byte(bit [7:0] b);
    uvm_reg_data_t st;
    forever begin
      rd(rm.STATUS, st);
      if (!st[1]) break;                       // TX FIFO not full
      wait_bits(1);
    end
    wr(rm.TXDATA, b);
  endtask

  task tx_string(string s);
    `uvm_info("VSEQ", $sformatf("CPU writes \"%s\" to TXDATA", s), UVM_LOW)
    foreach (s[i]) tx_byte(s[i]);
  endtask

  task wait_tx_idle(int unsigned max_bits = 4000);
    uvm_reg_data_t st;
    int unsigned waited = 0;
    forever begin
      rd(rm.STATUS, st);
      if (st[6]) break;                        // FIFO empty and shifter idle
      wait_clks(ucfg.bit_period() / 2);
      waited++;
      if (waited > 2 * max_bits) begin
        `uvm_error("VSEQ", "timeout waiting for the transmitter to go idle")
        break;
      end
    end
  endtask

  //--------------------------------------------------------------------------
  // Receive helpers (RXDATA -> CPU)
  //--------------------------------------------------------------------------
  task rx_bytes(int unsigned n, output bit [7:0] q[$], input int unsigned timeout_bits = 0);
    uvm_reg_data_t st, d;
    int unsigned   polls = 0;
    int unsigned   limit;
    q.delete();
    limit = 2 * ((timeout_bits != 0) ? timeout_bits : (n + 4) * 14);
    while (q.size() < n) begin
      rd(rm.STATUS, st);
      if (!st[2]) begin                        // RX FIFO not empty
        rd(rm.RXDATA, d);
        q.push_back(d[7:0]);
      end else begin
        wait_clks(ucfg.bit_period() / 2);
        polls++;
        if (polls > limit) begin
          `uvm_error("VSEQ", $sformatf("timeout: received %0d of %0d bytes", q.size(), n))
          break;
        end
      end
    end
  endtask

  function string q2s(bit [7:0] q[$]);
    string s = "";
    foreach (q[i]) s = {s, string'(q[i])};
    return s;
  endfunction

  //--------------------------------------------------------------------------
  // Serial-side helpers (UART agent -> DUT RX pin)
  //--------------------------------------------------------------------------
  task uart_send_string(string s, int unsigned idle_bits = 1);
    uart_string_seq seq = uart_string_seq::type_id::create("uart_string_seq");
    seq.str       = s;
    seq.idle_bits = idle_bits;
    seq.start(p_sequencer.uart_sqr, this);
  endtask

  task uart_send_char(bit [7:0] c, bit parity_err = 0, bit frame_err = 0);
    uart_char_seq seq = uart_char_seq::type_id::create("uart_char_seq");
    seq.ch         = c;
    seq.parity_err = parity_err;
    seq.frame_err  = frame_err;
    seq.start(p_sequencer.uart_sqr, this);
  endtask

  task uart_send_glitch();
    uart_char_seq seq = uart_char_seq::type_id::create("uart_glitch_seq");
    seq.glitch = 1;
    seq.start(p_sequencer.uart_sqr, this);
  endtask

  task uart_send_random(int unsigned n, bit allow_errs = 0);
    uart_random_seq seq = uart_random_seq::type_id::create("uart_random_seq");
    seq.num_chars  = n;
    seq.allow_errs = allow_errs;
    seq.start(p_sequencer.uart_sqr, this);
  endtask

  //--------------------------------------------------------------------------
  // Interrupt helpers
  //--------------------------------------------------------------------------
  task check_isr(bit [5:0] mask, bit [5:0] expected, string what);
    uvm_reg_data_t v;
    rd(rm.ISR, v);
    if ((v[5:0] & mask) !== (expected & mask))
      `uvm_error("ISR", $sformatf("%s: ISR=0x%02h, expected bits %06b under mask %06b",
                                  what, v[5:0], expected, mask))
    else
      `uvm_info("ISR", $sformatf("%s: ISR=0x%02h as expected", what, v[5:0]), UVM_LOW)
  endtask

  task clear_isr(bit [5:0] bits);
    wr(rm.ISR, bits);
  endtask

  task wait_irq(bit level, int unsigned timeout_clks, string what);
    int unsigned n = 0;
    while (p_sequencer.uart_vif.irq !== level) begin
      @(posedge p_sequencer.uart_vif.clk);
      n++;
      if (n > timeout_clks) begin
        `uvm_error("IRQ", $sformatf("%s: irq did not go %0d within %0d clocks", what, level, timeout_clks))
        return;
      end
    end
    `uvm_info("IRQ", $sformatf("%s: irq = %0d after %0d clocks", what, level, n), UVM_LOW)
  endtask

  task expect_irq(bit level, string what);
    if (p_sequencer.uart_vif.irq !== level)
      `uvm_error("IRQ", $sformatf("%s: irq = %0d, expected %0d", what, p_sequencer.uart_vif.irq, level))
    else
      `uvm_info("IRQ", $sformatf("%s: irq = %0d as expected", what, level), UVM_LOW)
  endtask

  //--------------------------------------------------------------------------
  function bit [7:0] rand_byte();
    return 8'($urandom_range(0, 255));
  endfunction

  virtual task body();
    init();
  endtask

endclass : uart_base_vseq
