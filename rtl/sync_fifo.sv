//=============================================================================
//  Project     : UVM-Based Verification of an APB Peripheral with UART
//  Author      : Rohit, RV College of Engineering (RVCE)
//  File        : sync_fifo.sv
//  Description : Parameterised synchronous FIFO, first-word-fall-through
//                (rdata always shows the head entry when !empty).
//                Pointer width is one bit wider than the address so that
//                full/empty are unambiguous; level is exported for STATUS.
//=============================================================================
module sync_fifo #(
  parameter int WIDTH = 8,
  parameter int DEPTH = 16,                 // must be a power of two
  localparam int AW   = $clog2(DEPTH)
) (
  input  logic             clk,
  input  logic             rst_n,
  input  logic             flush,           // synchronous clear
  // write side
  input  logic             push,
  input  logic [WIDTH-1:0] wdata,
  // read side
  input  logic             pop,
  output logic [WIDTH-1:0] rdata,
  // status
  output logic             full,
  output logic             empty,
  output logic [AW:0]      level
);

  logic [WIDTH-1:0] mem [DEPTH];
  logic [AW:0]      wptr, rptr;

  wire do_push = push && !full;
  wire do_pop  = pop  && !empty;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      wptr <= '0;
      rptr <= '0;
    end else if (flush) begin
      wptr <= '0;
      rptr <= '0;
    end else begin
      if (do_push) wptr <= wptr + 1'b1;
      if (do_pop)  rptr <= rptr + 1'b1;
    end
  end

  always_ff @(posedge clk) begin
    if (do_push && !flush) mem[wptr[AW-1:0]] <= wdata;
  end

  assign level = wptr - rptr;
`ifdef BUG_FIFO_FULL
  assign full  = (level == DEPTH[AW:0] - 1'b1);           // injected bug: full one early
`else
  assign full  = (level == DEPTH[AW:0]);
`endif
  assign empty = (level == '0);
  assign rdata = empty ? '0 : mem[rptr[AW-1:0]];

`ifndef SYNTHESIS
  // Design-level sanity checks (simulation only)
  property p_level_in_range;
    @(posedge clk) disable iff (!rst_n) level <= DEPTH[AW:0];
  endproperty
  a_level_in_range: assert property (p_level_in_range)
    else $error("[SYNC_FIFO] level %0d exceeds DEPTH %0d", level, DEPTH);
`endif

endmodule : sync_fifo
