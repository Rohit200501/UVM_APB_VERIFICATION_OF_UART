//=============================================================================
//  Project     : UVM-Based Verification of an APB Peripheral with UART
//  Author      : Rohit, RV College of Engineering (RVCE)
//  File        : apb_uart_pkg.sv
//  Description : Shared constants for the APB-UART peripheral: register
//                offsets, reset values, bit positions. Used by the RTL and
//                (indirectly) mirrored by the UVM register model.
//=============================================================================
package apb_uart_pkg;
  /* verilator lint_off UNUSEDPARAM */

  //---------------------------------------------------------------------------
  // Register map (byte offsets, 32-bit word aligned)
  //---------------------------------------------------------------------------
  localparam logic [11:0] ADDR_TXDATA   = 12'h000; // WO : push byte into TX FIFO
  localparam logic [11:0] ADDR_RXDATA   = 12'h004; // RO : pop byte from RX FIFO
  localparam logic [11:0] ADDR_STATUS   = 12'h008; // RO : FIFO levels / flags
  localparam logic [11:0] ADDR_CTRL     = 12'h00C; // RW : enables, frame format
  localparam logic [11:0] ADDR_BAUD     = 12'h010; // RW : baud divisor
  localparam logic [11:0] ADDR_IER      = 12'h014; // RW : interrupt enables
  localparam logic [11:0] ADDR_ISR      = 12'h018; // RO/W1C : interrupt status
  localparam logic [11:0] ADDR_FIFOCTRL = 12'h01C; // RW : flush + RX threshold
  localparam logic [11:0] ADDR_SCRATCH  = 12'h020; // RW : scratch register
  localparam logic [11:0] ADDR_ID       = 12'h024; // RO : "RVCE" in ASCII
  localparam logic [11:0] ADDR_VERSION  = 12'h028; // RO : IP version

  //---------------------------------------------------------------------------
  // Constant register values
  //---------------------------------------------------------------------------
  localparam logic [31:0] UART_ID_VALUE      = 32'h5256_4345; // 'R' 'V' 'C' 'E'
  localparam logic [31:0] UART_VERSION_VALUE = 32'h0001_0000; // v1.0

  //---------------------------------------------------------------------------
  // Reset values
  //---------------------------------------------------------------------------
  localparam logic [31:0] CTRL_RESET     = 32'h0000_0300; // 8 data bits, TX/RX off
  localparam logic [31:0] BAUD_RESET     = 32'h0000_001A; // 26 -> 115200 Bd @ 50 MHz
  localparam logic [31:0] IER_RESET      = 32'h0000_0000;
  localparam logic [31:0] FIFOCTRL_RESET = 32'h0000_0100; // RX threshold = 1
  localparam logic [31:0] SCRATCH_RESET  = 32'h0000_0000;

  //---------------------------------------------------------------------------
  // Write masks (reserved bits read as zero and ignore writes)
  //---------------------------------------------------------------------------
  localparam logic [31:0] CTRL_WMASK     = 32'h0000_033F;
  localparam logic [31:0] BAUD_WMASK     = 32'h0000_FFFF;
  localparam logic [31:0] IER_WMASK      = 32'h0000_003F;
  localparam logic [31:0] FIFOCTRL_WMASK = 32'h0000_0F00; // bits [1:0] are pulses

  //---------------------------------------------------------------------------
  // CTRL bit positions
  //---------------------------------------------------------------------------
  localparam int CTRL_TX_EN    = 0;
  localparam int CTRL_RX_EN    = 1;
  localparam int CTRL_PAR_EN   = 2;
  localparam int CTRL_PAR_ODD  = 3;
  localparam int CTRL_STOP2    = 4;
  localparam int CTRL_LOOPBACK = 5;
  localparam int CTRL_DLEN_LSB = 8;   // CTRL[9:8] : 0=5,1=6,2=7,3=8 data bits

  //---------------------------------------------------------------------------
  // STATUS bit positions
  //---------------------------------------------------------------------------
  localparam int ST_TX_EMPTY   = 0;
  localparam int ST_TX_FULL    = 1;
  localparam int ST_RX_EMPTY   = 2;
  localparam int ST_RX_FULL    = 3;
  localparam int ST_TX_BUSY    = 4;
  localparam int ST_RX_BUSY    = 5;
  localparam int ST_TX_IDLE    = 6;   // TX FIFO empty AND shifter idle
  localparam int ST_TXLVL_LSB  = 8;   // STATUS[12:8]
  localparam int ST_RXLVL_LSB  = 16;  // STATUS[20:16]

  //---------------------------------------------------------------------------
  // Interrupt bit positions (IER / ISR)
  //---------------------------------------------------------------------------
  localparam int IRQ_TXE   = 0; // level : TX FIFO empty
  localparam int IRQ_RXNE  = 1; // level : RX level >= threshold
  localparam int IRQ_PERR  = 2; // sticky: parity error            (W1C)
  localparam int IRQ_FERR  = 3; // sticky: framing (stop bit) error(W1C)
  localparam int IRQ_OVR   = 4; // sticky: RX FIFO overrun         (W1C)
  localparam int IRQ_TXOVF = 5; // sticky: write to full TX FIFO   (W1C)
  localparam int NUM_IRQ   = 6;

  //---------------------------------------------------------------------------
  // FSM encodings (shared so the waveform shows the same names everywhere)
  //---------------------------------------------------------------------------
  typedef enum logic [2:0] {
    UART_IDLE   = 3'd0,
    UART_START  = 3'd1,
    UART_DATA   = 3'd2,
    UART_PARITY = 3'd3,
    UART_STOP   = 3'd4
  } uart_state_e;

  /* verilator lint_on UNUSEDPARAM */
endpackage : apb_uart_pkg
