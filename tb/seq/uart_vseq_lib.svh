//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_vseq_lib.svh
//  Desc    : Virtual sequence library (one per test scenario).
//=============================================================================

//=============================================================================
// 1. "Rohit RVCE" full-duplex demo  (default test)
//    CPU sends "Rohit RVCE" out of the DUT while the UART agent sends
//    "Rohit RVCE" into the DUT; the CPU reads it back from RXDATA.
//=============================================================================
class rohit_rvce_vseq extends uart_base_vseq;
  `uvm_object_utils(rohit_rvce_vseq)
  function new(string name = "rohit_rvce_vseq");
    super.new(name);
  endfunction

  virtual task body();
    uvm_reg_data_t id, ver;
    bit [7:0]      rxq[$];
    string         msg, got;
    init();
    msg = ecfg.message;

    // Step 1 : identify the IP
    rd(rm.ID, id);
    rd(rm.VERSION, ver);
    `uvm_info("RVCE", $sformatf("ID register = 0x%08h -> \"%s\", VERSION = %0d.%0d",
              id, string'(id[31:0]), ver[31:16], ver[15:0]), UVM_LOW)

    // Step 2 : program 8N1 @ 115200 Bd and enable both directions
    configure_dut(1, 1, 0);

    // Step 3 : full duplex transfer
    fork
      tx_string(msg);                          // APB  -> uart_txd
      uart_send_string(msg);                   // uart_rxd -> DUT
      rx_bytes(msg.len(), rxq);                // RXDATA -> CPU
    join
    wait_tx_idle();

    // Step 4 : result
    got = q2s(rxq);
    if (got != msg)
      `uvm_error("RVCE", $sformatf("RX path returned \"%s\", expected \"%s\"", got, msg))
    else
      `uvm_info("RVCE", $sformatf("Full-duplex OK: transmitted and received \"%s\"", got), UVM_NONE)
  endtask
endclass : rohit_rvce_vseq

//=============================================================================
// 2. Register reset values (UVM built-in hw_reset sequence + directed)
//=============================================================================
class reg_reset_vseq extends uart_base_vseq;
  `uvm_object_utils(reg_reset_vseq)
  function new(string name = "reg_reset_vseq");
    super.new(name);
  endfunction

  virtual task body();
    uvm_reg_hw_reset_seq hw_seq;
    uvm_reg_data_t       v;
    init();

    // TXDATA is write-only: reading it is an error by design
    uvm_resource_db #(bit)::set({"REG::", rm.TXDATA.get_full_name()},
                                "NO_REG_HW_RESET_TEST", 1, this);

    `uvm_info("RESET", "Running uvm_reg_hw_reset_seq on the register model", UVM_LOW)
    hw_seq = uvm_reg_hw_reset_seq::type_id::create("hw_seq");
    hw_seq.model = rm;
    hw_seq.start(null, this);

    // Directed checks of the read-only/volatile registers
    rd(rm.STATUS, v);
    if (v[31:0] !== 32'h0000_0045) `uvm_error("RESET", $sformatf("STATUS = 0x%08h, expected 0x00000045", v))
    rd(rm.ISR, v);
    if (v[31:0] !== 32'h0000_0001) `uvm_error("RESET", $sformatf("ISR = 0x%08h, expected 0x00000001", v))
    rd(rm.RXDATA, v);
    if (v[31:0] !== 32'h0)         `uvm_error("RESET", $sformatf("RXDATA = 0x%08h, expected 0", v))
    rd(rm.ID, v);
    `uvm_info("RESET", $sformatf("ID = 0x%08h = \"%s\"", v, string'(v[31:0])), UVM_LOW)
    expect_irq(0, "after reset");
  endtask
endclass : reg_reset_vseq

//=============================================================================
// 3. Register access: bit-bash, patterns, PSTRB, illegal accesses
//=============================================================================
class reg_access_vseq extends uart_base_vseq;
  `uvm_object_utils(reg_access_vseq)
  function new(string name = "reg_access_vseq");
    super.new(name);
  endfunction

  virtual task body();
    uvm_reg_bit_bash_seq    bb_seq;
    apb_illegal_access_seq  ill_seq;
    apb_strobe_seq          strb_seq;
    uvm_status_e            st;
    bit [31:0]              patterns[$];
    init();

    // registers with side effects / read-only are excluded from bit-bash
    uvm_resource_db #(bit)::set({"REG::", rm.TXDATA.get_full_name()},   "NO_REG_BIT_BASH_TEST", 1, this);
    uvm_resource_db #(bit)::set({"REG::", rm.RXDATA.get_full_name()},   "NO_REG_BIT_BASH_TEST", 1, this);
    uvm_resource_db #(bit)::set({"REG::", rm.STATUS.get_full_name()},   "NO_REG_BIT_BASH_TEST", 1, this);
    uvm_resource_db #(bit)::set({"REG::", rm.ISR.get_full_name()},      "NO_REG_BIT_BASH_TEST", 1, this);
    uvm_resource_db #(bit)::set({"REG::", rm.FIFOCTRL.get_full_name()}, "NO_REG_BIT_BASH_TEST", 1, this);
    uvm_resource_db #(bit)::set({"REG::", rm.ID.get_full_name()},       "NO_REG_BIT_BASH_TEST", 1, this);
    uvm_resource_db #(bit)::set({"REG::", rm.VERSION.get_full_name()},  "NO_REG_BIT_BASH_TEST", 1, this);

    `uvm_info("REGS", "Running uvm_reg_bit_bash_seq on CTRL, BAUD, IER, SCRATCH", UVM_LOW)
    bb_seq = uvm_reg_bit_bash_seq::type_id::create("bb_seq");
    bb_seq.model = rm;
    bb_seq.start(null, this);

    // data patterns through SCRATCH, checked against the mirror
    patterns = '{32'h0000_0000, 32'hFFFF_FFFF, 32'hA5A5_A5A5, 32'h5A5A_5A5A,
                 32'h5256_4345 /* "RVCE" */, 32'h526F_6869 /* "Rohi" */};
    foreach (patterns[i]) begin
      wr(rm.SCRATCH, patterns[i]);
      rm.SCRATCH.mirror(st, UVM_CHECK, UVM_FRONTDOOR, .parent(this));
    end
    for (int b = 0; b < 32; b++) begin                 // walking one
      wr(rm.SCRATCH, 32'h1 << b);
      rm.SCRATCH.mirror(st, UVM_CHECK, UVM_FRONTDOOR, .parent(this));
    end

    // reserved bits of CTRL/IER/BAUD read back as zero
    wr(rm.CTRL, 32'hFFFF_FFFF);
    rm.CTRL.mirror(st, UVM_CHECK, UVM_FRONTDOOR, .parent(this));
    wr(rm.IER, 32'hFFFF_FFFF);
    rm.IER.mirror(st, UVM_CHECK, UVM_FRONTDOOR, .parent(this));
    wr(rm.BAUD, 32'hFFFF_FFFF);
    rm.BAUD.mirror(st, UVM_CHECK, UVM_FRONTDOOR, .parent(this));
    wr(rm.CTRL, 32'h0000_0300);
    wr(rm.IER,  32'h0);
    wr(rm.BAUD, 32'd26);

    // constant registers
    rm.ID.mirror(st, UVM_CHECK, UVM_FRONTDOOR, .parent(this));
    rm.VERSION.mirror(st, UVM_CHECK, UVM_FRONTDOOR, .parent(this));

    // byte strobes and illegal accesses (bus-level sequences)
    strb_seq = apb_strobe_seq::type_id::create("strb_seq");
    strb_seq.start(p_sequencer.apb_sqr, this);
    ill_seq  = apb_illegal_access_seq::type_id::create("ill_seq");
    ill_seq.start(p_sequencer.apb_sqr, this);
  endtask
endclass : reg_access_vseq

//=============================================================================
// 4. Internal loopback
//=============================================================================
class loopback_vseq extends uart_base_vseq;
  `uvm_object_utils(loopback_vseq)
  int unsigned num_random = 24;
  function new(string name = "loopback_vseq");
    super.new(name);
  endfunction

  virtual task body();
    bit [7:0] rxq[$];
    string    msg, got;
    init();
    msg = ecfg.message;
    set_format(8, 0, 0, 1, 7);
    configure_dut(1, 1, 1);

    fork
      tx_string(msg);
      rx_bytes(msg.len(), rxq);
    join
    got = q2s(rxq);
    if (got != msg) `uvm_error("LOOP", $sformatf("loopback returned \"%s\"", got))
    else            `uvm_info("LOOP", $sformatf("Loopback returned \"%s\"", got), UVM_NONE)

    // random data through the loop (scoreboard checks every byte)
    fork
      repeat (num_random) tx_byte(rand_byte());
      rx_bytes(num_random, rxq);
    join
    wait_tx_idle();
    configure_dut(0, 0, 0);
  endtask
endclass : loopback_vseq

//=============================================================================
// 5. Frame format sweep: 5..8 data bits x none/even/odd x 1/2 stop bits
//=============================================================================
class format_sweep_vseq extends uart_base_vseq;
  `uvm_object_utils(format_sweep_vseq)
  int unsigned chars_per_cfg = 3;
  function new(string name = "format_sweep_vseq");
    super.new(name);
  endfunction

  virtual task body();
    bit [7:0] rxq[$];
    init();
    for (int db = 5; db <= 8; db++) begin
      for (int par = 0; par < 3; par++) begin            // 0:N 1:E 2:O
        for (int sb = 1; sb <= 2; sb++) begin
          set_format(db, par != 0, par == 2, sb, 2);
          configure_dut(1, 1, 0);
          fork
            repeat (chars_per_cfg) tx_byte(rand_byte());
            uart_send_random(chars_per_cfg);
            rx_bytes(chars_per_cfg, rxq);
          join
          wait_tx_idle();
        end
      end
    end
    set_format(8, 0, 0, 1, 26);
    configure_dut(1, 1, 0);
  endtask
endclass : format_sweep_vseq

//=============================================================================
// 6. Baud-rate sweep (fast ... 9600 Bd)
//=============================================================================
class baud_sweep_vseq extends uart_base_vseq;
  `uvm_object_utils(baud_sweep_vseq)
  function new(string name = "baud_sweep_vseq");
    super.new(name);
  endfunction

  virtual task body();
    int unsigned divs[$] = '{1, 3, 7, 12, 26, 53, 325};   // 325 -> 9600 Bd @ 50 MHz
    bit [7:0]    rxq[$];
    string       s;
    init();
    foreach (divs[i]) begin
      s = (divs[i] > 100) ? "OK" : "RVCE";
      set_format(8, 0, 0, 1, divs[i]);
      configure_dut(1, 1, 0);
      fork
        tx_string(s);
        uart_send_string(s, 0);                // back-to-back frames
        rx_bytes(s.len(), rxq);
      join
      wait_tx_idle();
      if (q2s(rxq) != s) `uvm_error("BAUD", $sformatf("DIV=%0d: got \"%s\"", divs[i], q2s(rxq)))
    end
    set_format(8, 0, 0, 1, 26);
  endtask
endclass : baud_sweep_vseq

//=============================================================================
// 7. Error injection: parity and framing errors -> ISR + irq
//=============================================================================
class error_inject_vseq extends uart_base_vseq;
  `uvm_object_utils(error_inject_vseq)
  function new(string name = "error_inject_vseq");
    super.new(name);
  endfunction

  virtual task body();
    bit [7:0] rxq[$];
    init();
    // even parity, fast baud
    set_format(8, 1, 0, 1, 7);
    configure_dut(1, 1, 0);
    wr(rm.IER, IRQ_PERR | IRQ_FERR | IRQ_OVR);
    expect_irq(0, "no error yet");

    // ---- parity error -----------------------------------------------------
    uart_send_char("P", 1, 0);
    wait_irq(1, 4 * ucfg.bit_period(), "parity error");
    check_isr(IRQ_PERR | IRQ_FERR, IRQ_PERR, "after parity error");
    rx_bytes(1, rxq);                          // byte is still delivered
    clear_isr(IRQ_PERR);
    wait_irq(0, 4, "PERR cleared (W1C)");
    check_isr(IRQ_PERR, 0, "after W1C");

    // ---- framing error ----------------------------------------------------
    uart_send_char("F", 0, 1);
    wait_irq(1, 4 * ucfg.bit_period(), "framing error");
    check_isr(IRQ_PERR | IRQ_FERR, IRQ_FERR, "after framing error");
    rx_bytes(1, rxq);
    clear_isr(IRQ_FERR);
    wait_irq(0, 4, "FERR cleared (W1C)");

    // ---- both errors in one frame ------------------------------------------
    uart_send_char("B", 1, 1);
    wait_irq(1, 4 * ucfg.bit_period(), "parity+framing error");
    check_isr(IRQ_PERR | IRQ_FERR, IRQ_PERR | IRQ_FERR, "after double error");
    rx_bytes(1, rxq);
    clear_isr(IRQ_PERR | IRQ_FERR);

    // ---- glitch on the RX line must be rejected (false-start detection) ----
    begin
      uvm_reg_data_t st;
      uart_send_glitch();
      rd(rm.STATUS, st);
      if (!st[2]) `uvm_error("GLITCH", "a 1/4-bit glitch was received as a character")
      else        `uvm_info("GLITCH", "1/4-bit glitch on RX rejected (RX FIFO still empty)", UVM_LOW)
      check_isr(IRQ_PERR | IRQ_FERR, 0, "after glitch");
    end

    // ---- clean frame: no new error ---------------------------------------
    uart_send_char("G");
    rx_bytes(1, rxq);
    check_isr(IRQ_PERR | IRQ_FERR, 0, "after a good frame");
    expect_irq(0, "after a good frame");

    // ---- odd parity -------------------------------------------------------
    set_format(7, 1, 1, 2, 7);
    configure_dut(1, 1, 0);
    uart_send_char("o", 1, 0);
    wait_irq(1, 4 * ucfg.bit_period(), "odd-parity error");
    check_isr(IRQ_PERR, IRQ_PERR, "after odd-parity error");
    rx_bytes(1, rxq);
    clear_isr(IRQ_PERR);

    // ---- a masked interrupt must not reach the pin ----------------------
    wr(rm.IER, 0);
    uart_send_char("m", 1, 0);
    wait_bits(2);
    check_isr(IRQ_PERR, IRQ_PERR, "masked parity error");
    expect_irq(0, "PERR masked by IER");
    wr(rm.IER, IRQ_PERR);
    wait_irq(1, 4, "PERR unmasked");
    rx_bytes(1, rxq);
    clear_isr(IRQ_PERR);
    wait_irq(0, 4, "PERR cleared");
    wr(rm.IER, 0);

    // ---- TX side also sends correct parity in every mode -----------------
    tx_string("RVCE");
    wait_tx_idle();
    set_format(8, 0, 0, 1, 26);
  endtask
endclass : error_inject_vseq

//=============================================================================
// 8. FIFO full / overflow / overrun / flush
//=============================================================================
class fifo_overflow_vseq extends uart_base_vseq;
  `uvm_object_utils(fifo_overflow_vseq)
  function new(string name = "fifo_overflow_vseq");
    super.new(name);
  endfunction

  virtual task body();
    uvm_reg_data_t v;
    uvm_status_e   st;
    bit [7:0]      rxq[$];
    string         fill = "Rohit RVCE 2026!";     // exactly 16 characters
    string         over = "Rohit RVCE overrun";   // 18 characters
    init();
    set_format(8, 0, 0, 1, 3);

    // ---- TX FIFO full + overflow --------------------------------------------
    configure_dut(0, 0, 0);                       // transmitter OFF: FIFO fills
    foreach (fill[i]) wr(rm.TXDATA, fill[i]);
    rd(rm.STATUS, v);
    if (!v[1] || v[12:8] != 16)
      `uvm_error("FIFO", $sformatf("TX FIFO should be full: STATUS=0x%08h", v))
    else
      `uvm_info("FIFO", "TX FIFO full (16/16) as expected", UVM_LOW)
    rm.TXDATA.write(st, "X", UVM_FRONTDOOR, .parent(this));   // 17th write
    if (st != UVM_NOT_OK) `uvm_error("FIFO", "write to full TX FIFO did not return PSLVERR")
    else                  `uvm_info("FIFO", "17th TXDATA write -> PSLVERR as expected", UVM_LOW)
    check_isr(IRQ_TXOVF, IRQ_TXOVF, "TX overflow");
    clear_isr(IRQ_TXOVF);
    configure_dut(1, 0, 0);                       // transmitter ON: drains
    wait_tx_idle();

    // ---- RX FIFO full + overrun ---------------------------------------------
    configure_dut(1, 1, 0);
    uart_send_string(over, 0);                    // 18 frames, nobody reads
    wait_bits(4);
    rd(rm.STATUS, v);
    if (!v[3] || v[20:16] != 16)
      `uvm_error("FIFO", $sformatf("RX FIFO should be full: STATUS=0x%08h", v))
    else
      `uvm_info("FIFO", "RX FIFO full (16/16) as expected", UVM_LOW)
    check_isr(IRQ_OVR, IRQ_OVR, "RX overrun");
    rx_bytes(16, rxq);
    if (q2s(rxq) != over.substr(0, 15))
      `uvm_error("FIFO", $sformatf("RX FIFO content \"%s\"", q2s(rxq)))
    else
      `uvm_info("FIFO", $sformatf("RX FIFO kept the first 16 bytes: \"%s\"", q2s(rxq)), UVM_LOW)
    clear_isr(IRQ_OVR);

    // ---- RX flush -------------------------------------------------------------
    uart_send_string("abc", 0);
    wait_bits(2);
    wr(rm.FIFOCTRL, 32'h0000_0102);               // RX flush, threshold 1
    rd(rm.STATUS, v);
    if (!v[2]) `uvm_error("FIFO", "RX FIFO not empty after flush")
    else       `uvm_info("FIFO", "RX FIFO flushed", UVM_LOW)

    // ---- TX flush -------------------------------------------------------------
    configure_dut(0, 1, 0);
    foreach (fill[i]) if (i < 5) wr(rm.TXDATA, fill[i]);
    wr(rm.FIFOCTRL, 32'h0000_0101);               // TX flush
    rd(rm.STATUS, v);
    if (!v[0]) `uvm_error("FIFO", "TX FIFO not empty after flush")
    else       `uvm_info("FIFO", "TX FIFO flushed", UVM_LOW)
    configure_dut(1, 1, 0);
    wait_bits(12);                                // nothing must be sent
    set_format(8, 0, 0, 1, 26);
  endtask
endclass : fifo_overflow_vseq

//=============================================================================
// 9. Interrupts: TXE, RXNE with threshold, masking
//=============================================================================
class interrupt_vseq extends uart_base_vseq;
  `uvm_object_utils(interrupt_vseq)
  function new(string name = "interrupt_vseq");
    super.new(name);
  endfunction

  virtual task body();
    bit [7:0] rxq[$];
    init();
    set_format(8, 0, 0, 1, 7);
    configure_dut(1, 1, 0);

    // ---- TXE: TX FIFO empty -------------------------------------------------
    expect_irq(0, "IER = 0");
    wr(rm.IER, IRQ_TXE);
    wait_irq(1, 4, "TXE enabled with empty TX FIFO");
    fork
      begin
        wr(rm.TXDATA, "I");
        wr(rm.TXDATA, "R");
        wr(rm.TXDATA, "Q");
      end
      wait_irq(0, 20, "TXE drops when the FIFO has data");
    join
    wait_irq(1, 4 * 11 * ucfg.bit_period(), "TXE rises when the FIFO drains");
    wait_tx_idle();
    wr(rm.IER, 0);
    wait_irq(0, 4, "IER cleared");

    // ---- RXNE with threshold = 3 -------------------------------------------
    wr(rm.FIFOCTRL, 32'h0000_0300);
    wr(rm.IER, IRQ_RXNE);
    uart_send_string("ab", 0);
    wait_bits(2);
    expect_irq(0, "RX level 2 < threshold 3");
    check_isr(IRQ_RXNE, 0, "RXNE below threshold");
    uart_send_char("c");
    wait_irq(1, 2 * ucfg.bit_period(), "RX level reached threshold 3");
    check_isr(IRQ_RXNE, IRQ_RXNE, "RXNE at threshold");
    rx_bytes(1, rxq);
    wait_irq(0, 4, "RX level 2 < threshold after one read");
    rx_bytes(2, rxq);
    wr(rm.FIFOCTRL, 32'h0000_0100);
    wr(rm.IER, 0);

    // ---- sticky TXOVF interrupt ------------------------------------------------
    configure_dut(0, 1, 0);
    wr(rm.IER, IRQ_TXOVF);
    repeat (16) wr(rm.TXDATA, rand_byte());
    begin
      uvm_status_e st;
      rm.TXDATA.write(st, 8'h21, UVM_FRONTDOOR, .parent(this));
    end
    wait_irq(1, 4, "TX overflow interrupt");
    clear_isr(IRQ_TXOVF);
    wait_irq(0, 4, "TXOVF cleared");
    configure_dut(1, 1, 0);
    wait_tx_idle();
    wr(rm.IER, 0);
    set_format(8, 0, 0, 1, 26);
  endtask
endclass : interrupt_vseq

//=============================================================================
// 10. Constrained-random: random formats, random traffic both directions
//=============================================================================
class random_vseq extends uart_base_vseq;
  `uvm_object_utils(random_vseq)
  int unsigned iterations = 8;
  function new(string name = "random_vseq");
    super.new(name);
  endfunction

  virtual task body();
    bit [7:0]    rxq[$];
    int unsigned n_tx, n_rx;
    init();
    for (int it = 0; it < iterations; it++) begin
      if (!ucfg.randomize() with { baud_div inside {[1:8]}; })
        `uvm_fatal("RAND", "uart_cfg randomize failed")
      n_tx = $urandom_range(1, 12);
      n_rx = $urandom_range(1, 12);
      `uvm_info("RAND", $sformatf("Iteration %0d: %s, %0d TX bytes, %0d RX bytes",
                                  it, ucfg.convert2string(), n_tx, n_rx), UVM_LOW)
      configure_dut(1, 1, 0);
      fork
        repeat (n_tx) tx_byte(rand_byte());
        uart_send_random(n_rx);
        rx_bytes(n_rx, rxq);
        repeat ($urandom_range(2, 6)) begin             // background register traffic
          uvm_reg_data_t v;
          wr(rm.SCRATCH, $urandom());
          rd(rm.SCRATCH, v);
          wait_clks($urandom_range(10, 200));
        end
      join
      wait_tx_idle();
    end
    // corner data values in both directions (0x00, 0xFF, 0x55, 0xAA)
    set_format(8, 0, 0, 1, 3);
    configure_dut(1, 1, 0);
    fork
      begin tx_byte(8'h00); tx_byte(8'hFF); tx_byte(8'h55); tx_byte(8'hAA); end
      begin
        uart_send_char(8'h00); uart_send_char(8'hFF);
        uart_send_char(8'h55); uart_send_char(8'hAA);
      end
      rx_bytes(4, rxq);
    join
    wait_tx_idle();
    if (rxq.size() != 4 || rxq[0] != 8'h00 || rxq[1] != 8'hFF || rxq[2] != 8'h55 || rxq[3] != 8'hAA)
      `uvm_error("RAND", "corner-value bytes not received correctly")

    set_format(8, 0, 0, 1, 26);
    configure_dut(1, 1, 0);
  endtask
endclass : random_vseq
