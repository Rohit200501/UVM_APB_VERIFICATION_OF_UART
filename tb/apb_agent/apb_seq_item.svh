//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : apb_seq_item.svh
//  Desc    : One APB4 transfer (read or write).
//=============================================================================
typedef enum bit { APB_READ = 1'b0, APB_WRITE = 1'b1 } apb_dir_e;

class apb_seq_item extends uvm_sequence_item;

  // Stimulus fields
  rand apb_dir_e        dir;
  rand bit [11:0]       addr;
  rand bit [31:0]       data;         // write data, or read data (response)
  rand bit [3:0]        strb;
  rand int unsigned     idle_cycles;  // idle clocks before the SETUP phase

  // Response / observed fields
  bit                   slverr;
  int unsigned          wait_cycles;  // PREADY wait states seen

  //--------------------------------------------------------------------------
  // Constraints
  //--------------------------------------------------------------------------
  constraint c_align     { soft addr[1:0] == 2'b00; }
  constraint c_addr_map  { soft addr inside {[12'h000:12'h028]}; }
  constraint c_strb      { (dir == APB_READ) -> (strb == 4'b0000);
                           soft (dir == APB_WRITE) -> (strb == 4'b1111); }
  constraint c_idle      { idle_cycles inside {[0:4]}; soft idle_cycles == 0; }

  `uvm_object_utils(apb_seq_item)

  function new(string name = "apb_seq_item");
    super.new(name);
  endfunction

  //--------------------------------------------------------------------------
  // Standard object methods (hand-written instead of field macros: faster
  // and fully supported by every simulator, including Verilator)
  //--------------------------------------------------------------------------
  virtual function void do_copy(uvm_object rhs);
    apb_seq_item t;
    super.do_copy(rhs);
    if (!$cast(t, rhs)) `uvm_fatal("CAST", "do_copy: type mismatch")
    dir         = t.dir;
    addr        = t.addr;
    data        = t.data;
    strb        = t.strb;
    idle_cycles = t.idle_cycles;
    slverr      = t.slverr;
    wait_cycles = t.wait_cycles;
  endfunction

  virtual function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    apb_seq_item t;
    if (!$cast(t, rhs)) return 0;
    return super.do_compare(rhs, comparer) &&
           dir == t.dir && addr == t.addr && data == t.data &&
           slverr == t.slverr;
  endfunction

  virtual function string convert2string();
    return $sformatf("%-5s addr=0x%03h (%-8s) data=0x%08h strb=%04b slverr=%0d wait=%0d",
                     dir == APB_WRITE ? "WRITE" : "READ", addr, reg_name(addr),
                     data, strb, slverr, wait_cycles);
  endfunction

  virtual function void do_print(uvm_printer printer);
    super.do_print(printer);
    printer.print_string("dir", dir == APB_WRITE ? "WRITE" : "READ");
    printer.print_field_int("addr", addr, 12, UVM_HEX);
    printer.print_field_int("data", data, 32, UVM_HEX);
    printer.print_field_int("strb", strb, 4, UVM_BIN);
    printer.print_field_int("slverr", slverr, 1, UVM_BIN);
  endfunction

  // Human-readable register name (used in logs)
  static function string reg_name(bit [11:0] a);
    case (a)
      12'h000: return "TXDATA";
      12'h004: return "RXDATA";
      12'h008: return "STATUS";
      12'h00C: return "CTRL";
      12'h010: return "BAUD";
      12'h014: return "IER";
      12'h018: return "ISR";
      12'h01C: return "FIFOCTRL";
      12'h020: return "SCRATCH";
      12'h024: return "ID";
      12'h028: return "VERSION";
      default: return "ILLEGAL";
    endcase
  endfunction

endclass : apb_seq_item
