//      // verilator_coverage annotation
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
 454457   input  logic        clk,
~000010   input  logic        rst_n,
 047636   input  logic        tick16,
          // configuration (from CTRL)
 000012   input  logic        tx_en,
 000015   input  logic [1:0]  dlen,        // 0:5 1:6 2:7 3:8 data bits
 000008   input  logic        par_en,
 000010   input  logic        par_odd,
 000018   input  logic        stop2,
          // TX FIFO interface (first-word-fall-through)
 000096   input  logic        fifo_empty,
 000097   input  logic [7:0]  fifo_rdata,
 000247   output logic        fifo_pop,
          // serial output
 000712   output logic        txd,
          // status / debug
 000247   output logic        busy,
 000342   output uart_state_e state,
 000074   output logic [7:0]  cur_char,    // byte currently on the wire (ASCII)
 000854   output logic [2:0]  bit_idx
        );
        
 000521   logic [7:0] shreg;
 019560   logic [3:0] tick_cnt;
~000014   logic [2:0] last_bit;            // number of data bits - 1 (latched)
 000016   logic       par_en_q, stop2_q;
 000067   logic       parity_bit;
 000088   logic       stop_idx;
        
          // Pop the next byte exactly on a baud tick while idle
          assign fifo_pop = (state == UART_IDLE) && tx_en && !fifo_empty && tick16;
          assign busy     = (state != UART_IDLE);
        
          // Mask the byte to the configured data length before computing parity
 000097   logic [7:0] data_masked;
 454467   always_comb begin
 454467     case (dlen)
 015199       2'd0:    data_masked = {3'b000, fifo_rdata[4:0]};
 039811       2'd1:    data_masked = {2'b00,  fifo_rdata[5:0]};
 038361       2'd2:    data_masked = {1'b0,   fifo_rdata[6:0]};
 361096       default: data_masked = fifo_rdata;
            endcase
          end
        
 454457   always_ff @(posedge clk or negedge rst_n) begin
 454357     if (!rst_n) begin
 000100       state      <= UART_IDLE;
 000100       txd        <= 1'b1;
 000100       shreg      <= '0;
 000100       cur_char   <= '0;
 000100       tick_cnt   <= '0;
 000100       bit_idx    <= '0;
 000100       last_bit   <= 3'd7;
 000100       par_en_q   <= 1'b0;
 000100       stop2_q    <= 1'b0;
 000100       parity_bit <= 1'b0;
 000100       stop_idx   <= 1'b0;
 454357     end else begin
 454357       case (state)
                //---------------------------------------------------------------
 053653         UART_IDLE: begin
 053653           txd <= 1'b1;
 053406           if (fifo_pop) begin
 000247             shreg      <= data_masked;
 000247             cur_char   <= data_masked;
 000247             last_bit   <= {1'b0, dlen} + 3'd4;
 000247             par_en_q   <= par_en;
 000247             stop2_q    <= stop2;
                    // even parity: XOR of data; odd parity: inverted XOR
        `ifdef BUG_TX_PARITY
                    parity_bit <= (^data_masked) ^ ~par_odd;  // injected bug
        `else
 000247             parity_bit <= (^data_masked) ^ par_odd;
        `endif
 000247             tick_cnt   <= '0;
 000247             bit_idx    <= '0;
 000247             stop_idx   <= 1'b0;
 000247             txd        <= 1'b0;                 // start bit
 000247             state      <= UART_START;
                  end
                end
                //---------------------------------------------------------------
 040176         UART_START: if (tick16) begin
 003705           if (tick_cnt == 4'd15) begin
 000247             tick_cnt <= '0;
 000247             txd      <= shreg[0];               // first data bit (LSB)
 000247             shreg    <= shreg >> 1;
 000247             state    <= UART_DATA;
 003705           end else begin
 003705             tick_cnt <= tick_cnt + 4'd1;
                  end
                end
                //---------------------------------------------------------------
 305920         UART_DATA: if (tick16) begin
 026520           if (tick_cnt == 4'd15) begin
 001768             tick_cnt <= '0;
 001521             if (bit_idx == last_bit) begin
 000152               if (par_en_q) begin
 000095                 txd   <= parity_bit;
 000095                 state <= UART_PARITY;
 000152               end else begin
 000152                 txd   <= 1'b1;
 000152                 state <= UART_STOP;
                      end
 001521             end else begin
 001521               bit_idx <= bit_idx + 3'd1;
 001521               txd     <= shreg[0];
 001521               shreg   <= shreg >> 1;
                    end
 026520           end else begin
 026520             tick_cnt <= tick_cnt + 4'd1;
                  end
                end
                //---------------------------------------------------------------
 007296         UART_PARITY: if (tick16) begin
 001425           if (tick_cnt == 4'd15) begin
 000095             tick_cnt <= '0;
 000095             txd      <= 1'b1;
 000095             state    <= UART_STOP;
 001425           end else begin
 001425             tick_cnt <= tick_cnt + 4'd1;
                  end
                end
                //---------------------------------------------------------------
 047312         UART_STOP: if (tick16) begin
 005025           if (tick_cnt == 4'd15) begin
 000335             tick_cnt <= '0;
 000247             if (stop2_q && !stop_idx) begin
 000088               stop_idx <= 1'b1;                 // second stop bit
 000247             end else begin
 000247               state    <= UART_IDLE;
                    end
 005025           end else begin
 005025             tick_cnt <= tick_cnt + 4'd1;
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
        
