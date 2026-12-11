//      // verilator_coverage annotation
        //=============================================================================
        //  Project     : UVM-Based Verification of an APB Peripheral with UART
        //  Author      : Rohit, RV College of Engineering (RVCE)
        //  File        : apb_uart.sv
        //  Description : Top level of the APB-UART peripheral (DUT).
        //
        //         +-------------------------------------------------------------+
        //  APB4   |  apb_uart_regs   +---------+   +---------+                  |
        //  ------>|  (CSRs, PSLVERR, |TX FIFO  |-->| uart_tx |--+---------------|--> uart_txd
        //  <------|   wait states,   |16 x 8   |   +---------+  | loopback      |
        //         |   IRQ logic)     +---------+                v               |
        //         |                  +---------+   +---------+ mux  +-------+   |
        //         |                  |RX FIFO  |<--| uart_rx |<-----| 2FF   |<--|--- uart_rxd
        //  irq <--|                  |16 x 8   |   +---------+      | sync  |   |
        //         |                  +---------+                    +-------+   |
        //         |          uart_baud_gen (16x tick) shared by TX and RX       |
        //         +-------------------------------------------------------------+
        //
        //  In loopback mode the TX serial stream is routed internally to the
        //  receiver and the external uart_txd pin is held in the idle (mark) state.
        //=============================================================================
        module apb_uart
          import apb_uart_pkg::*;
        #(
          parameter int FIFO_DEPTH  = 16,
          parameter int WAIT_STATES = 0
        ) (
          // APB4 slave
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
          // UART serial pins
 000614   output logic        uart_txd,
 000563   input  logic        uart_rxd,
          // interrupt
 000011   output logic        irq
        );
        
          localparam int AW = $clog2(FIFO_DEPTH);
        
          //---------------------------------------------------------------------------
          // Internal wires
          //---------------------------------------------------------------------------
 000018   logic        tx_en, rx_en, par_en, par_odd, stop2, loopback;
 000015   logic [1:0]  dlen;
 000016   logic [15:0] baud_div;
 000001   logic        tx_flush, rx_flush;
 047636   logic        tick16;
        
 000252   logic        txf_push, txf_pop, txf_full, txf_empty;
 000283   logic [7:0]  txf_wdata, txf_rdata;
 000249   logic [AW:0] txf_level;
        
 000222   logic        rxf_push, rxf_pop, rxf_full, rxf_empty;
 000122   logic [7:0]  rxf_wdata, rxf_rdata;
 000221   logic [AW:0] rxf_level;
        
 000712   logic        tx_line, tx_busy, rx_busy;
 000004   logic        perr_set, ferr_set, ovr_set;
 000661   logic        rxd_meta, rxd_sync, rx_in;
        
          // Debug / waveform visibility (observed in the waveform, not used by logic)
          /* verilator lint_off UNUSEDSIGNAL */
 000342   uart_state_e tx_state, rx_state;
 000074   logic [7:0]  tx_char, rx_char;
 000854   logic [2:0]  tx_bit_idx, rx_bit_idx;
          /* verilator lint_on UNUSEDSIGNAL */
        
          //---------------------------------------------------------------------------
          // APB register block
          //---------------------------------------------------------------------------
          apb_uart_regs #(
            .WAIT_STATES (WAIT_STATES),
            .FIFO_AW     (AW)
          ) u_regs (
            .PCLK, .PRESETn, .PSEL, .PENABLE, .PWRITE, .PADDR, .PWDATA, .PSTRB,
            .PRDATA, .PREADY, .PSLVERR,
            .tx_en, .rx_en, .par_en, .par_odd, .stop2, .loopback, .dlen, .baud_div,
            .tx_flush, .rx_flush,
            .tx_push  (txf_push),  .tx_wdata (txf_wdata), .tx_full (txf_full),
            .tx_empty (txf_empty), .tx_level (txf_level),
            .rx_pop   (rxf_pop),   .rx_rdata (rxf_rdata), .rx_full (rxf_full),
            .rx_empty (rxf_empty), .rx_level (rxf_level),
            .tx_busy, .rx_busy, .perr_set, .ferr_set, .ovr_set,
            .irq
          );
        
          //---------------------------------------------------------------------------
          // Baud generator (runs while either direction is enabled)
          //---------------------------------------------------------------------------
          uart_baud_gen u_baud (
            .clk    (PCLK),
            .rst_n  (PRESETn),
            .enable (tx_en | rx_en),
            .div    (baud_div),
            .tick16 (tick16)
          );
        
          //---------------------------------------------------------------------------
          // FIFOs
          //---------------------------------------------------------------------------
          sync_fifo #(.WIDTH(8), .DEPTH(FIFO_DEPTH)) u_tx_fifo (
            .clk (PCLK), .rst_n (PRESETn), .flush (tx_flush),
            .push (txf_push), .wdata (txf_wdata),
            .pop  (txf_pop),  .rdata (txf_rdata),
            .full (txf_full), .empty (txf_empty), .level (txf_level)
          );
        
          sync_fifo #(.WIDTH(8), .DEPTH(FIFO_DEPTH)) u_rx_fifo (
            .clk (PCLK), .rst_n (PRESETn), .flush (rx_flush),
            .push (rxf_push), .wdata (rxf_wdata),
            .pop  (rxf_pop),  .rdata (rxf_rdata),
            .full (rxf_full), .empty (rxf_empty), .level (rxf_level)
          );
        
          //---------------------------------------------------------------------------
          // Transmitter
          //---------------------------------------------------------------------------
          uart_tx u_tx (
            .clk (PCLK), .rst_n (PRESETn), .tick16,
            .tx_en, .dlen, .par_en, .par_odd, .stop2,
            .fifo_empty (txf_empty), .fifo_rdata (txf_rdata), .fifo_pop (txf_pop),
            .txd (tx_line), .busy (tx_busy),
            .state (tx_state), .cur_char (tx_char), .bit_idx (tx_bit_idx)
          );
        
          //---------------------------------------------------------------------------
          // RX input: 2-flop synchroniser + loopback mux
          //---------------------------------------------------------------------------
 454457   always_ff @(posedge PCLK or negedge PRESETn) begin
 454357     if (!PRESETn) begin
 000100       rxd_meta <= 1'b1;
 000100       rxd_sync <= 1'b1;
 454357     end else begin
 454357       rxd_meta <= uart_rxd;
 454357       rxd_sync <= rxd_meta;
            end
          end
        
 410607   assign rx_in    = loopback ? tx_line : rxd_sync;
 410607   assign uart_txd = loopback ? 1'b1    : tx_line;
        
          //---------------------------------------------------------------------------
          // Receiver
          //---------------------------------------------------------------------------
          uart_rx u_rx (
            .clk (PCLK), .rst_n (PRESETn), .tick16,
            .rx_en, .dlen, .par_en, .par_odd,
            .rx_in,
            .fifo_full (rxf_full), .fifo_push (rxf_push), .fifo_wdata (rxf_wdata),
            .perr_set, .ferr_set, .ovr_set,
            .busy (rx_busy),
            .state (rx_state), .rx_char (rx_char), .bit_idx (rx_bit_idx)
          );
        
        endmodule : apb_uart
        
