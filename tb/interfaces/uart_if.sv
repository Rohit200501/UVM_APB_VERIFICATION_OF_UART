//=============================================================================
//  Project     : UVM-Based Verification of an APB Peripheral with UART
//  Author      : Rohit, RV College of Engineering (RVCE)
//  File        : uart_if.sv
//  Description : UART serial interface.
//                  txd : DUT -> testbench (observed by the TX monitor)
//                  rxd : testbench -> DUT (driven by the UART driver)
//                  irq : DUT interrupt (observed by sequences/scoreboard)
//                The UART agent times bits by counting clk cycles, so the
//                bit period is exactly 16*(BAUD.DIV+1) clocks.
//
//                Waveform-only debug signals (ASCII):
//                  tx_char / tx_text : bytes decoded from the DUT TX line
//                  rx_char / rx_text : bytes driven into the DUT RX line
//                  tx_field / rx_field : "START","D0".."D7","PARITY","STOP"
//                  tx_sample / rx_sample : pulse at each mid-bit sample
//=============================================================================
interface uart_if (input logic clk, input logic rst_n);

  logic txd;
  logic rxd;
  logic irq;

  clocking drv_cb @(posedge clk);
    default input #1step output #1;
    output rxd;
    input  txd, irq;
  endclocking

  clocking mon_cb @(posedge clk);
    default input #1step;
    input txd, rxd, irq;
  endclocking

  modport DRV (clocking drv_cb, input clk, input rst_n);
  modport MON (clocking mon_cb, input clk, input rst_n);

  //------------------------------------------------------------------------
  // Waveform helpers
  //------------------------------------------------------------------------
  localparam int TEXT_CHARS = 16;

  logic [7:0]              tx_char;
  logic [8*TEXT_CHARS-1:0] tx_text;
  logic [8*6-1:0]          tx_field;
  logic                    tx_sample;
  int                      tx_frames;

  logic [7:0]              rx_char;
  logic [8*TEXT_CHARS-1:0] rx_text;
  logic [8*6-1:0]          rx_field;
  logic                    rx_sample;
  int                      rx_frames;

  initial begin
    rxd       = 1'b1;
    tx_char   = " ";
    rx_char   = " ";
    tx_text   = {TEXT_CHARS{" "}};
    rx_text   = {TEXT_CHARS{" "}};
    tx_field  = "IDLE";
    rx_field  = "IDLE";
    tx_sample = 1'b0;
    rx_sample = 1'b0;
    tx_frames = 0;
    rx_frames = 0;
  end

  function automatic logic [8*TEXT_CHARS-1:0] append_char(
      input logic [8*TEXT_CHARS-1:0] text, input int count, input logic [7:0] c);
    logic [8*TEXT_CHARS-1:0] t;
    t = text;
    if (count < TEXT_CHARS) t[8*(TEXT_CHARS-1-count) +: 8] = c;
    else                    t = {t[8*(TEXT_CHARS-1)-1:0], c};
    return t;
  endfunction

  // is_tx = 1 : DUT TX line, 0 : DUT RX line
  function void note_char(bit is_tx, logic [7:0] c);
    if (is_tx) begin
      tx_char   = c;
      tx_text   = append_char(tx_text, tx_frames, c);
      tx_frames = tx_frames + 1;
    end else begin
      rx_char   = c;
      rx_text   = append_char(rx_text, rx_frames, c);
      rx_frames = rx_frames + 1;
    end
  endfunction

  // string -> right-aligned packed ASCII (same layout as a string literal)
  function void set_field(bit is_tx, string f);
    logic [8*6-1:0] v;
    v = '0;
    for (int i = 0; i < f.len() && i < 6; i++) v = {v[8*5-1:0], f[i]};
    if (is_tx) tx_field = v;
    else       rx_field = v;
  endfunction

  function void set_sample(bit is_tx, bit v);
    if (is_tx) tx_sample = v;
    else       rx_sample = v;
  endfunction

endinterface : uart_if
