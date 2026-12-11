//      // verilator_coverage annotation
        //=============================================================================
        //  Project     : UVM-Based Verification of an APB Peripheral with UART
        //  Author      : Rohit, RV College of Engineering (RVCE)
        //  File        : uart_rx.sv
        //  Description : UART receiver with 16x oversampling.
        //                * 2-flop synchroniser is in the top level (rx_in is clean).
        //                * Start bit detected on a 1->0 edge, then re-validated at
        //                  mid-bit (false-start / glitch rejection).
        //                * Every bit is sampled three times (ticks 6,7,8 of 0..15)
        //                  and a 2-of-3 majority vote is taken (noise immunity).
        //                * Checks parity (if enabled) and the first stop bit.
        //                * The byte is pushed at the middle of the stop bit so the
        //                  receiver is ready for a back-to-back start bit.
        //                * FIFO full on push -> byte dropped, overrun flagged.
        //=============================================================================
        module uart_rx
          import apb_uart_pkg::*;
        (
 454457   input  logic        clk,
~000010   input  logic        rst_n,
 047636   input  logic        tick16,
          // configuration (from CTRL)
 000010   input  logic        rx_en,
 000015   input  logic [1:0]  dlen,
 000008   input  logic        par_en,
 000010   input  logic        par_odd,
          // serial input (already synchronised)
 000661   input  logic        rx_in,
          // RX FIFO interface
 000001   input  logic        fifo_full,
 000222   output logic        fifo_push,
 000063   output logic [7:0]  fifo_wdata,
          // error event pulses (to sticky ISR bits)
 000004   output logic        perr_set,
 000002   output logic        ferr_set,
 000002   output logic        ovr_set,
          // status / debug
 000225   output logic        busy,
 000306   output uart_state_e state,
 000064   output logic [7:0]  rx_char,     // last byte received (ASCII)
 000777   output logic [2:0]  bit_idx
        );
        
 000131   logic [7:0] shreg;
 016188   logic [3:0] tick_cnt;
~000014   logic [2:0] last_bit;
 000008   logic       par_en_q, par_odd_q;
 000661   logic       rx_prev;
 000659   logic [1:0] samples;             // first two of the three samples
          /* verilator lint_off UNUSEDSIGNAL */
 000021   logic       par_rx;              // received parity bit (debug)
          /* verilator lint_on UNUSEDSIGNAL */
 000004   logic       perr_q;
        
          // 2-of-3 majority of {samples[0], samples[1], rx_in}
 000659   wire majority = (samples[0] & samples[1]) | (samples[0] & rx_in) | (samples[1] & rx_in);
 002136   wire mid_tick = tick16 && (tick_cnt == 4'd8);   // third sample -> decide
 004272   wire smp_tick = tick16 && (tick_cnt == 4'd6 || tick_cnt == 4'd7);
        
          assign busy = (state != UART_IDLE);
        
 454457   always_ff @(posedge clk or negedge rst_n) begin
 454357     if (!rst_n) begin
 000100       state      <= UART_IDLE;
 000100       shreg      <= '0;
 000100       tick_cnt   <= '0;
 000100       bit_idx    <= '0;
 000100       last_bit   <= 3'd7;
 000100       par_en_q   <= 1'b0;
 000100       par_odd_q  <= 1'b0;
 000100       rx_prev    <= 1'b1;
 000100       samples    <= 2'b11;
 000100       par_rx     <= 1'b0;
 000100       perr_q     <= 1'b0;
 000100       rx_char    <= '0;
 000100       fifo_push  <= 1'b0;
 000100       fifo_wdata <= '0;
 000100       perr_set   <= 1'b0;
 000100       ferr_set   <= 1'b0;
 000100       ovr_set    <= 1'b0;
 454357     end else begin
 454357       rx_prev   <= rx_in;
 454357       fifo_push <= 1'b0;
 454357       perr_set  <= 1'b0;
 454357       ferr_set  <= 1'b0;
 454357       ovr_set   <= 1'b0;
        
              // collect the first two oversamples of every bit
 450085       if (smp_tick) samples <= {rx_in, samples[1]};
        
 441262       if (!rx_en) begin
 013095         state    <= UART_IDLE;
 013095         tick_cnt <= '0;
 441262       end else begin
 441262         case (state)
                  //-------------------------------------------------------------
 094281           UART_IDLE: begin
 094056             if (rx_prev && !rx_in) begin            // falling edge
 000225               state     <= UART_START;
 000225               tick_cnt  <= '0;
 000225               bit_idx   <= '0;
 000225               shreg     <= '0;
 000225               last_bit  <= {1'b0, dlen} + 3'd4;
 000225               par_en_q  <= par_en;
 000225               par_odd_q <= par_odd;
 000225               perr_q    <= 1'b0;
                    end
                  end
                  //-------------------------------------------------------------
 036544           UART_START: if (tick16) begin
 000001             if (mid_tick && majority) begin
 000001               state    <= UART_IDLE;                // false start / glitch
 000001               tick_cnt <= '0;
 003368             end else if (tick_cnt == 4'd15) begin
 000224               tick_cnt <= '0;
 000224               state    <= UART_DATA;
 003368             end else begin
 003368               tick_cnt <= tick_cnt + 4'd1;
                    end
                  end
                  //-------------------------------------------------------------
 283744           UART_DATA: if (tick16) begin
 024090             if (mid_tick) shreg[bit_idx] <= majority;
 024090             if (tick_cnt == 4'd15) begin
 001606               tick_cnt <= '0;
 001382               if (bit_idx == last_bit) begin
 000224                 state <= par_en_q ? UART_PARITY : UART_STOP;
 001382               end else begin
 001382                 bit_idx <= bit_idx + 3'd1;
                      end
 024090             end else begin
 024090               tick_cnt <= tick_cnt + 4'd1;
                    end
                  end
                  //-------------------------------------------------------------
 005840           UART_PARITY: if (tick16) begin
 001215             if (mid_tick) begin
 000081               par_rx <= majority;
 000081               perr_q <= (majority != ((^shreg) ^ par_odd_q));
                    end
 001215             if (tick_cnt == 4'd15) begin
 000081               tick_cnt <= '0;
 000081               state    <= UART_STOP;
 001215             end else begin
 001215               tick_cnt <= tick_cnt + 4'd1;
                    end
                  end
                  //-------------------------------------------------------------
 020853           UART_STOP: if (tick16) begin
 001792             if (mid_tick) begin
                      // stop bit must be '1' -> otherwise framing error
 000224               ferr_set <= !majority;
 000224               perr_set <= perr_q;
 000224               rx_char  <= shreg;
 000222               if (fifo_full) begin
        `ifdef BUG_RX_OVERRUN
                        ovr_set <= 1'b0;                    // injected bug: overrun lost
        `else
 000002                 ovr_set <= 1'b1;                    // byte lost
        `endif
 000222               end else begin
 000222                 fifo_push  <= 1'b1;
 000222                 fifo_wdata <= shreg;
                      end
 000224               tick_cnt <= '0;
 000224               state    <= UART_IDLE;                // ready for next start
 001792             end else begin
 001792               tick_cnt <= tick_cnt + 4'd1;
                    end
                  end
                  //-------------------------------------------------------------
                  /* verilator coverage_off */
                  default: state <= UART_IDLE;          // unreachable
                  /* verilator coverage_on */
                endcase
              end
            end
          end
        
        endmodule : uart_rx
        
