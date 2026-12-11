//      // verilator_coverage annotation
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
 454457   input  logic        PCLK,
~000010   input  logic        PRESETn,
 005071   input  logic        PSEL,
 006874   input  logic        PENABLE,
 000615   input  logic        PWRITE,
 000540   input  logic [11:0] PADDR,
 000283   input  logic [31:0] PWDATA,
 000615   input  logic [3:0]  PSTRB,
 005489   output logic [31:0] PRDATA,
 006874   output logic        PREADY,
 000022   output logic        PSLVERR,
          // control outputs
 000012   output logic        tx_en,
 000010   output logic        rx_en,
 000008   output logic        par_en,
 000010   output logic        par_odd,
 000018   output logic        stop2,
 000003   output logic        loopback,
 000015   output logic [1:0]  dlen,
 000016   output logic [15:0] baud_div,
 000001   output logic        tx_flush,
 000001   output logic        rx_flush,
          // TX FIFO write port
 000252   output logic        tx_push,
 000283   output logic [7:0]  tx_wdata,
 000010   input  logic        tx_full,
 000096   input  logic        tx_empty,
 000249   input  logic [FIFO_AW:0] tx_level,
          // RX FIFO read port
 000219   output logic        rx_pop,
 000122   input  logic [7:0]  rx_rdata,
 000001   input  logic        rx_full,
 000213   input  logic        rx_empty,
 000221   input  logic [FIFO_AW:0] rx_level,
          // engine status
 000247   input  logic        tx_busy,
 000225   input  logic        rx_busy,
 000004   input  logic        perr_set,
 000002   input  logic        ferr_set,
 000002   input  logic        ovr_set,
          // interrupt
 000011   output logic        irq
        );
        
          //---------------------------------------------------------------------------
          // Registers
          //---------------------------------------------------------------------------
~000018   logic [31:0] ctrl_q, baud_q, ier_q, fifoctrl_q, scratch_q;
~000004   logic [NUM_IRQ-1:0] isr_sticky_q;   // only PERR/FERR/OVR/TXOVF are used
        
          //---------------------------------------------------------------------------
          // APB phase decode + wait-state generation
          //---------------------------------------------------------------------------
 006874   wire access_phase = PSEL & PENABLE;
%000000   logic [3:0] ws_cnt;
        
 454457   always_ff @(posedge PCLK or negedge PRESETn) begin
 000100     if (!PRESETn)                     ws_cnt <= '0;
~454357     else if (access_phase && !PREADY) ws_cnt <= ws_cnt + 4'd1;
 454357     else                              ws_cnt <= '0;
          end
        
          assign PREADY = access_phase && (ws_cnt == 4'(WAIT_STATES));
        
 006874   wire xfer     = access_phase && PREADY;   // transfer completes this cycle
 000740   wire wr_xfer  = xfer &&  PWRITE;
 006134   wire rd_xfer  = xfer && !PWRITE;
        
          //---------------------------------------------------------------------------
          // Address decode
          //---------------------------------------------------------------------------
 000011   wire aligned  = (PADDR[1:0] == 2'b00);
 000228   wire sel_txd  = aligned && (PADDR == ADDR_TXDATA);
 000221   wire sel_rxd  = aligned && (PADDR == ADDR_RXDATA);
 000514   wire sel_sta  = aligned && (PADDR == ADDR_STATUS);
 000059   wire sel_ctl  = aligned && (PADDR == ADDR_CTRL);
 000059   wire sel_bau  = aligned && (PADDR == ADDR_BAUD);
 000014   wire sel_ier  = aligned && (PADDR == ADDR_IER);
 000016   wire sel_isr  = aligned && (PADDR == ADDR_ISR);
 000005   wire sel_ffc  = aligned && (PADDR == ADDR_FIFOCTRL);
 000042   wire sel_scr  = aligned && (PADDR == ADDR_SCRATCH);
 000005   wire sel_id   = aligned && (PADDR == ADDR_ID);
 000004   wire sel_ver  = aligned && (PADDR == ADDR_VERSION);
 000011   wire mapped   = sel_txd | sel_rxd | sel_sta | sel_ctl | sel_bau | sel_ier |
                          sel_isr | sel_ffc | sel_scr | sel_id  | sel_ver;
        `ifdef BUG_RO_WRITE
          wire read_only = sel_rxd | sel_id | sel_ver;            // injected bug: STATUS writable
        `else
 000306   wire read_only = sel_rxd | sel_sta | sel_id | sel_ver;
        `endif
        
          // Byte-strobe expansion
 000615   wire [31:0] bmask = {{8{PSTRB[3]}}, {8{PSTRB[2]}}, {8{PSTRB[1]}}, {8{PSTRB[0]}}};
        
 000472   function automatic logic [31:0] apply_wr(input logic [31:0] old_v,
                                                   input logic [31:0] new_v,
                                                   input logic [31:0] bm,
                                                   input logic [31:0] wmask);
 000472     logic [31:0] m;
 000472     m = bm & wmask;
 000472     return (old_v & ~m) | (new_v & m);
          endfunction
        
          //---------------------------------------------------------------------------
          // Error response
          //---------------------------------------------------------------------------
 000011   wire tx_overflow = sel_txd && PWRITE && PSTRB[0] && tx_full;
 000022   wire slv_err     = !mapped
                           || (PWRITE  && read_only)
                           || (!PWRITE && sel_txd)
                           || tx_overflow;
        
          assign PSLVERR = xfer && slv_err;
        
          //---------------------------------------------------------------------------
          // Register writes
          //---------------------------------------------------------------------------
 000732   wire wr_ok = wr_xfer && !slv_err;
        
 454457   always_ff @(posedge PCLK or negedge PRESETn) begin
 000100     if (!PRESETn) begin
 000100       ctrl_q     <= CTRL_RESET;
 000100       baud_q     <= BAUD_RESET;
 000100       ier_q      <= IER_RESET;
 000100       fifoctrl_q <= FIFOCTRL_RESET;
 000100       scratch_q  <= SCRATCH_RESET;
 453625     end else if (wr_ok) begin
 000611       if (sel_ctl) ctrl_q     <= apply_wr(ctrl_q,     PWDATA, bmask, CTRL_WMASK);
 000611       if (sel_bau) baud_q     <= apply_wr(baud_q,     PWDATA, bmask, BAUD_WMASK);
 000656       if (sel_ier) ier_q      <= apply_wr(ier_q,      PWDATA, bmask, IER_WMASK);
 000728       if (sel_ffc) fifoctrl_q <= apply_wr(fifoctrl_q, PWDATA, bmask, FIFOCTRL_WMASK);
 000582       if (sel_scr) scratch_q  <= apply_wr(scratch_q,  PWDATA, bmask, 32'hFFFF_FFFF);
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
~454457   wire [3:0] rx_thresh     = (fifoctrl_q[11:8] == 4'd0) ? 4'd1 : fifoctrl_q[11:8];
 000203   wire       rxne_level    = (32'(rx_level) >= 32'(rx_thresh));
~1883502   wire [NUM_IRQ-1:0] w1c   = (wr_ok && sel_isr && PSTRB[0]) ? PWDATA[NUM_IRQ-1:0] : '0;
        
 454457   always_ff @(posedge PCLK or negedge PRESETn) begin
 454357     if (!PRESETn) begin
 000100       isr_sticky_q <= '0;
 454357     end else begin
              // set has priority over clear in the same cycle
 454357       isr_sticky_q[IRQ_PERR]  <= perr_set    | (isr_sticky_q[IRQ_PERR]  & ~w1c[IRQ_PERR]);
 454357       isr_sticky_q[IRQ_FERR]  <= ferr_set    | (isr_sticky_q[IRQ_FERR]  & ~w1c[IRQ_FERR]);
 454357       isr_sticky_q[IRQ_OVR]   <= ovr_set     | (isr_sticky_q[IRQ_OVR]   & ~w1c[IRQ_OVR]);
 454357       isr_sticky_q[IRQ_TXOVF] <= (wr_xfer && tx_overflow)
 454357                                              | (isr_sticky_q[IRQ_TXOVF] & ~w1c[IRQ_TXOVF]);
 454357       isr_sticky_q[IRQ_TXE]   <= 1'b0;
 454357       isr_sticky_q[IRQ_RXNE]  <= 1'b0;
            end
          end
        
 000203   wire [NUM_IRQ-1:0] isr = {isr_sticky_q[5:2], rxne_level, tx_empty};
        
 454457   always_ff @(posedge PCLK or negedge PRESETn) begin
 454357     if (!PRESETn) irq <= 1'b0;
 454357     else          irq <= |(isr & ier_q[NUM_IRQ-1:0]);
          end
        
          //---------------------------------------------------------------------------
          // Read mux (PRDATA is driven only during a read access phase)
          //---------------------------------------------------------------------------
~000249   wire [31:0] status_w = {11'd0,
                                  5'(rx_level),                           // [20:16]
                                  3'd0,
                                  5'(tx_level),                           // [12:8]
                                  1'b0,
                                  (tx_empty && !tx_busy),                 // [6] TX idle
                                  rx_busy, tx_busy,                       // [5:4]
                                  rx_full, rx_empty, tx_full, tx_empty};  // [3:0]
        
 1883576   always_comb begin
 1883576     PRDATA = '0;
 1832231     if (access_phase && !PWRITE) begin
 051345       unique case (1'b1)
 002134         sel_rxd: PRDATA = {24'd0, rx_rdata};
 045524         sel_sta: PRDATA = status_w;
 000661         sel_ctl: PRDATA = ctrl_q;
 000661         sel_bau: PRDATA = baud_q;
 000661         sel_ier: PRDATA = ier_q;
 000133         sel_isr: PRDATA = {{(32-NUM_IRQ){1'b0}}, isr};
 000010         sel_ffc: PRDATA = fifoctrl_q;
 001455         sel_scr: PRDATA = scratch_q;
 000038         sel_id : PRDATA = UART_ID_VALUE;
 000030         sel_ver: PRDATA = UART_VERSION_VALUE;
 000038         default: PRDATA = '0;                    // TXDATA / unmapped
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
        
