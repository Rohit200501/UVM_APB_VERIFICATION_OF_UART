# Verification Plan: APB-UART

*Rohit, RVCE: UVM-Based Verification of an APB Peripheral with UART*

## 1. Scope

The DUT is `rtl/apb_uart.sv` with its submodules. Everything reachable through the APB4 port and the `uart_txd`/`uart_rxd`/`irq` pins is in scope. The internal FIFOs and FSMs are checked through the external behaviour, and code coverage is collected on them.

## 2. Verification environment

| Layer | Components |
|-------|-----------|
| Signal | `apb_if`, `uart_if` (clocking blocks), SVA bound to the DUT |
| Command | APB agent (driver/monitor), UART agent (driver, TX monitor, RX monitor) |
| Functional | RAL model + predictor, scoreboard with reference model, coverage collector |
| Scenario | virtual sequencer, virtual sequences (firmware-style API) |
| Test | 10 tests derived from `uart_base_test` |

## 3. Feature → test → check matrix

| # | Feature | Stimulus (test) | Check | Coverage |
|---|---------|-----------------|-------|----------|
| F1 | Reset values of all registers | reg_reset | `uvm_reg_hw_reset_seq` + directed | cg_apb read bins |
| F2 | RW registers hold every bit | reg_access | `uvm_reg_bit_bash_seq`, walking 1s, patterns | cg_apb write bins |
| F3 | Reserved bits read 0 | reg_access | mirror check after writing all 1s | – |
| F4 | PSTRB byte lanes | reg_access (`apb_strobe_seq`) | read-back per byte lane | cg_apb.cp_strb |
| F5 | PSLVERR rules (5 cases) | reg_access (`apb_illegal_access_seq`), fifo_overflow | scoreboard `expected_slverr()`, sequence | cg_apb.cx_dir_resp |
| F6 | APB protocol | all tests | SVA A1–A8 | SVA covers C1–C5 |
| F7 | APB wait states | `make regress WAIT_STATES=2` | SVA A3/A8, driver/monitor | apb item wait_cycles |
| F8 | TX data path, 8N1 @ 115200 | rohit_rvce | scoreboard TX compare, monitor parity/stop | cg_frame |
| F9 | RX data path | rohit_rvce, random | scoreboard RX compare (FIFO model) | cg_frame dir=RX |
| F10 | 5/6/7/8 data bits × N/E/O × 1/2 stop | format_sweep, random | scoreboard + monitor | cg_frame.cx_format (24 bins) |
| F11 | Baud divisor | baud_sweep (DIV 1…325) | data integrity at every rate | cg_frame.cp_baud |
| F12 | Back-to-back frames | baud_sweep (idle 0), fifo_overflow | data integrity | – |
| F13 | Parity error detection | error_inject | ISR.PERR, irq, data still delivered | cg_irq.cp_perr, cg_frame.cp_perr |
| F14 | Framing error detection | error_inject | ISR.FERR, irq | cg_irq.cp_ferr |
| F15 | W1C clearing + interrupt masking | error_inject, interrupt | ISR after W1C, irq pin | cg_irq |
| F16 | TX FIFO full / overflow | fifo_overflow, interrupt | STATUS.TX_FULL, level 16, PSLVERR, ISR.TXOVF | cg_irq.cp_txovf |
| F17 | RX FIFO full / overrun | fifo_overflow | STATUS.RX_FULL, ISR.OVR, first 16 bytes kept | cg_irq.cp_ovr |
| F18 | FIFO flush | fifo_overflow | STATUS empty, nothing transmitted | – |
| F19 | TXE interrupt | interrupt | irq follows TX FIFO empty | cg_irq.cp_txe |
| F20 | RXNE threshold | interrupt | irq only at level ≥ 3 | cg_irq.cp_rxne |
| F21 | Loopback | loopback | RX = TX, external TXD idle | cg_ctrl.cp_loopback |
| F22 | ID = "RVCE" | rohit_rvce, reg_* | scoreboard ID check, RAL mirror | – |
| F23 | RX glitch / false-start rejection | error_inject (1/4-bit pulse) | RX FIFO stays empty, no error flags | code coverage of uart_rx START branch |
| F24 | Corner data values 0x00 / 0xFF / 0x55 / 0xAA | random | scoreboard + directed compare | cg_frame.cp_data ZERO / ALL_ONES |

## 4. Completion criteria

* All 10 tests pass with seeds 1..N, with WAIT_STATES = 0 and 2.
* Zero SVA failures.
* Functional coverage: every bin of every covergroup is hit across the regression.
* RTL code coverage reviewed (`make cov`); every unhit line is either covered by a new test or explained.
* Bug hunt: all 5 injected bugs are detected.

## 5. Waveform demonstration

`uart_rohit_rvce_test` produces a waveform where the string **"Rohit RVCE"** can be read (ASCII radix) on `tb_top.banner_name`, `apb.wr_text`, `uart.tx_text`, `uart.rx_text` and `apb.rd_text`. The README, section 9, describes each signal.
