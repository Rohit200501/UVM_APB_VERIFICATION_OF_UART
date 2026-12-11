//=============================================================================
//  Project     : UVM-Based Verification of an APB Peripheral with UART
//  Author      : Rohit, RV College of Engineering (RVCE)
//  File        : apb_uart_sva.sv
//  Description : SystemVerilog Assertions, bound onto the DUT (see tb_top).
//                * AMBA APB4 protocol rules (master + slave side)
//                * UART line idle / loopback rules
//                Failures are reported with $error so they also count as
//                simulator errors in the regression summary.
//=============================================================================
module apb_uart_sva (
  input logic        PCLK,
  input logic        PRESETn,
  input logic        PSEL,
  input logic        PENABLE,
  input logic        PWRITE,
  input logic [11:0] PADDR,
  input logic [31:0] PWDATA,
  input logic [3:0]  PSTRB,
  input logic [31:0] PRDATA,
  input logic        PREADY,
  input logic        PSLVERR,
  input logic        uart_txd,
  input logic        uart_rxd,
  input logic        irq
);

  default clocking cb_sva @(posedge PCLK); endclocking
  default disable iff (!PRESETn);

  //------------------------------------------------------------------ APB ---
  // A1: SETUP phase is always followed by an ACCESS phase
  property p_setup_to_access;
    (PSEL && !PENABLE) |=> (PSEL && PENABLE);
  endproperty
  A1_SETUP_TO_ACCESS: assert property (p_setup_to_access)
    else $error("[SVA][APB] SETUP phase not followed by ACCESS phase");

  // A2: PENABLE is only asserted while PSEL is asserted
  A2_PENABLE_NEEDS_PSEL: assert property (PENABLE |-> PSEL)
    else $error("[SVA][APB] PENABLE high without PSEL");

  // A3: Address/control/data stable while the slave inserts wait states
  property p_stable_during_wait;
    (PSEL && PENABLE && !PREADY) |=>
      ($stable(PADDR) && $stable(PWRITE) && $stable(PWDATA) && $stable(PSTRB)
       && PSEL && PENABLE);
  endproperty
  A3_STABLE_DURING_WAIT: assert property (p_stable_during_wait)
    else $error("[SVA][APB] signals changed during wait state");

  // A4: Address/control stable from SETUP into ACCESS
  property p_stable_setup_access;
    (PSEL && !PENABLE) |=> ($stable(PADDR) && $stable(PWRITE) && $stable(PWDATA));
  endproperty
  A4_STABLE_SETUP_ACCESS: assert property (p_stable_setup_access)
    else $error("[SVA][APB] address/control changed between SETUP and ACCESS");

  // A5: PENABLE drops after a completed transfer
  A5_PENABLE_DEASSERT: assert property ((PSEL && PENABLE && PREADY) |=> !PENABLE)
    else $error("[SVA][APB] PENABLE not de-asserted after transfer");

  // A6: PSLVERR is only valid in the last cycle of a transfer
  A6_PSLVERR_TIMING: assert property (PSLVERR |-> (PSEL && PENABLE && PREADY))
    else $error("[SVA][APB] PSLVERR outside the completing ACCESS cycle");

  // A7: APB4 - PSTRB must be zero for read transfers
  A7_PSTRB_READ_ZERO: assert property ((PSEL && !PWRITE) |-> (PSTRB == 4'b0000))
    else $error("[SVA][APB] PSTRB non-zero during a read");

  // A8: The slave never stalls for more than 15 cycles
  A8_NO_HANG: assert property ((PSEL && PENABLE && !PREADY) |-> ##[1:15] PREADY)
    else $error("[SVA][APB] PREADY stuck low");

  //----------------------------------------------------------------- UART ---
  // U1: the TX line comes out of reset in the idle (mark = 1) state
  property p_txd_idle_after_reset;
    $rose(PRESETn) |-> uart_txd;
  endproperty
  U1_TXD_IDLE_AFTER_RESET: assert property (@(posedge PCLK) p_txd_idle_after_reset)
    else $error("[SVA][UART] TXD not idle after reset");

  //-------------------------------------------------------------- Covers ---
  C1_WRITE_XFER : cover property (PSEL && PENABLE && PREADY &&  PWRITE);
  C2_READ_XFER  : cover property (PSEL && PENABLE && PREADY && !PWRITE);
  C3_SLVERR     : cover property (PSEL && PENABLE && PREADY && PSLVERR);
  C4_IRQ_RISE   : cover property ($rose(irq));
  C5_BACK2BACK  : cover property ((PSEL && PENABLE && PREADY) ##1 (PSEL && !PENABLE));

endmodule : apb_uart_sva
