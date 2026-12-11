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
  input  logic        clk,
  input  logic        rst_n,
  input  logic        tick16,
  // configuration (from CTRL)
  input  logic        rx_en,
  input  logic [1:0]  dlen,
  input  logic        par_en,
  input  logic        par_odd,
  // serial input (already synchronised)
  input  logic        rx_in,
  // RX FIFO interface
  input  logic        fifo_full,
  output logic        fifo_push,
  output logic [7:0]  fifo_wdata,
  // error event pulses (to sticky ISR bits)
  output logic        perr_set,
  output logic        ferr_set,
  output logic        ovr_set,
  // status / debug
  output logic        busy,
  output uart_state_e state,
  output logic [7:0]  rx_char,     // last byte received (ASCII)
  output logic [2:0]  bit_idx
);

  logic [7:0] shreg;
  logic [3:0] tick_cnt;
  logic [2:0] last_bit;
  logic       par_en_q, par_odd_q;
  logic       rx_prev;
  logic [1:0] samples;             // first two of the three samples
  /* verilator lint_off UNUSEDSIGNAL */
  logic       par_rx;              // received parity bit (debug)
  /* verilator lint_on UNUSEDSIGNAL */
  logic       perr_q;

  // 2-of-3 majority of {samples[0], samples[1], rx_in}
  wire majority = (samples[0] & samples[1]) | (samples[0] & rx_in) | (samples[1] & rx_in);
  wire mid_tick = tick16 && (tick_cnt == 4'd8);   // third sample -> decide
  wire smp_tick = tick16 && (tick_cnt == 4'd6 || tick_cnt == 4'd7);

  assign busy = (state != UART_IDLE);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state      <= UART_IDLE;
      shreg      <= '0;
      tick_cnt   <= '0;
      bit_idx    <= '0;
      last_bit   <= 3'd7;
      par_en_q   <= 1'b0;
      par_odd_q  <= 1'b0;
      rx_prev    <= 1'b1;
      samples    <= 2'b11;
      par_rx     <= 1'b0;
      perr_q     <= 1'b0;
      rx_char    <= '0;
      fifo_push  <= 1'b0;
      fifo_wdata <= '0;
      perr_set   <= 1'b0;
      ferr_set   <= 1'b0;
      ovr_set    <= 1'b0;
    end else begin
      rx_prev   <= rx_in;
      fifo_push <= 1'b0;
      perr_set  <= 1'b0;
      ferr_set  <= 1'b0;
      ovr_set   <= 1'b0;

      // collect the first two oversamples of every bit
      if (smp_tick) samples <= {rx_in, samples[1]};

      if (!rx_en) begin
        state    <= UART_IDLE;
        tick_cnt <= '0;
      end else begin
        case (state)
          //-------------------------------------------------------------
          UART_IDLE: begin
            if (rx_prev && !rx_in) begin            // falling edge
              state     <= UART_START;
              tick_cnt  <= '0;
              bit_idx   <= '0;
              shreg     <= '0;
              last_bit  <= {1'b0, dlen} + 3'd4;
              par_en_q  <= par_en;
              par_odd_q <= par_odd;
              perr_q    <= 1'b0;
            end
          end
          //-------------------------------------------------------------
          UART_START: if (tick16) begin
            if (mid_tick && majority) begin
              state    <= UART_IDLE;                // false start / glitch
              tick_cnt <= '0;
            end else if (tick_cnt == 4'd15) begin
              tick_cnt <= '0;
              state    <= UART_DATA;
            end else begin
              tick_cnt <= tick_cnt + 4'd1;
            end
          end
          //-------------------------------------------------------------
          UART_DATA: if (tick16) begin
            if (mid_tick) shreg[bit_idx] <= majority;
            if (tick_cnt == 4'd15) begin
              tick_cnt <= '0;
              if (bit_idx == last_bit) begin
                state <= par_en_q ? UART_PARITY : UART_STOP;
              end else begin
                bit_idx <= bit_idx + 3'd1;
              end
            end else begin
              tick_cnt <= tick_cnt + 4'd1;
            end
          end
          //-------------------------------------------------------------
          UART_PARITY: if (tick16) begin
            if (mid_tick) begin
              par_rx <= majority;
              perr_q <= (majority != ((^shreg) ^ par_odd_q));
            end
            if (tick_cnt == 4'd15) begin
              tick_cnt <= '0;
              state    <= UART_STOP;
            end else begin
              tick_cnt <= tick_cnt + 4'd1;
            end
          end
          //-------------------------------------------------------------
          UART_STOP: if (tick16) begin
            if (mid_tick) begin
              // stop bit must be '1' -> otherwise framing error
              ferr_set <= !majority;
              perr_set <= perr_q;
              rx_char  <= shreg;
              if (fifo_full) begin
`ifdef BUG_RX_OVERRUN
                ovr_set <= 1'b0;                    // injected bug: overrun lost
`else
                ovr_set <= 1'b1;                    // byte lost
`endif
              end else begin
                fifo_push  <= 1'b1;
                fifo_wdata <= shreg;
              end
              tick_cnt <= '0;
              state    <= UART_IDLE;                // ready for next start
            end else begin
              tick_cnt <= tick_cnt + 4'd1;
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
