//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_scoreboard.svh
//  Desc    : Transaction-level reference model + checker.
//
//   TX path : APB write TXDATA ---> expected queue ---> compare with frames
//             decoded on uart_txd (data, parity, stop bit).
//   RX path : frames driven on uart_rxd ---> RX FIFO model (16 deep,
//             overrun drops) ---> compare with APB reads of RXDATA.
//   Loopback: TXDATA writes feed the RX FIFO model directly.
//   APB     : PSLVERR expected for unmapped / misaligned / RO-write /
//             WO-read accesses; ID must read "RVCE".
//=============================================================================
`uvm_analysis_imp_decl(_apb)
`uvm_analysis_imp_decl(_uart_tx)
`uvm_analysis_imp_decl(_uart_rx)

class uart_scoreboard extends uvm_scoreboard;

  `uvm_component_utils(uart_scoreboard)

  uvm_analysis_imp_apb     #(apb_seq_item,  uart_scoreboard) apb_imp;
  uvm_analysis_imp_uart_tx #(uart_seq_item, uart_scoreboard) tx_imp;
  uvm_analysis_imp_uart_rx #(uart_seq_item, uart_scoreboard) rx_imp;

  uart_env_cfg cfg;

  // ---- reference model state (mirrors CTRL as seen on the bus) ----------
  bit          m_tx_en, m_rx_en, m_loopback;
  bit [1:0]    m_dlen = 2'b11;
  bit [7:0]    tx_exp_q[$];
  bit [7:0]    rx_exp_q[$];

  // ---- statistics ------------------------------------------------------------
  int unsigned tx_match, tx_mismatch, rx_match, rx_mismatch;
  int unsigned slverr_ok, slverr_bad, tx_overflows, rx_overruns;
  int unsigned id_checks;
  string       tx_text, rx_text;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    apb_imp = new("apb_imp", this);
    tx_imp  = new("tx_imp",  this);
    rx_imp  = new("rx_imp",  this);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(uart_env_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("NOCFG", "uart_env_cfg not found")
  endfunction

  function bit [7:0] mask();
    return 8'hFF >> (3 - m_dlen);
  endfunction

  static function string pchar(bit [7:0] c);
    return uart_seq_item::printable(c);
  endfunction

  //--------------------------------------------------------------------------
  // Expected PSLVERR: 0 = OKAY, 1 = SLVERR, 2 = depends on FIFO state
  //--------------------------------------------------------------------------
  function int expected_slverr(apb_seq_item t);
    bit wr = (t.dir == APB_WRITE);
    if (t.addr[1:0] != 2'b00) return 1;
    case (t.addr)
      12'h000:                    return wr ? 2 : 1;   // TXDATA (WO, full->err)
      12'h004, 12'h008,
      12'h024, 12'h028:           return wr ? 1 : 0;   // read-only registers
      12'h00C, 12'h010, 12'h014,
      12'h018, 12'h01C, 12'h020:  return 0;            // read-write registers
      default:                    return 1;            // unmapped
    endcase
  endfunction

  //--------------------------------------------------------------------------
  // APB side
  //--------------------------------------------------------------------------
  virtual function void write_apb(apb_seq_item t);
    int exp = expected_slverr(t);

    // 1) response check
    if (exp != 2) begin
      if (t.slverr != exp[0]) begin
        slverr_bad++;
        `uvm_error("SB_APB", $sformatf("PSLVERR mismatch: expected %0d for %s",
                                        exp, t.convert2string()))
      end else if (t.slverr) begin
        slverr_ok++;
      end
    end
    if (t.slverr) begin
      if (t.addr == 12'h000 && t.dir == APB_WRITE) begin
        tx_overflows++;
        `uvm_info("SB_APB", $sformatf("TXDATA write of %s rejected (TX FIFO full)",
                                      pchar(t.data[7:0])), UVM_MEDIUM)
      end
      return;
    end

    // 2) mirror CTRL
    if (t.dir == APB_WRITE && t.addr == 12'h00C) begin
      if (t.strb[0]) begin
        m_tx_en    = t.data[0];
        m_rx_en    = t.data[1];
        m_loopback = t.data[5];
      end
      if (t.strb[1]) m_dlen = t.data[9:8];
    end

    // 3) FIFO flushes
    if (t.dir == APB_WRITE && t.addr == 12'h01C && t.strb[0]) begin
      if (t.data[0]) begin
        if (tx_exp_q.size()) `uvm_info("SB_APB", $sformatf("TX flush: %0d bytes discarded", tx_exp_q.size()), UVM_MEDIUM)
        tx_exp_q.delete();
      end
      if (t.data[1]) begin
        if (rx_exp_q.size()) `uvm_info("SB_APB", $sformatf("RX flush: %0d bytes discarded", rx_exp_q.size()), UVM_MEDIUM)
        rx_exp_q.delete();
      end
    end

    // 4) TXDATA write -> expected on TX line (or RX FIFO in loopback)
    if (t.dir == APB_WRITE && t.addr == 12'h000 && t.strb[0]) begin
      bit [7:0] b = t.data[7:0] & mask();
      if (m_loopback) begin
        if (m_rx_en) rx_exp_q.push_back(b);
      end else begin
        tx_exp_q.push_back(b);
      end
    end

    // 5) RXDATA read -> compare with RX FIFO model
    if (t.dir == APB_READ && t.addr == 12'h004) begin
      if (rx_exp_q.size() == 0) begin
        if (t.data != 0)
          `uvm_error("SB_RX", $sformatf("RXDATA returned 0x%02h but the model FIFO is empty",
                                        t.data[7:0]))
      end else begin
        bit [7:0] e = rx_exp_q.pop_front();
        if (t.data[7:0] === e && t.data[31:8] == 0) begin
          rx_match++;
          rx_text = {rx_text, string'(e)};
          `uvm_info("SB_RX", $sformatf("MATCH  RXDATA %s (0x%02h)", pchar(e), e), UVM_MEDIUM)
        end else begin
          rx_mismatch++;
          `uvm_error("SB_RX", $sformatf("MISMATCH RXDATA: got 0x%08h, expected %s (0x%02h)",
                                        t.data, pchar(e), e))
        end
      end
    end

    // 6) ID register must read "RVCE"
    if (t.dir == APB_READ && t.addr == 12'h024) begin
      id_checks++;
      if (t.data !== 32'h5256_4345)
        `uvm_error("SB_ID", $sformatf("ID = 0x%08h, expected 0x52564345 (\"RVCE\")", t.data))
    end
  endfunction

  //--------------------------------------------------------------------------
  // DUT transmitter (uart_txd)
  //--------------------------------------------------------------------------
  virtual function void write_uart_tx(uart_seq_item t);
    if (t.parity_err)
      `uvm_error("SB_TX", $sformatf("DUT transmitted a frame with a WRONG parity bit: %s",
                                    t.convert2string()))
    if (t.frame_err)
      `uvm_error("SB_TX", $sformatf("DUT transmitted a frame with a bad STOP bit: %s",
                                    t.convert2string()))
    if (tx_exp_q.size() == 0) begin
      tx_mismatch++;
      `uvm_error("SB_TX", $sformatf("Unexpected frame on TX line: %s", t.convert2string()))
      return;
    end
    begin
      bit [7:0] e = tx_exp_q.pop_front();
      if (t.data === e) begin
        tx_match++;
        tx_text = {tx_text, string'(e)};
        `uvm_info("SB_TX", $sformatf("MATCH  TX line %s (0x%02h)", pchar(e), e), UVM_MEDIUM)
      end else begin
        tx_mismatch++;
        `uvm_error("SB_TX", $sformatf("MISMATCH TX line: got %s (0x%02h), expected %s (0x%02h)",
                                      pchar(t.data), t.data, pchar(e), e))
      end
    end
  endfunction

  //--------------------------------------------------------------------------
  // Stimulus into the DUT receiver (uart_rxd)
  //--------------------------------------------------------------------------
  virtual function void write_uart_rx(uart_seq_item t);
    if (!m_rx_en || m_loopback) return;          // DUT is not listening
    if (rx_exp_q.size() >= cfg.fifo_depth) begin
      rx_overruns++;
      `uvm_info("SB_RX", $sformatf("RX FIFO full -> %s dropped (overrun expected)",
                                   pchar(t.data)), UVM_MEDIUM)
      return;
    end
    rx_exp_q.push_back(t.data & mask());
  endfunction

  //--------------------------------------------------------------------------
  virtual function void check_phase(uvm_phase phase);
    if (cfg.check_empty_at_end) begin
      if (tx_exp_q.size())
        `uvm_error("SB_END", $sformatf("%0d byte(s) written to TXDATA never appeared on the TX line",
                                       tx_exp_q.size()))
      if (rx_exp_q.size())
        `uvm_error("SB_END", $sformatf("%0d byte(s) received by the DUT were never read from RXDATA",
                                       rx_exp_q.size()))
    end
  endfunction

  virtual function void report_phase(uvm_phase phase);
    string s;
    s = {s, "\n  ------------------- SCOREBOARD SUMMARY -------------------"};
    s = {s, $sformatf("\n  TX path (APB -> uart_txd)  : %0d match, %0d mismatch", tx_match, tx_mismatch)};
    s = {s, $sformatf("\n  RX path (uart_rxd -> APB)  : %0d match, %0d mismatch", rx_match, rx_mismatch)};
    s = {s, $sformatf("\n  PSLVERR responses checked  : %0d ok, %0d wrong", slverr_ok, slverr_bad)};
    s = {s, $sformatf("\n  TX FIFO overflow attempts  : %0d", tx_overflows)};
    s = {s, $sformatf("\n  RX overruns (model)        : %0d", rx_overruns)};
    s = {s, $sformatf("\n  ID register checks (RVCE)  : %0d", id_checks)};
    if (tx_text.len()) s = {s, $sformatf("\n  Text seen on TX line       : \"%s\"", sanitize(tx_text))};
    if (rx_text.len()) s = {s, $sformatf("\n  Text read back from RXDATA : \"%s\"", sanitize(rx_text))};
    s = {s, "\n  ----------------------------------------------------------"};
    `uvm_info("SB", s, UVM_NONE)
  endfunction

  // keep log output printable / bounded
  static function string sanitize(string in);
    string o;
    int n = (in.len() > 64) ? 64 : in.len();
    for (int i = 0; i < n; i++) begin
      byte c = in[i];
      o = {o, (c >= 8'h20 && c <= 8'h7E) ? string'(c) : "."};
    end
    if (in.len() > 64) o = {o, "..."};
    return o;
  endfunction

endclass : uart_scoreboard
