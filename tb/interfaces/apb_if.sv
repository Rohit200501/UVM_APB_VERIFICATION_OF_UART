//=============================================================================
//  Project     : UVM-Based Verification of an APB Peripheral with UART
//  Author      : Rohit, RV College of Engineering (RVCE)
//  File        : apb_if.sv
//  Description : AMBA APB4 interface with clocking blocks for the UVM
//                driver and monitor, plus waveform-only "debug" signals:
//                  reg_name : ASCII name of the register being accessed
//                  wr_char / wr_text : characters written to TXDATA
//                  rd_char / rd_text : characters read from RXDATA
//                Display these with "Data Format -> ASCII" in GTKWave
//                (the provided waves/apb_uart.gtkw already does this).
//=============================================================================
interface apb_if (input logic PCLK, input logic PRESETn);

  logic [11:0] PADDR;
  logic        PSEL;
  logic        PENABLE;
  logic        PWRITE;
  logic [31:0] PWDATA;
  logic [3:0]  PSTRB;
  logic [31:0] PRDATA;
  logic        PREADY;
  logic        PSLVERR;

  //------------------------------------------------------------------------
  // Clocking blocks
  //------------------------------------------------------------------------
  clocking drv_cb @(posedge PCLK);
    default input #1step output #1;
    output PADDR, PSEL, PENABLE, PWRITE, PWDATA, PSTRB;
    input  PRDATA, PREADY, PSLVERR;
  endclocking

  clocking mon_cb @(posedge PCLK);
    default input #1step;
    input PADDR, PSEL, PENABLE, PWRITE, PWDATA, PSTRB, PRDATA, PREADY, PSLVERR;
  endclocking

  modport DRV (clocking drv_cb, input PCLK, input PRESETn);
  modport MON (clocking mon_cb, input PCLK, input PRESETn);

  //------------------------------------------------------------------------
  // Waveform helpers (not part of the APB protocol)
  //------------------------------------------------------------------------
  localparam int TEXT_CHARS = 16;

  logic [8*8-1:0]          reg_name;   // e.g. "TXDATA", "STATUS"
  logic [8*6-1:0]          phase;      // "IDLE", "SETUP", "ACCESS"
  logic [7:0]              wr_char;
  logic [8*TEXT_CHARS-1:0] wr_text;
  logic [7:0]              rd_char;
  logic [8*TEXT_CHARS-1:0] rd_text;
  int                      wr_count;
  int                      rd_count;
  int                      txn_count;

  initial begin
    wr_char   = " ";
    rd_char   = " ";
    wr_text   = {TEXT_CHARS{" "}};
    rd_text   = {TEXT_CHARS{" "}};
    wr_count  = 0;
    rd_count  = 0;
    txn_count = 0;
  end

  always_comb begin
    if (!PSEL)         phase = "IDLE";
    else if (!PENABLE) phase = "SETUP";
    else               phase = "ACCESS";
  end

  always_comb begin
    if (!PSEL) reg_name = "-";
    else begin
      case (PADDR)
        12'h000: reg_name = "TXDATA";
        12'h004: reg_name = "RXDATA";
        12'h008: reg_name = "STATUS";
        12'h00C: reg_name = "CTRL";
        12'h010: reg_name = "BAUD";
        12'h014: reg_name = "IER";
        12'h018: reg_name = "ISR";
        12'h01C: reg_name = "FIFOCTRL";
        12'h020: reg_name = "SCRATCH";
        12'h024: reg_name = "ID";
        12'h028: reg_name = "VERSION";
        default: reg_name = "ILLEGAL";
      endcase
    end
  end

  // Append one character to a left-aligned, scrolling text window
  function automatic logic [8*TEXT_CHARS-1:0] append_char(
      input logic [8*TEXT_CHARS-1:0] text, input int count, input logic [7:0] c);
    logic [8*TEXT_CHARS-1:0] t;
    t = text;
    if (count < TEXT_CHARS) t[8*(TEXT_CHARS-1-count) +: 8] = c;
    else                    t = {t[8*(TEXT_CHARS-1)-1:0], c};
    return t;
  endfunction

  // Called by the APB monitor (UVM) for successful TXDATA writes
  function void note_tx_write(logic [7:0] c);
    wr_char  = c;
    wr_text  = append_char(wr_text, wr_count, c);
    wr_count = wr_count + 1;
  endfunction

  // Called by the APB monitor (UVM) for RXDATA reads that returned data
  function void note_rx_read(logic [7:0] c);
    rd_char  = c;
    rd_text  = append_char(rd_text, rd_count, c);
    rd_count = rd_count + 1;
  endfunction

endinterface : apb_if
