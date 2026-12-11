//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_coverage.svh
//  Desc    : Functional coverage collector (SystemVerilog covergroups).
//              cg_apb   : register x direction x response, byte strobes
//              cg_frame : frame format (5-8 data bits x N/E/O x 1/2 stop),
//                         baud ranges, data classes, error frames
//              cg_irq   : every ISR source observed set
//              cg_ctrl  : operating modes programmed (loopback, enables)
//=============================================================================
class uart_coverage extends uvm_component;

  `uvm_component_utils(uart_coverage)

  uvm_analysis_imp_apb     #(apb_seq_item,  uart_coverage) apb_imp;
  uvm_analysis_imp_uart_tx #(uart_seq_item, uart_coverage) tx_imp;
  uvm_analysis_imp_uart_rx #(uart_seq_item, uart_coverage) rx_imp;

  uart_env_cfg cfg;

  //--------------------------------------------------------------------------
  covergroup cg_apb with function sample(apb_seq_item t);
    option.per_instance = 1;
    cp_reg : coverpoint t.addr {
      bins TXDATA     = {12'h000};
      bins RXDATA     = {12'h004};
      bins STATUS     = {12'h008};
      bins CTRL       = {12'h00C};
      bins BAUD       = {12'h010};
      bins IER        = {12'h014};
      bins ISR        = {12'h018};
      bins FIFOCTRL   = {12'h01C};
      bins SCRATCH    = {12'h020};
      bins ID         = {12'h024};
      bins VERSION    = {12'h028};
      bins MISALIGNED = {12'h00E, 12'h021};
      bins UNMAPPED   = {[12'h02C:12'hFFC]};
    }
    cp_dir  : coverpoint t.dir    { bins READ = {APB_READ}; bins WRITE = {APB_WRITE}; }
    cp_resp : coverpoint t.slverr { bins OKAY = {1'b0}; bins SLVERR = {1'b1}; }
    cp_strb : coverpoint t.strb iff (t.dir == APB_WRITE) {
      bins FULL      = {4'hF};
      bins SINGLE[]  = {4'h1, 4'h2, 4'h4, 4'h8};
      bins MULTI     = {4'h3, 4'h5, 4'h6, 4'h7, 4'h9, 4'hA, 4'hB, 4'hC, 4'hD, 4'hE};
      bins NONE      = {4'h0};
    }
    cx_reg_dir  : cross cp_reg, cp_dir;
    cx_dir_resp : cross cp_dir, cp_resp;
  endgroup

  //--------------------------------------------------------------------------
  covergroup cg_frame with function sample(uart_seq_item t, int unsigned dbits,
                                           bit [1:0] par, int unsigned sbits,
                                           int unsigned div);
    option.per_instance = 1;
    cp_dir    : coverpoint t.dir { bins TX = {UART_DIR_TX}; bins RX = {UART_DIR_RX}; }
    cp_data   : coverpoint t.data {
      bins ZERO      = {8'h00};
      bins ALL_ONES  = {8'hFF};
      bins UPPER     = {[8'h41:8'h5A]};
      bins LOWER     = {[8'h61:8'h7A]};
      bins DIGIT     = {[8'h30:8'h39]};
      bins SPACE     = {8'h20};
      bins CONTROL   = {[8'h01:8'h1F]};
      bins HIGH      = {[8'h80:8'hFE]};
    }
    cp_dbits  : coverpoint dbits { bins B5 = {5}; bins B6 = {6}; bins B7 = {7}; bins B8 = {8}; }
    cp_parity : coverpoint par   { bins NONE = {2'b00}; bins EVEN = {2'b10}; bins ODD = {2'b11}; }
    cp_stop   : coverpoint sbits { bins ONE = {1}; bins TWO = {2}; }
    cp_baud   : coverpoint div {
      bins FAST    = {[1:3]};
      bins MEDIUM  = {[4:25]};
      bins B115200 = {26};
      bins SLOW    = {[27:65535]};
    }
    cp_perr   : coverpoint t.parity_err { bins OK = {0}; bins ERR = {1}; }
    cp_ferr   : coverpoint t.frame_err  { bins OK = {0}; bins ERR = {1}; }
    cx_format : cross cp_dbits, cp_parity, cp_stop;      // 4 x 3 x 2 = 24
    cx_dir_db : cross cp_dir, cp_dbits;
  endgroup

  //--------------------------------------------------------------------------
  covergroup cg_irq with function sample(bit [5:0] isr);
    option.per_instance = 1;
    cp_txe   : coverpoint isr[0] { bins SET = {1}; }
    cp_rxne  : coverpoint isr[1] { bins SET = {1}; }
    cp_perr  : coverpoint isr[2] { bins SET = {1}; }
    cp_ferr  : coverpoint isr[3] { bins SET = {1}; }
    cp_ovr   : coverpoint isr[4] { bins SET = {1}; }
    cp_txovf : coverpoint isr[5] { bins SET = {1}; }
  endgroup

  //--------------------------------------------------------------------------
  covergroup cg_ctrl with function sample(bit [31:0] ctrl);
    option.per_instance = 1;
    cp_tx_en    : coverpoint ctrl[0] { bins OFF = {0}; bins ON = {1}; }
    cp_rx_en    : coverpoint ctrl[1] { bins OFF = {0}; bins ON = {1}; }
    cp_loopback : coverpoint ctrl[5] { bins OFF = {0}; bins ON = {1}; }
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    apb_imp  = new("apb_imp", this);
    tx_imp   = new("tx_imp",  this);
    rx_imp   = new("rx_imp",  this);
    cg_apb   = new();
    cg_frame = new();
    cg_irq   = new();
    cg_ctrl  = new();
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(uart_env_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("NOCFG", "uart_env_cfg not found")
  endfunction

  virtual function void write_apb(apb_seq_item t);
    cg_apb.sample(t);
    if (!t.slverr && t.dir == APB_READ  && t.addr == 12'h018) cg_irq.sample(t.data[5:0]);
    if (!t.slverr && t.dir == APB_WRITE && t.addr == 12'h00C) cg_ctrl.sample(t.data);
  endfunction

  function void sample_frame(uart_seq_item t);
    uart_cfg c = cfg.ucfg;
    cg_frame.sample(t, c.data_bits, {c.parity_en, c.parity_odd}, c.stop_bits, c.baud_div);
  endfunction

  virtual function void write_uart_tx(uart_seq_item t);
    sample_frame(t);
  endfunction

  virtual function void write_uart_rx(uart_seq_item t);
    sample_frame(t);
  endfunction

  virtual function void report_phase(uvm_phase phase);
    string s;
    s = {s, "\n  ------------------ FUNCTIONAL COVERAGE -------------------"};
    s = {s, $sformatf("\n  cg_apb   (registers / access / response) : %6.2f %%", cg_apb.get_inst_coverage())};
    s = {s, $sformatf("\n  cg_frame (UART frame formats / data)     : %6.2f %%", cg_frame.get_inst_coverage())};
    s = {s, $sformatf("\n  cg_irq   (interrupt sources)             : %6.2f %%", cg_irq.get_inst_coverage())};
    s = {s, $sformatf("\n  cg_ctrl  (operating modes)               : %6.2f %%", cg_ctrl.get_inst_coverage())};
    s = {s, "\n  ('make cov' merges these covergroups over all tests)"};
    s = {s, "\n  ----------------------------------------------------------"};
    `uvm_info("COV", s, UVM_NONE)
  endfunction

endclass : uart_coverage
