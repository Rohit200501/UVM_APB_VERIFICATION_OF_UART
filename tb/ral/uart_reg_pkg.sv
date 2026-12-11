//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_reg_pkg.sv
//  Desc    : UVM Register Abstraction Layer (RAL) model of the APB-UART,
//            plus the reg <-> APB adapter.
//
//            Offset  Name      Access  Reset
//            0x000   TXDATA    WO      0x00000000
//            0x004   RXDATA    RO      0x00000000  (volatile)
//            0x008   STATUS    RO      0x00000045  (volatile)
//            0x00C   CTRL      RW      0x00000300
//            0x010   BAUD      RW      0x0000001A
//            0x014   IER       RW      0x00000000
//            0x018   ISR       RO/W1C  0x00000001  (volatile)
//            0x01C   FIFOCTRL  RW      0x00000100
//            0x020   SCRATCH   RW      0x00000000
//            0x024   ID        RO      0x52564345  ("RVCE")
//            0x028   VERSION   RO      0x00010000
//=============================================================================
package uart_reg_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import apb_pkg::*;

  //---------------------------------------------------------------------------
  class uart_reg_txdata extends uvm_reg;
    `uvm_object_utils(uart_reg_txdata)
    rand uvm_reg_field data;
    function new(string name = "TXDATA");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      data = uvm_reg_field::type_id::create("data");
      data.configure(this, 8, 0, "WO", 0, 8'h00, 1, 1, 0);
    endfunction
  endclass

  //---------------------------------------------------------------------------
  class uart_reg_rxdata extends uvm_reg;
    `uvm_object_utils(uart_reg_rxdata)
    uvm_reg_field data;
    function new(string name = "RXDATA");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      data = uvm_reg_field::type_id::create("data");
      data.configure(this, 8, 0, "RO", 1, 8'h00, 1, 0, 0);
    endfunction
  endclass

  //---------------------------------------------------------------------------
  class uart_reg_status extends uvm_reg;
    `uvm_object_utils(uart_reg_status)
    uvm_reg_field tx_empty, tx_full, rx_empty, rx_full;
    uvm_reg_field tx_busy, rx_busy, tx_idle, tx_level, rx_level;
    function new(string name = "STATUS");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      tx_empty = uvm_reg_field::type_id::create("tx_empty");
      tx_full  = uvm_reg_field::type_id::create("tx_full");
      rx_empty = uvm_reg_field::type_id::create("rx_empty");
      rx_full  = uvm_reg_field::type_id::create("rx_full");
      tx_busy  = uvm_reg_field::type_id::create("tx_busy");
      rx_busy  = uvm_reg_field::type_id::create("rx_busy");
      tx_idle  = uvm_reg_field::type_id::create("tx_idle");
      tx_level = uvm_reg_field::type_id::create("tx_level");
      rx_level = uvm_reg_field::type_id::create("rx_level");
      //                parent size lsb access vol reset has_rst rand indiv
      tx_empty.configure(this, 1,  0, "RO", 1, 1'b1, 1, 0, 0);
      tx_full .configure(this, 1,  1, "RO", 1, 1'b0, 1, 0, 0);
      rx_empty.configure(this, 1,  2, "RO", 1, 1'b1, 1, 0, 0);
      rx_full .configure(this, 1,  3, "RO", 1, 1'b0, 1, 0, 0);
      tx_busy .configure(this, 1,  4, "RO", 1, 1'b0, 1, 0, 0);
      rx_busy .configure(this, 1,  5, "RO", 1, 1'b0, 1, 0, 0);
      tx_idle .configure(this, 1,  6, "RO", 1, 1'b1, 1, 0, 0);
      tx_level.configure(this, 5,  8, "RO", 1, 5'd0, 1, 0, 0);
      rx_level.configure(this, 5, 16, "RO", 1, 5'd0, 1, 0, 0);
    endfunction
  endclass

  //---------------------------------------------------------------------------
  class uart_reg_ctrl extends uvm_reg;
    `uvm_object_utils(uart_reg_ctrl)
    rand uvm_reg_field tx_en, rx_en, par_en, par_odd, stop2, loopback, dlen;
    function new(string name = "CTRL");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      tx_en    = uvm_reg_field::type_id::create("tx_en");
      rx_en    = uvm_reg_field::type_id::create("rx_en");
      par_en   = uvm_reg_field::type_id::create("par_en");
      par_odd  = uvm_reg_field::type_id::create("par_odd");
      stop2    = uvm_reg_field::type_id::create("stop2");
      loopback = uvm_reg_field::type_id::create("loopback");
      dlen     = uvm_reg_field::type_id::create("dlen");
      tx_en   .configure(this, 1, 0, "RW", 0, 1'b0, 1, 1, 0);
      rx_en   .configure(this, 1, 1, "RW", 0, 1'b0, 1, 1, 0);
      par_en  .configure(this, 1, 2, "RW", 0, 1'b0, 1, 1, 0);
      par_odd .configure(this, 1, 3, "RW", 0, 1'b0, 1, 1, 0);
      stop2   .configure(this, 1, 4, "RW", 0, 1'b0, 1, 1, 0);
      loopback.configure(this, 1, 5, "RW", 0, 1'b0, 1, 1, 0);
      dlen    .configure(this, 2, 8, "RW", 0, 2'b11, 1, 1, 0);
    endfunction
  endclass

  //---------------------------------------------------------------------------
  class uart_reg_baud extends uvm_reg;
    `uvm_object_utils(uart_reg_baud)
    rand uvm_reg_field div;
    function new(string name = "BAUD");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      div = uvm_reg_field::type_id::create("div");
      div.configure(this, 16, 0, "RW", 0, 16'd26, 1, 1, 0);
    endfunction
  endclass

  //---------------------------------------------------------------------------
  class uart_reg_ier extends uvm_reg;
    `uvm_object_utils(uart_reg_ier)
    rand uvm_reg_field txe, rxne, perr, ferr, ovr, txovf;
    function new(string name = "IER");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      txe   = uvm_reg_field::type_id::create("txe");
      rxne  = uvm_reg_field::type_id::create("rxne");
      perr  = uvm_reg_field::type_id::create("perr");
      ferr  = uvm_reg_field::type_id::create("ferr");
      ovr   = uvm_reg_field::type_id::create("ovr");
      txovf = uvm_reg_field::type_id::create("txovf");
      txe  .configure(this, 1, 0, "RW", 0, 1'b0, 1, 1, 0);
      rxne .configure(this, 1, 1, "RW", 0, 1'b0, 1, 1, 0);
      perr .configure(this, 1, 2, "RW", 0, 1'b0, 1, 1, 0);
      ferr .configure(this, 1, 3, "RW", 0, 1'b0, 1, 1, 0);
      ovr  .configure(this, 1, 4, "RW", 0, 1'b0, 1, 1, 0);
      txovf.configure(this, 1, 5, "RW", 0, 1'b0, 1, 1, 0);
    endfunction
  endclass

  //---------------------------------------------------------------------------
  class uart_reg_isr extends uvm_reg;
    `uvm_object_utils(uart_reg_isr)
    uvm_reg_field txe, rxne, perr, ferr, ovr, txovf;
    function new(string name = "ISR");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      txe   = uvm_reg_field::type_id::create("txe");
      rxne  = uvm_reg_field::type_id::create("rxne");
      perr  = uvm_reg_field::type_id::create("perr");
      ferr  = uvm_reg_field::type_id::create("ferr");
      ovr   = uvm_reg_field::type_id::create("ovr");
      txovf = uvm_reg_field::type_id::create("txovf");
      txe  .configure(this, 1, 0, "RO",  1, 1'b1, 1, 0, 0);
      rxne .configure(this, 1, 1, "RO",  1, 1'b0, 1, 0, 0);
      perr .configure(this, 1, 2, "W1C", 1, 1'b0, 1, 0, 0);
      ferr .configure(this, 1, 3, "W1C", 1, 1'b0, 1, 0, 0);
      ovr  .configure(this, 1, 4, "W1C", 1, 1'b0, 1, 0, 0);
      txovf.configure(this, 1, 5, "W1C", 1, 1'b0, 1, 0, 0);
    endfunction
  endclass

  //---------------------------------------------------------------------------
  class uart_reg_fifoctrl extends uvm_reg;
    `uvm_object_utils(uart_reg_fifoctrl)
    uvm_reg_field      tx_flush, rx_flush;
    rand uvm_reg_field rx_thresh;
    function new(string name = "FIFOCTRL");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      tx_flush  = uvm_reg_field::type_id::create("tx_flush");
      rx_flush  = uvm_reg_field::type_id::create("rx_flush");
      rx_thresh = uvm_reg_field::type_id::create("rx_thresh");
      // flush bits are self-clearing pulses: modelled as volatile "WO"-like
      tx_flush .configure(this, 1, 0, "RW", 1, 1'b0, 1, 0, 0);
      rx_flush .configure(this, 1, 1, "RW", 1, 1'b0, 1, 0, 0);
      rx_thresh.configure(this, 4, 8, "RW", 0, 4'd1, 1, 1, 0);
    endfunction
  endclass

  //---------------------------------------------------------------------------
  // Modelled as four byte lanes so that the predictor follows PSTRB
  // partial writes exactly (UVM predicts a field only when the byte
  // enable of its least-significant byte is set).
  class uart_reg_scratch extends uvm_reg;
    `uvm_object_utils(uart_reg_scratch)
    rand uvm_reg_field byte0, byte1, byte2, byte3;
    function new(string name = "SCRATCH");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      byte0 = uvm_reg_field::type_id::create("byte0");
      byte1 = uvm_reg_field::type_id::create("byte1");
      byte2 = uvm_reg_field::type_id::create("byte2");
      byte3 = uvm_reg_field::type_id::create("byte3");
      byte0.configure(this, 8,  0, "RW", 0, 8'h0, 1, 1, 0);
      byte1.configure(this, 8,  8, "RW", 0, 8'h0, 1, 1, 0);
      byte2.configure(this, 8, 16, "RW", 0, 8'h0, 1, 1, 0);
      byte3.configure(this, 8, 24, "RW", 0, 8'h0, 1, 1, 0);
    endfunction
  endclass

  //---------------------------------------------------------------------------
  class uart_reg_id extends uvm_reg;
    `uvm_object_utils(uart_reg_id)
    uvm_reg_field value;
    function new(string name = "ID");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      value = uvm_reg_field::type_id::create("value");
      value.configure(this, 32, 0, "RO", 0, 32'h5256_4345, 1, 0, 0);   // "RVCE"
    endfunction
  endclass

  //---------------------------------------------------------------------------
  class uart_reg_version extends uvm_reg;
    `uvm_object_utils(uart_reg_version)
    uvm_reg_field value;
    function new(string name = "VERSION");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      value = uvm_reg_field::type_id::create("value");
      value.configure(this, 32, 0, "RO", 0, 32'h0001_0000, 1, 0, 0);
    endfunction
  endclass

  //===========================================================================
  // Register block
  //===========================================================================
  class uart_reg_block extends uvm_reg_block;
    `uvm_object_utils(uart_reg_block)

    rand uart_reg_txdata   TXDATA;
         uart_reg_rxdata   RXDATA;
         uart_reg_status   STATUS;
    rand uart_reg_ctrl     CTRL;
    rand uart_reg_baud     BAUD;
    rand uart_reg_ier      IER;
         uart_reg_isr      ISR;
    rand uart_reg_fifoctrl FIFOCTRL;
    rand uart_reg_scratch  SCRATCH;
         uart_reg_id       ID;
         uart_reg_version  VERSION;

    function new(string name = "uart_reg_block");
      super.new(name, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
      default_map = create_map("apb_map", 'h0, 4, UVM_LITTLE_ENDIAN, 1);

      TXDATA   = uart_reg_txdata  ::type_id::create("TXDATA");
      RXDATA   = uart_reg_rxdata  ::type_id::create("RXDATA");
      STATUS   = uart_reg_status  ::type_id::create("STATUS");
      CTRL     = uart_reg_ctrl    ::type_id::create("CTRL");
      BAUD     = uart_reg_baud    ::type_id::create("BAUD");
      IER      = uart_reg_ier     ::type_id::create("IER");
      ISR      = uart_reg_isr     ::type_id::create("ISR");
      FIFOCTRL = uart_reg_fifoctrl::type_id::create("FIFOCTRL");
      SCRATCH  = uart_reg_scratch ::type_id::create("SCRATCH");
      ID       = uart_reg_id      ::type_id::create("ID");
      VERSION  = uart_reg_version ::type_id::create("VERSION");

      TXDATA  .configure(this); TXDATA  .build();
      RXDATA  .configure(this); RXDATA  .build();
      STATUS  .configure(this); STATUS  .build();
      CTRL    .configure(this); CTRL    .build();
      BAUD    .configure(this); BAUD    .build();
      IER     .configure(this); IER     .build();
      ISR     .configure(this); ISR     .build();
      FIFOCTRL.configure(this); FIFOCTRL.build();
      SCRATCH .configure(this); SCRATCH .build();
      ID      .configure(this); ID      .build();
      VERSION .configure(this); VERSION .build();

      default_map.add_reg(TXDATA,   'h000, "WO");
      default_map.add_reg(RXDATA,   'h004, "RO");
      default_map.add_reg(STATUS,   'h008, "RO");
      default_map.add_reg(CTRL,     'h00C, "RW");
      default_map.add_reg(BAUD,     'h010, "RW");
      default_map.add_reg(IER,      'h014, "RW");
      default_map.add_reg(ISR,      'h018, "RW");
      default_map.add_reg(FIFOCTRL, 'h01C, "RW");
      default_map.add_reg(SCRATCH,  'h020, "RW");
      default_map.add_reg(ID,       'h024, "RO");
      default_map.add_reg(VERSION,  'h028, "RO");

      lock_model();
    endfunction
  endclass : uart_reg_block

  //===========================================================================
  // reg <-> APB adapter
  //===========================================================================
  class reg2apb_adapter extends uvm_reg_adapter;
    `uvm_object_utils(reg2apb_adapter)

    function new(string name = "reg2apb_adapter");
      super.new(name);
      supports_byte_enable = 1;
      provides_responses   = 0;
    endfunction

    virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
      apb_seq_item t = apb_seq_item::type_id::create("reg_apb_item");
      t.dir         = (rw.kind == UVM_READ) ? APB_READ : APB_WRITE;
      t.addr        = rw.addr[11:0];
      t.data        = rw.data[31:0];
      t.strb        = (rw.kind == UVM_READ) ? 4'h0 :
                      ((rw.byte_en[3:0] == 4'h0) ? 4'hF : rw.byte_en[3:0]);
      t.idle_cycles = 0;
      return t;
    endfunction

    virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
      apb_seq_item t;
      if (!$cast(t, bus_item)) begin
        `uvm_fatal("ADAPTER", "bus2reg: not an apb_seq_item")
        return;
      end
      rw.kind    = (t.dir == APB_READ) ? UVM_READ : UVM_WRITE;
      rw.addr    = t.addr;
      rw.data    = t.data;
      rw.byte_en = t.strb;
      rw.n_bits  = 32;
      rw.status  = t.slverr ? UVM_NOT_OK : UVM_IS_OK;
    endfunction
  endclass : reg2apb_adapter

endpackage : uart_reg_pkg
