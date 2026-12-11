# APB-UART Register Map

*Rohit, RVCE: UVM-Based Verification of an APB Peripheral with UART*

* Bus: AMBA APB4, 12-bit address, 32-bit data, `PSTRB` byte strobes.
* All registers are 32 bits wide and word aligned. Reserved bits read as 0 and ignore writes.
* Every access is checked for `PSLVERR`; the rules are in the last section.

---

## 0x000 TXDATA (write-only)

| Bits | Field | Access | Reset | Description |
|------|-------|--------|-------|-------------|
| 7:0 | DATA | WO | – | Byte pushed into the TX FIFO. Needs `PSTRB[0]=1`. Bits above the configured data length are ignored. |
| 31:8 | – | – | – | reserved |

Reading TXDATA returns 0 with `PSLVERR=1`. Writing it while the TX FIFO is full returns `PSLVERR=1`, discards the byte, and sets `ISR.TXOVF`.

## 0x004 RXDATA (read-only, volatile)

| Bits | Field | Access | Reset | Description |
|------|-------|--------|-------|-------------|
| 7:0 | DATA | RO | 0x00 | Oldest received byte; the read pops it from the RX FIFO. Returns 0 when the FIFO is empty. |

## 0x008 STATUS (read-only, volatile). Reset 0x0000_0045

| Bit(s) | Field | Description |
|--------|-------|-------------|
| 0 | TX_EMPTY | TX FIFO empty |
| 1 | TX_FULL | TX FIFO full (16 entries) |
| 2 | RX_EMPTY | RX FIFO empty |
| 3 | RX_FULL | RX FIFO full (16 entries) |
| 4 | TX_BUSY | transmitter is shifting a frame |
| 5 | RX_BUSY | receiver is inside a frame |
| 6 | TX_IDLE | TX FIFO empty **and** transmitter idle (all data sent) |
| 12:8 | TX_LEVEL | number of bytes in the TX FIFO (0..16) |
| 20:16 | RX_LEVEL | number of bytes in the RX FIFO (0..16) |

## 0x00C CTRL (read-write). Reset 0x0000_0300

| Bit(s) | Field | Reset | Description |
|--------|-------|-------|-------------|
| 0 | TX_EN | 0 | enable the transmitter |
| 1 | RX_EN | 0 | enable the receiver |
| 2 | PAR_EN | 0 | parity bit present |
| 3 | PAR_ODD | 0 | 0 = even parity, 1 = odd parity |
| 4 | STOP2 | 0 | 0 = 1 stop bit, 1 = 2 stop bits |
| 5 | LOOPBACK | 0 | route TX to RX internally; `uart_txd` held at 1 |
| 9:8 | DLEN | 3 | data bits: 0 = 5, 1 = 6, 2 = 7, 3 = 8 |

The transmitter and receiver latch the frame format at the start of each frame.

## 0x010 BAUD (read-write). Reset 0x0000_001A

| Bits | Field | Reset | Description |
|------|-------|-------|-------------|
| 15:0 | DIV | 26 | 16× tick every (DIV+1) PCLK cycles. Bit time = 16 × (DIV+1) PCLK |

`baud = f_PCLK / (16 × (DIV + 1))`

| f_PCLK | DIV | Baud | Error |
|--------|-----|------|-------|
| 50 MHz | 26 | 115 741 | +0.47 % vs 115200 |
| 50 MHz | 53 | 57 870 | +0.47 % vs 57600 |
| 50 MHz | 325 | 9 586 | −0.15 % vs 9600 |
| 50 MHz | 1 | 1 562 500 | (simulation speed) |

## 0x014 IER (read-write). Reset 0x0000_0000

Same bit layout as ISR. `irq = |(ISR & IER)` (registered).

## 0x018 ISR (read / write-1-to-clear). Reset 0x0000_0001

| Bit | Field | Type | Set when |
|-----|-------|------|----------|
| 0 | TXE | level, RO | TX FIFO is empty |
| 1 | RXNE | level, RO | RX FIFO level ≥ FIFOCTRL.RX_THRESH (a threshold of 0 counts as 1) |
| 2 | PERR | sticky, W1C | a byte arrived with a wrong parity bit |
| 3 | FERR | sticky, W1C | a byte arrived with stop bit = 0 |
| 4 | OVR | sticky, W1C | a byte arrived while the RX FIFO was full (byte lost) |
| 5 | TXOVF | sticky, W1C | TXDATA written while the TX FIFO was full |

If a set event and a W1C clear happen in the same cycle, the set wins.

## 0x01C FIFOCTRL (read-write). Reset 0x0000_0100

| Bit(s) | Field | Description |
|--------|-------|-------------|
| 0 | TX_FLUSH | write 1 to empty the TX FIFO (self-clearing, reads 0) |
| 1 | RX_FLUSH | write 1 to empty the RX FIFO (self-clearing, reads 0) |
| 11:8 | RX_THRESH | RXNE threshold (reset 1) |

## 0x020 SCRATCH (read-write). Reset 0

A free 32-bit register, used for bus and PSTRB testing. The RAL model splits it into 4 byte fields so the predictor follows partial writes.

## 0x024 ID (read-only). 0x5256_4345 = "RVCE"

## 0x028 VERSION (read-only). 0x0001_0000 = v1.0

---

## PSLVERR rules

| Access | PSLVERR |
|--------|---------|
| `PADDR[1:0] != 0` (misaligned) | 1 |
| address > 0x028 (unmapped) | 1 |
| write to RXDATA, STATUS, ID, VERSION | 1 (no effect) |
| read of TXDATA | 1 (PRDATA = 0) |
| write to TXDATA while the TX FIFO is full | 1 (byte dropped, ISR.TXOVF set) |
| everything else | 0 |
