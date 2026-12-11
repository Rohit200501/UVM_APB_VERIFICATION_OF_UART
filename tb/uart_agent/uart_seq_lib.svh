//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_seq_lib.svh
//  Desc    : Serial-side sequences (run on the UART agent sequencer).
//=============================================================================

// Send one character
class uart_char_seq extends uvm_sequence #(uart_seq_item);
  `uvm_object_utils(uart_char_seq)
  bit [7:0]    ch;
  bit          parity_err;
  bit          frame_err;
  bit          glitch;
  int unsigned idle_bits = 1;
  function new(string name = "uart_char_seq");
    super.new(name);
  endfunction
  virtual task body();
    req = uart_seq_item::type_id::create("req");
    start_item(req);
    if (!req.randomize() with { data == local::ch;
                                inject_parity_err == local::parity_err;
                                inject_frame_err  == local::frame_err;
                                inject_glitch     == local::glitch;
                                idle_bits == local::idle_bits; })
      `uvm_fatal("RAND", "uart_char_seq randomize failed")
    finish_item(req);
  endtask
endclass : uart_char_seq

// Send a string, one frame per character  (default: "Rohit RVCE")
class uart_string_seq extends uvm_sequence #(uart_seq_item);
  `uvm_object_utils(uart_string_seq)
  string       str       = "Rohit RVCE";
  int unsigned idle_bits = 1;
  function new(string name = "uart_string_seq");
    super.new(name);
  endfunction
  virtual task body();
    `uvm_info("UART_SEQ", $sformatf("Sending \"%s\" into the DUT RX pin", str), UVM_LOW)
    foreach (str[i]) begin
      req = uart_seq_item::type_id::create("req");
      start_item(req);
      if (!req.randomize() with { data == local::str[i];
                                  inject_parity_err == 0;
                                  inject_frame_err  == 0;
                                  inject_glitch     == 0;
                                  idle_bits == local::idle_bits; })
        `uvm_fatal("RAND", "uart_string_seq randomize failed")
      finish_item(req);
    end
  endtask
endclass : uart_string_seq

// N random characters (optionally with random error injection)
class uart_random_seq extends uvm_sequence #(uart_seq_item);
  `uvm_object_utils(uart_random_seq)
  int unsigned num_chars  = 16;
  bit          allow_errs = 0;
  function new(string name = "uart_random_seq");
    super.new(name);
  endfunction
  virtual task body();
    repeat (num_chars) begin
      req = uart_seq_item::type_id::create("req");
      start_item(req);
      if (!req.randomize() with { inject_glitch == 0;
                                  if (!local::allow_errs) {
                                    inject_parity_err == 0;
                                    inject_frame_err  == 0; }
                                  idle_bits inside {[0:2]}; })
        `uvm_fatal("RAND", "uart_random_seq randomize failed")
      finish_item(req);
    end
  endtask
endclass : uart_random_seq
