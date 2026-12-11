//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_seq_item.svh
//  Desc    : One UART character frame.
//=============================================================================
typedef enum bit { UART_DIR_TX = 1'b1,   // DUT -> line (uart_txd)
                   UART_DIR_RX = 1'b0 }  // line -> DUT (uart_rxd)
        uart_dir_e;

class uart_seq_item extends uvm_sequence_item;

  // Stimulus
  rand bit [7:0]    data;
  rand bit          inject_parity_err;   // flip the parity bit
  rand bit          inject_frame_err;    // drive stop bit as 0
  rand bit          inject_glitch;       // short low pulse only (no frame)
  rand int unsigned idle_bits;           // idle bit-times before the start bit

  // Observed (filled by the monitor)
  uart_dir_e        dir;
  bit               parity_bit;
  bit               parity_err;
  bit               frame_err;
  int unsigned      data_bits;
  realtime          start_time;

  constraint c_no_err { soft inject_parity_err == 0; soft inject_frame_err == 0;
                        soft inject_glitch == 0; }
  constraint c_idle   { idle_bits inside {[0:3]}; soft idle_bits == 1; }

  `uvm_object_utils(uart_seq_item)

  function new(string name = "uart_seq_item");
    super.new(name);
  endfunction

  virtual function void do_copy(uvm_object rhs);
    uart_seq_item t;
    super.do_copy(rhs);
    if (!$cast(t, rhs)) `uvm_fatal("CAST", "uart_seq_item::do_copy")
    data              = t.data;
    inject_parity_err = t.inject_parity_err;
    inject_frame_err  = t.inject_frame_err;
    inject_glitch     = t.inject_glitch;
    idle_bits         = t.idle_bits;
    dir               = t.dir;
    parity_bit        = t.parity_bit;
    parity_err        = t.parity_err;
    frame_err         = t.frame_err;
    data_bits         = t.data_bits;
    start_time        = t.start_time;
  endfunction

  virtual function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    uart_seq_item t;
    if (!$cast(t, rhs)) return 0;
    return super.do_compare(rhs, comparer) && data == t.data;
  endfunction

  static function string printable(bit [7:0] c);
    if (c >= 8'h20 && c <= 8'h7E) return $sformatf("'%c'", c);
    return "'.'";
  endfunction

  virtual function string convert2string();
    return $sformatf("%s data=0x%02h %s perr=%0d ferr=%0d%s%s",
                     dir == UART_DIR_TX ? "TX" : "RX", data, printable(data),
                     parity_err, frame_err,
                     inject_parity_err ? " [INJ-PERR]" : "",
                     inject_frame_err  ? " [INJ-FERR]" : "");
  endfunction

endclass : uart_seq_item
