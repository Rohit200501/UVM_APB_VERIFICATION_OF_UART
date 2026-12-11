//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : apb_seq_lib.svh
//  Desc    : Bus-level APB sequences (used for illegal-access testing that
//            the register model cannot express, e.g. unmapped addresses).
//=============================================================================
class apb_base_seq extends uvm_sequence #(apb_seq_item);
  `uvm_object_utils(apb_base_seq)
  function new(string name = "apb_base_seq");
    super.new(name);
  endfunction

  // Single write, returns PSLVERR
  task do_write(bit [11:0] addr, bit [31:0] data, output bit slverr,
                input bit [3:0] strb = 4'hF);
    apb_seq_item t = apb_seq_item::type_id::create("wr");
    start_item(t);
    if (!t.randomize() with { dir == APB_WRITE; addr == local::addr;
                              data == local::data; strb == local::strb;
                              idle_cycles == 0; })
      `uvm_fatal("RAND", "write randomize failed")
    finish_item(t);
    slverr = t.slverr;
  endtask

  // Single read, returns data and PSLVERR
  task do_read(bit [11:0] addr, output bit [31:0] data, output bit slverr);
    apb_seq_item t = apb_seq_item::type_id::create("rd");
    start_item(t);
    if (!t.randomize() with { dir == APB_READ; addr == local::addr; idle_cycles == 0; })
      `uvm_fatal("RAND", "read randomize failed")
    finish_item(t);
    data   = t.data;
    slverr = t.slverr;
  endtask
endclass : apb_base_seq

//-----------------------------------------------------------------------------
// Illegal accesses: unmapped, misaligned, RO-write, WO-read.
// Every one of them must return PSLVERR = 1.
//-----------------------------------------------------------------------------
class apb_illegal_access_seq extends apb_base_seq;
  `uvm_object_utils(apb_illegal_access_seq)
  int unsigned num_checked;
  function new(string name = "apb_illegal_access_seq");
    super.new(name);
  endfunction

  task check_err(string what, bit slverr);
    num_checked++;
    if (!slverr)
      `uvm_error("APB_ILLEGAL", {what, " did NOT return PSLVERR"})
    else
      `uvm_info("APB_ILLEGAL", {what, " -> PSLVERR as expected"}, UVM_MEDIUM)
  endtask

  virtual task body();
    bit        err;
    bit [31:0] rd;
    // unmapped addresses
    do_write(12'h02C, 32'hDEAD_BEEF, err); check_err("WRITE unmapped 0x02C", err);
    do_read (12'h100, rd, err);            check_err("READ  unmapped 0x100", err);
    do_read (12'hFFC, rd, err);            check_err("READ  unmapped 0xFFC", err);
    // misaligned
    do_write(12'h021, 32'h1234_5678, err); check_err("WRITE misaligned 0x021", err);
    do_read (12'h00E, rd, err);            check_err("READ  misaligned 0x00E", err);
    // writes to read-only registers
    do_write(12'h004, 32'h0000_0041, err); check_err("WRITE RO RXDATA", err);
    do_write(12'h008, 32'hFFFF_FFFF, err); check_err("WRITE RO STATUS", err);
    do_write(12'h024, 32'h0000_0000, err); check_err("WRITE RO ID", err);
    do_write(12'h028, 32'h0000_0000, err); check_err("WRITE RO VERSION", err);
    // read of write-only register
    do_read (12'h000, rd, err);            check_err("READ  WO TXDATA", err);
    `uvm_info("APB_ILLEGAL", $sformatf("%0d illegal accesses checked", num_checked), UVM_LOW)
  endtask
endclass : apb_illegal_access_seq

//-----------------------------------------------------------------------------
// Partial-write (PSTRB) check on the SCRATCH register
//-----------------------------------------------------------------------------
class apb_strobe_seq extends apb_base_seq;
  `uvm_object_utils(apb_strobe_seq)
  function new(string name = "apb_strobe_seq");
    super.new(name);
  endfunction

  virtual task body();
    bit        err;
    bit [31:0] rd, exp;
    do_write(12'h020, 32'h0000_0000, err);
    exp = 32'h0;
    for (int b = 0; b < 16; b++) begin
      bit [31:0] wdata = $urandom();
      bit [3:0]  strb  = b[3:0];
      do_write(12'h020, wdata, err, strb);
      for (int i = 0; i < 4; i++) if (strb[i]) exp[8*i +: 8] = wdata[8*i +: 8];
      do_read(12'h020, rd, err);
      if (rd !== exp)
        `uvm_error("APB_STRB", $sformatf("PSTRB=%04b: SCRATCH read 0x%08h, expected 0x%08h",
                                         strb, rd, exp))
      else
        `uvm_info("APB_STRB", $sformatf("PSTRB=%04b ok, SCRATCH=0x%08h", strb, rd), UVM_HIGH)
    end
    `uvm_info("APB_STRB", "All 16 PSTRB byte-lane combinations checked on SCRATCH", UVM_LOW)
  endtask
endclass : apb_strobe_seq
