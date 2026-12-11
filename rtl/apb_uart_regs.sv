//=============================================================================
//  Project     : UVM-Based Verification of an APB Peripheral with UART
//  Author      : Rohit, RV College of Engineering (RVCE)
//  File        : apb_uart_regs.sv
//  Description : AMBA APB4 slave interface + control/status register file.
//
//  APB features
//    * PSTRB byte strobes honoured on all RW registers
//    * Programmable wait states (WAIT_STATES parameter) via PREADY
//    * PSLVERR on: unmapped address, misaligned address, write to a
//      read-only register, read of the write-only TXDATA register, and a
//      TXDATA write while the TX FIFO is full (also sets ISR.TXOVF)
//
//  Register map : see apb_uart_pkg.sv / docs/register_map.md
//=============================================================================
module apb_uart_regs
  import apb_uart_pkg::*;
#(
  parameter int WAIT_STATES = 0,
  parameter int FIFO_AW     = 4          // log2(FIFO depth)
) (
  // APB4
  input  logic        PCLK,
  input  logic        PRESETn,
  input  logic        PSEL,
  input  logic        PENABLE,
  input  logic        PWRITE,
  input  logic [11:0] PADDR,
  input  logic [31:0] PWDATA,
  input  logic [3:0]  PSTRB,
  output logic [31:0] PRDATA,
  output logic        PREADY,
  output logic        PSLVERR,
  // control outputs
  output logic        tx_en,
  output logic        rx_en,
  output logic        par_en,
  output logic        par_odd,
  output logic        stop2,
  output logic        loopback,
  output logic [1:0]  dlen,
  output logic [15:0] baud_div,
  output logic        tx_flush,
  output logic        rx_flush,
  // TX FIFO write port
  output logic        tx_push,
  output logic [7:0]  tx_wdata,
  input  logic        tx_full,
  input  logic        tx_empty,
  input  logic [FIFO_AW:0] tx_level,
  // RX FIFO read port
  output logic        rx_pop,
  input  logic [7:0]  rx_rdata,
  input  logic        rx_full,
  input  logic        rx_empty,
  input  logic [FIFO_AW:0] rx_level,
  // engine status
  input  logic        tx_busy,
  input  logic        rx_busy,
  input  logic        perr_set,
  input  logic        ferr_set,
  input  logic        ovr_set,
  // interrupt
  output logic        irq
);

  //---------------------------------------------------------------------------
  // Registers
  //---------------------------------------------------------------------------
  logic [31:0] ctrl_q, baud_q, ier_q, fifoctrl_q, scratch_q;
  logic [NUM_IRQ-1:0] isr_sticky_q;   // only PERR/FERR/OVR/TXOVF are used

  //---------------------------------------------------------------------------
  // APB phase decode + wait-state generation
  //---------------------------------------------------------------------------
  wire access_phase = PSEL & PENABLE;
  logic [3:0] ws_cnt;

  always_ff @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn)                     ws_cnt <= '0;
    else if (access_phase && !PREADY) ws_cnt <= ws_cnt + 4'd1;
    else                              ws_cnt <= '0;
  end

  assign PREADY = access_phase && (ws_cnt == 4'(WAIT_STATES));

  wire xfer     = access_phase && PREADY;   // transfer completes this cycle
  wire wr_xfer  = xfer &&  PWRITE;
  wire rd_xfer  = xfer && !PWRITE;

  //---------------------------------------------------------------------------
  // Address decode
  //---------------------------------------------------------------------------
  wire aligned  = (PADDR[1:0] == 2'b00);
  wire sel_txd  = aligned && (PADDR == ADDR_TXDATA);
  wire sel_rxd  = aligned && (PADDR == ADDR_RXDATA);
  wire sel_sta  = aligned && (PADDR == ADDR_STATUS);
  wire sel_ctl  = aligned && (PADDR == ADDR_CTRL);
  wire sel_bau  = aligned && (PADDR == ADDR_BAUD);
  wire sel_ier  = aligned && (PADDR == ADDR_IER);
  wire sel_isr  = aligned && (PADDR == ADDR_ISR);
  wire sel_ffc  = aligned && (PADDR == ADDR_FIFOCTRL);
  wire sel_scr  = aligned && (PADDR == ADDR_SCRATCH);
  wire sel_id   = aligned && (PADDR == ADDR_ID);
  wire sel_ver  = aligned && (PADDR == ADDR_VERSION);
  wire mapped   = sel_txd | sel_rxd | sel_sta | sel_ctl | sel_bau | sel_ier |
                  sel_isr | sel_ffc | sel_scr | sel_id  | sel_ver;
`ifdef BUG_RO_WRITE
  wire read_only = sel_rxd | sel_id | sel_ver;            // injected bug: STATUS writable
`else
  wire read_only = sel_rxd | sel_sta | sel_id | sel_ver;
`endif

  // Byte-strobe expansion
  wire [31:0] bmask = {{8{PSTRB[3]}}, {8{PSTRB[2]}}, {8{PSTRB[1]}}, {8{PSTRB[0]}}};

  function automatic logic [31:0] apply_wr(input logic [31:0] old_v,
                                           input logic [31:0] new_v,
                                           input logic [31:0] bm,
                                           input logic [31:0] wmask);
    logic [31:0] m;
    m = bm & wmask;
    return (old_v & ~m) | (new_v & m);
  endfunction

  //---------------------------------------------------------------------------
  // Error response
  //---------------------------------------------------------------------------
  wire tx_overflow = sel_txd && PWRITE && PSTRB[0] && tx_full;
  wire slv_err     = !mapped
                   || (PWRITE  && read_only)
                   || (!PWRITE && sel_txd)
                   || tx_overflow;

  assign PSLVERR = xfer && slv_err;

  //---------------------------------------------------------------------------
  // Register writes
  //---------------------------------------------------------------------------
  wire wr_ok = wr_xfer && !slv_err;

  always_ff @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      ctrl_q     <= CTRL_RESET;
      baud_q     <= BAUD_RESET;
      ier_q      <= IER_RESET;
      fifoctrl_q <= FIFOCTRL_RESET;
      scratch_q  <= SCRATCH_RESET;
    end else if (wr_ok) begin
      if (sel_ctl) ctrl_q     <= apply_wr(ctrl_q,     PWDATA, bmask, CTRL_WMASK);
      if (sel_bau) baud_q     <= apply_wr(baud_q,     PWDATA, bmask, BAUD_WMASK);
      if (sel_ier) ier_q      <= apply_wr(ier_q,      PWDATA, bmask, IER_WMASK);
      if (sel_ffc) fifoctrl_q <= apply_wr(fifoctrl_q, PWDATA, bmask, FIFOCTRL_WMASK);
      if (sel_scr) scratch_q  <= apply_wr(scratch_q,  PWDATA, bmask, 32'hFFFF_FFFF);
    end
  end

  // FIFO flush pulses (self-clearing, read back as 0)
  assign tx_flush = wr_ok && sel_ffc && PSTRB[0] && PWDATA[0];
  assign rx_flush = wr_ok && sel_ffc && PSTRB[0] && PWDATA[1];

  // TX FIFO push / RX FIFO pop
  assign tx_push  = wr_ok && sel_txd && PSTRB[0];
  assign tx_wdata = PWDATA[7:0];
  assign rx_pop   = rd_xfer && sel_rxd && !rx_empty;

  //---------------------------------------------------------------------------
  // Interrupt status
  //   bit0 TXE  : level, TX FIFO empty
  //   bit1 RXNE : level, RX level >= threshold (threshold 0 treated as 1)
  //   bit2..5   : sticky, cleared by writing 1 (W1C)
  //---------------------------------------------------------------------------
  wire [3:0] rx_thresh     = (fifoctrl_q[11:8] == 4'd0) ? 4'd1 : fifoctrl_q[11:8];
  wire       rxne_level    = (32'(rx_level) >= 32'(rx_thresh));
  wire [NUM_IRQ-1:0] w1c   = (wr_ok && sel_isr && PSTRB[0]) ? PWDATA[NUM_IRQ-1:0] : '0;

  always_ff @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      isr_sticky_q <= '0;
    end else begin
      // set has priority over clear in the same cycle
      isr_sticky_q[IRQ_PERR]  <= perr_set    | (isr_sticky_q[IRQ_PERR]  & ~w1c[IRQ_PERR]);
      isr_sticky_q[IRQ_FERR]  <= ferr_set    | (isr_sticky_q[IRQ_FERR]  & ~w1c[IRQ_FERR]);
      isr_sticky_q[IRQ_OVR]   <= ovr_set     | (isr_sticky_q[IRQ_OVR]   & ~w1c[IRQ_OVR]);
      isr_sticky_q[IRQ_TXOVF] <= (wr_xfer && tx_overflow)
                                             | (isr_sticky_q[IRQ_TXOVF] & ~w1c[IRQ_TXOVF]);
      isr_sticky_q[IRQ_TXE]   <= 1'b0;
      isr_sticky_q[IRQ_RXNE]  <= 1'b0;
    end
  end

  wire [NUM_IRQ-1:0] isr = {isr_sticky_q[5:2], rxne_level, tx_empty};

  always_ff @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) irq <= 1'b0;
    else          irq <= |(isr & ier_q[NUM_IRQ-1:0]);
  end

  //---------------------------------------------------------------------------
  // Read mux (PRDATA is driven only during a read access phase)
  //---------------------------------------------------------------------------
  wire [31:0] status_w = {11'd0,
                          5'(rx_level),                           // [20:16]
                          3'd0,
                          5'(tx_level),                           // [12:8]
                          1'b0,
                          (tx_empty && !tx_busy),                 // [6] TX idle
                          rx_busy, tx_busy,                       // [5:4]
                          rx_full, rx_empty, tx_full, tx_empty};  // [3:0]

  always_comb begin
    PRDATA = '0;
    if (access_phase && !PWRITE) begin
      unique case (1'b1)
        sel_rxd: PRDATA = {24'd0, rx_rdata};
        sel_sta: PRDATA = status_w;
        sel_ctl: PRDATA = ctrl_q;
        sel_bau: PRDATA = baud_q;
        sel_ier: PRDATA = ier_q;
        sel_isr: PRDATA = {{(32-NUM_IRQ){1'b0}}, isr};
        sel_ffc: PRDATA = fifoctrl_q;
        sel_scr: PRDATA = scratch_q;
        sel_id : PRDATA = UART_ID_VALUE;
        sel_ver: PRDATA = UART_VERSION_VALUE;
        default: PRDATA = '0;                    // TXDATA / unmapped
      endcase
    end
  end

  //---------------------------------------------------------------------------
  // Control outputs
  //---------------------------------------------------------------------------
  assign tx_en    = ctrl_q[CTRL_TX_EN];
  assign rx_en    = ctrl_q[CTRL_RX_EN];
  assign par_en   = ctrl_q[CTRL_PAR_EN];
  assign par_odd  = ctrl_q[CTRL_PAR_ODD];
  assign stop2    = ctrl_q[CTRL_STOP2];
  assign loopback = ctrl_q[CTRL_LOOPBACK];
  assign dlen     = ctrl_q[CTRL_DLEN_LSB +: 2];
  assign baud_div = baud_q[15:0];

endmodule : apb_uart_regs
