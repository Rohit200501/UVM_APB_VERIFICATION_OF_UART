//      // verilator_coverage annotation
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
 908914   input  logic             clk,
~000020   input  logic             rst_n,
 000002   input  logic             flush,           // synchronous clear
          // write side
 000474   input  logic             push,
 000342   input  logic [WIDTH-1:0] wdata,
          // read side
 000466   input  logic             pop,
 000207   output logic [WIDTH-1:0] rdata,
          // status
 000011   output logic             full,
 000309   output logic             empty,
 000470   output logic [AW:0]      level
        );
        
~000019   logic [WIDTH-1:0] mem [DEPTH];
 000239   logic [AW:0]      wptr, rptr;
        
 000474   wire do_push = push && !full;
 000466   wire do_pop  = pop  && !empty;
        
 908914   always_ff @(posedge clk or negedge rst_n) begin
 000200     if (!rst_n) begin
 000200       wptr <= '0;
 000200       rptr <= '0;
 908712     end else if (flush) begin
 000002       wptr <= '0;
 000002       rptr <= '0;
 908712     end else begin
 908238       if (do_push) wptr <= wptr + 1'b1;
 908246       if (do_pop)  rptr <= rptr + 1'b1;
            end
          end
        
 908914   always_ff @(posedge clk) begin
 908440     if (do_push && !flush) mem[wptr[AW-1:0]] <= wdata;
          end
        
          assign level = wptr - rptr;
        `ifdef BUG_FIFO_FULL
          assign full  = (level == DEPTH[AW:0] - 1'b1);           // injected bug: full one early
        `else
          assign full  = (level == DEPTH[AW:0]);
        `endif
          assign empty = (level == '0);
 579332   assign rdata = empty ? '0 : mem[rptr[AW-1:0]];
        
        `ifndef SYNTHESIS
          // Design-level sanity checks (simulation only)
          property p_level_in_range;
            @(posedge clk) disable iff (!rst_n) level <= DEPTH[AW:0];
          endproperty
          a_level_in_range: assert property (p_level_in_range)
            else $error("[SYNC_FIFO] level %0d exceeds DEPTH %0d", level, DEPTH);
        `endif
        
        endmodule : sync_fifo
        
