//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_cfg.svh
//  Desc    : UART agent configuration / frame format. The same object is
//            used by the virtual sequences to program the DUT, so the
//            agent and the DUT always agree on the line settings.
//=============================================================================
class uart_cfg extends uvm_object;

  uvm_active_passive_enum is_active = UVM_ACTIVE;
  virtual uart_if         vif;

  // Line settings
  rand int unsigned baud_div;      // BAUD.DIV : bit = 16*(div+1) clocks
  rand int unsigned data_bits;     // 5..8
  rand bit          parity_en;
  rand bit          parity_odd;
  rand int unsigned stop_bits;     // 1 or 2

  constraint c_legal {
    baud_div  inside {[1:40]};
    data_bits inside {[5:8]};
    stop_bits inside {[1:2]};
  }

  `uvm_object_utils(uart_cfg)

  function new(string name = "uart_cfg");
    super.new(name);
    baud_div   = 26;   // 115200 Bd @ 50 MHz
    data_bits  = 8;
    parity_en  = 0;
    parity_odd = 0;
    stop_bits  = 1;
  endfunction

  function int unsigned bit_period();          // in clock cycles
    return 16 * (baud_div + 1);
  endfunction

  function bit [7:0] data_mask();
    return 8'hFF >> (8 - data_bits);
  endfunction

  // Value for the CTRL register (tx_en/rx_en/loopback supplied by caller)
  function bit [31:0] ctrl_value(bit tx_en, bit rx_en, bit loopback = 0);
    bit [31:0] v = '0;
    v[0]   = tx_en;
    v[1]   = rx_en;
    v[2]   = parity_en;
    v[3]   = parity_odd;
    v[4]   = (stop_bits == 2);
    v[5]   = loopback;
    v[9:8] = 2'(data_bits - 5);
    return v;
  endfunction

  function string format_str();          // e.g. "8N1", "7E2", "5O1"
    string p = !parity_en ? "N" : (parity_odd ? "O" : "E");
    return $sformatf("%0d%s%0d", data_bits, p, stop_bits);
  endfunction

  virtual function string convert2string();
    return $sformatf("%s, BAUD.DIV=%0d (bit=%0d clk, %0d Bd @ 50 MHz)",
                     format_str(), baud_div, bit_period(), 50_000_000 / bit_period());
  endfunction

  virtual function void do_copy(uvm_object rhs);
    uart_cfg c;
    super.do_copy(rhs);
    if (!$cast(c, rhs)) `uvm_fatal("CAST", "uart_cfg::do_copy")
    baud_div   = c.baud_div;
    data_bits  = c.data_bits;
    parity_en  = c.parity_en;
    parity_odd = c.parity_odd;
    stop_bits  = c.stop_bits;
  endfunction

endclass : uart_cfg
