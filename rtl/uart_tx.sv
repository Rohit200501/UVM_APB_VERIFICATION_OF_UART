//=============================================================================
//  Project     : UVM-Based Verification of an APB Peripheral with UART
//  Author      : Rohit, RV College of Engineering (RVCE)
//  File        : uart_tx.sv
//  Description : UART transmitter.
//                Frame : 1 start bit (0), 5..8 data bits (LSB first),
//                        optional even/odd parity, 1 or 2 stop bits (1).
//                Each bit lasts exactly 16 baud ticks. A new frame always
//                starts on a tick so bit timing is exact.
//                The frame format is latched at the start of every frame,
//                so CTRL may be changed safely while a frame is in flight.
//=============================================================================
module uart_tx
  import apb_uart_pkg::*;
(
  input  logic        clk,
  input  logic        rst_n,
  input  logic        tick16,
  // configuration (from CTRL)
  input  logic        tx_en,
  input  logic [1:0]  dlen,        // 0:5 1:6 2:7 3:8 data bits
  input  logic        par_en,
  input  logic        par_odd,
  input  logic        stop2,
  // TX FIFO interface (first-word-fall-through)
  input  logic        fifo_empty,
  input  logic [7:0]  fifo_rdata,
  output logic        fifo_pop,
  // serial output
  output logic        txd,
  // status / debug
  output logic        busy,
  output uart_state_e state,
  output logic [7:0]  cur_char,    // byte currently on the wire (ASCII)
  output logic [2:0]  bit_idx
);

  logic [7:0] shreg;
  logic [3:0] tick_cnt;
  logic [2:0] last_bit;            // number of data bits - 1 (latched)
  logic       par_en_q, stop2_q;
  logic       parity_bit;
  logic       stop_idx;

  // Pop the next byte exactly on a baud tick while idle
  assign fifo_pop = (state == UART_IDLE) && tx_en && !fifo_empty && tick16;
  assign busy     = (state != UART_IDLE);

  // Mask the byte to the configured data length before computing parity
  logic [7:0] data_masked;
  always_comb begin
    case (dlen)
      2'd0:    data_masked = {3'b000, fifo_rdata[4:0]};
      2'd1:    data_masked = {2'b00,  fifo_rdata[5:0]};
      2'd2:    data_masked = {1'b0,   fifo_rdata[6:0]};
      default: data_masked = fifo_rdata;
    endcase
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state      <= UART_IDLE;
      txd        <= 1'b1;
      shreg      <= '0;
      cur_char   <= '0;
      tick_cnt   <= '0;
      bit_idx    <= '0;
      last_bit   <= 3'd7;
      par_en_q   <= 1'b0;
      stop2_q    <= 1'b0;
      parity_bit <= 1'b0;
      stop_idx   <= 1'b0;
    end else begin
      case (state)
        //---------------------------------------------------------------
        UART_IDLE: begin
          txd <= 1'b1;
          if (fifo_pop) begin
            shreg      <= data_masked;
            cur_char   <= data_masked;
            last_bit   <= {1'b0, dlen} + 3'd4;
            par_en_q   <= par_en;
            stop2_q    <= stop2;
            // even parity: XOR of data; odd parity: inverted XOR
`ifdef BUG_TX_PARITY
            parity_bit <= (^data_masked) ^ ~par_odd;  // injected bug
`else
            parity_bit <= (^data_masked) ^ par_odd;
`endif
            tick_cnt   <= '0;
            bit_idx    <= '0;
            stop_idx   <= 1'b0;
            txd        <= 1'b0;                 // start bit
            state      <= UART_START;
          end
        end
        //---------------------------------------------------------------
        UART_START: if (tick16) begin
          if (tick_cnt == 4'd15) begin
            tick_cnt <= '0;
            txd      <= shreg[0];               // first data bit (LSB)
            shreg    <= shreg >> 1;
            state    <= UART_DATA;
          end else begin
            tick_cnt <= tick_cnt + 4'd1;
          end
        end
        //---------------------------------------------------------------
        UART_DATA: if (tick16) begin
          if (tick_cnt == 4'd15) begin
            tick_cnt <= '0;
            if (bit_idx == last_bit) begin
              if (par_en_q) begin
                txd   <= parity_bit;
                state <= UART_PARITY;
              end else begin
                txd   <= 1'b1;
                state <= UART_STOP;
              end
            end else begin
              bit_idx <= bit_idx + 3'd1;
              txd     <= shreg[0];
              shreg   <= shreg >> 1;
            end
          end else begin
            tick_cnt <= tick_cnt + 4'd1;
          end
        end
        //---------------------------------------------------------------
        UART_PARITY: if (tick16) begin
          if (tick_cnt == 4'd15) begin
            tick_cnt <= '0;
            txd      <= 1'b1;
            state    <= UART_STOP;
          end else begin
            tick_cnt <= tick_cnt + 4'd1;
          end
        end
        //---------------------------------------------------------------
        UART_STOP: if (tick16) begin
          if (tick_cnt == 4'd15) begin
            tick_cnt <= '0;
            if (stop2_q && !stop_idx) begin
              stop_idx <= 1'b1;                 // second stop bit
            end else begin
              state    <= UART_IDLE;
            end
          end else begin
            tick_cnt <= tick_cnt + 4'd1;
          end
        end
        //---------------------------------------------------------------
        /* verilator coverage_off */
        default: state <= UART_IDLE;            // unreachable
        /* verilator coverage_on */
      endcase
    end
  end

endmodule : uart_tx
