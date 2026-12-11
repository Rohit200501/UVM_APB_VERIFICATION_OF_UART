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
  input  logic        clk,
  input  logic        rst_n,
  input  logic        enable,
  input  logic [15:0] div,
  output logic        tick16
);

  logic [15:0] cnt;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cnt    <= '0;
      tick16 <= 1'b0;
    end else if (!enable) begin
      cnt    <= '0;
      tick16 <= 1'b0;
`ifdef BUG_BAUD
    end else if (cnt >= div - 16'd1) begin             // injected bug: off-by-one
`else
    end else if (cnt >= div) begin
`endif
      cnt    <= '0;
      tick16 <= 1'b1;
    end else begin
      cnt    <= cnt + 16'd1;
      tick16 <= 1'b0;
    end
  end

endmodule : uart_baud_gen
