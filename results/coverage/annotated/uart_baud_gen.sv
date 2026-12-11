//      // verilator_coverage annotation
        //=============================================================================
        //  Project     : UVM-Based Verification of an APB Peripheral with UART
        //  Author      : Rohit, RV College of Engineering (RVCE)
        //  File        : uart_baud_gen.sv
        //  Description : 16x oversampling baud-rate tick generator.
        //                tick16 pulses once every (div+1) PCLK cycles, so one UART
        //                bit lasts 16*(div+1) PCLK cycles.
        //                  baud = f_PCLK / (16 * (div + 1))
        //                  e.g. 50 MHz, div = 26  ->  115 741 Bd (0.47 % error)
        //=============================================================================
        module uart_baud_gen (
 454457   input  logic        clk,
~000010   input  logic        rst_n,
 000011   input  logic        enable,
 000016   input  logic [15:0] div,
 047636   output logic        tick16
        );
        
~216055   logic [15:0] cnt;
        
 454457   always_ff @(posedge clk or negedge rst_n) begin
 000100     if (!rst_n) begin
 000100       cnt    <= '0;
 000100       tick16 <= 1'b0;
 002756     end else if (!enable) begin
 002756       cnt    <= '0;
 002756       tick16 <= 1'b0;
        `ifdef BUG_BAUD
            end else if (cnt >= div - 16'd1) begin             // injected bug: off-by-one
        `else
 403965     end else if (cnt >= div) begin
        `endif
 047636       cnt    <= '0;
 047636       tick16 <= 1'b1;
 403965     end else begin
 403965       cnt    <= cnt + 16'd1;
 403965       tick16 <= 1'b0;
            end
          end
        
        endmodule : uart_baud_gen
        
