# UVM-Based Verification of an APB Peripheral with UART

**Open-source UVM verification of an AMBA APB4 UART peripheral, using Verilator 5.054 and UVM 2020-3.2 on Linux**

![Verilator](https://img.shields.io/badge/simulator-Verilator%205.054-blue)
![UVM](https://img.shields.io/badge/UVM-2020--3.2%20(IEEE%201800.2)-blueviolet)
![Tests](https://img.shields.io/badge/tests-10%2F10%20passing-brightgreen)
![Functional coverage](https://img.shields.io/badge/functional%20coverage-100%25-brightgreen)
![Line coverage](https://img.shields.io/badge/line%20coverage-98.1%25-green)
![Bugs caught](https://img.shields.io/badge/injected%20bugs%20caught-5%2F5-brightgreen)

SoC Experiential Learning, Department of Electronics and Communication Engineering, **R V College of Engineering (RVCE), Bengaluru**

| Authors | |
|---|---|
| Pruthvi Raj R | pruthvirajr.ec23@rvce.edu.in |
| Rohit N Katti | rohitnkatti.ec23@rvce.edu.in |
| Vishwanatha K M | vishwanathakm.ec23@rvce.edu.in |
| Dr. Veenadivya K (guide) | veenadivyak@rvce.edu.in |

![The string "Rohit RVCE" travelling through the DUT, captured in GTKWave](docs/images/wave_rohit_rvce.png)
*The default test in GTKWave: the CPU writes "Rohit RVCE" over APB, it leaves on the UART TX pin, the UVM driver sends it back on the RX pin, and the CPU reads it back.*

---

## Highlights

- **The design (DUT):** a synthesizable UART behind an **AMBA APB4** slave port. It supports PSTRB, wait states and PSLVERR, and has 16-deep TX/RX FIFOs, 5–8 data bits, none/even/odd parity, 1 or 2 stop bits, 16× oversampling with a 3-sample majority vote, 6 interrupt sources and loopback.
- **The UVM testbench:**
  - an APB agent and a UART agent
  - a **register model (RAL)** with explicit prediction and check-on-read
  - a **scoreboard with a FIFO reference model**
  - **4 covergroups**
  - **SVA** APB protocol checks
  - virtual sequences and **10 tests**
- **Fully open source:** Verilator, GTKWave and lcov. One `make` command builds and runs everything.
- **Results:**
  - 10/10 tests pass, with 0 and with 2 APB wait states
  - 100% functional coverage, 100% branch coverage, 98.1% line coverage
  - **all 5 injected RTL bugs caught**
- **Write-ups:** a 5-page [IEEE conference paper](docs/paper/UVM_APB_UART_Verification_RVCE_IEEE.pdf) and a 26-slide [presentation](docs/presentation/UVM_APB_UART_Verification_RVCE.pptx) are included.

---

## Contents

1. [Quick start](#1-quick-start)
2. [Repository layout](#2-repository-layout)
3. [Installing the tools](#3-installing-the-tools)
4. [The design under test](#4-the-design-under-test)
5. [The UVM testbench](#5-the-uvm-testbench)
6. [Tests](#6-tests)
7. [Results](#7-results)
8. [Waveforms: seeing "Rohit RVCE"](#8-waveforms-seeing-rohit-rvce)
9. [Make targets and options](#9-make-targets-and-options)
10. [Notes on UVM with Verilator](#10-notes-on-uvm-with-verilator)
11. [Troubleshooting](#11-troubleshooting)

---

## 1. Quick start

```bash
git clone https://github.com/<your-username>/apb-uart-uvm-verilator.git
cd apb-uart-uvm-verilator
./setup/install_tools.sh     # one time: packages + Verilator 5.054 + UVM (about 15-30 min)
make                         # build (about 1-3 min) and run the "Rohit RVCE" test
make wave                    # open the waveform in GTKWave (text signals already in ASCII)
make regress                 # run all 10 tests
```

You can look at the result before installing anything: open the reference waveform in [`results/waves/`](results/waves) with
`gtkwave results/waves/uart_rohit_rvce_test.fst waves/apb_uart.gtkw`.

---

## 2. Repository layout

```
apb-uart-uvm-verilator/
├── Makefile                 build / run / regress / cov / bug_hunt / wave
├── rtl/                     DESIGN UNDER TEST (SystemVerilog)
│   ├── apb_uart.sv          top level
│   ├── apb_uart_regs.sv     APB4 slave, registers, PSLVERR, wait states, IRQ
│   ├── uart_tx.sv           transmitter FSM
│   ├── uart_rx.sv           receiver FSM (16x oversampling, majority vote)
│   ├── uart_baud_gen.sv     16x baud tick generator
│   ├── sync_fifo.sv         FIFO (first-word fall-through)
│   └── apb_uart_pkg.sv      register offsets, reset values, bit positions
├── tb/                      UVM TESTBENCH
│   ├── interfaces/          apb_if, uart_if (clocking blocks + ASCII debug signals)
│   ├── assertions/          APB protocol SVA, bound to the DUT
│   ├── apb_agent/           sequence item, driver, monitor, agent, bus sequences
│   ├── uart_agent/          config, item, driver, monitor, agent, sequences
│   ├── ral/                 UVM register model + reg2apb adapter
│   ├── env/                 scoreboard, coverage, virtual sequencer, environment
│   ├── seq/                 virtual sequences ("firmware" API)
│   ├── tests/               base test + 10 tests
│   ├── top/tb_top.sv        clock/reset, DUT, interfaces, run_test, waveform dump
│   ├── files.f              compile order
│   └── coverage.vlt         restricts code coverage to rtl/
├── waves/                   GTKWave layout (.gtkw), FSM-name filter, zoom scripts
├── scripts/                 run_regression.sh, bug_hunt.sh
├── setup/install_tools.sh   installs packages, builds Verilator, fetches UVM
├── results/                 results produced by this code (see results/README.md)
└── docs/
    ├── register_map.md      bit-level register description
    ├── verification_plan.md features -> tests -> checks -> coverage
    ├── images/              waveform screenshots, coverage chart
    ├── paper/               IEEE conference paper (PDF + LaTeX source)
    └── presentation/        project presentation (.pptx)
```

---

## 3. Installing the tools

```bash
./setup/install_tools.sh
```

The script does three things:
1. It installs packages with `apt`, `dnf` or `pacman`: g++, make, autoconf, flex, bison, help2man, perl, python3, **z3**, lz4 and GTKWave.
2. It builds **Verilator v5.054** from GitHub into `./tools/verilator`, without touching your system.
3. It clones **UVM 2020-3.2** (`chipsalliance/uvm-verilator`, branch `uvm-2020-3.2-vlt`) into `./tools/uvm`.

Options:

| Variable | Effect |
|---|---|
| `USE_SYSTEM_VERILATOR=1` | reuse a Verilator **≥ 5.052** that is already on your `PATH` |
| `SKIP_APT=1` | skip package installation (no sudo) |
| `JOBS=8` | parallel jobs for the Verilator build |

> **Why Verilator ≥ 5.052?** That release is the first with official support for UVM 2020-3.2. Older versions, such as the 5.020 shipped with Ubuntu 24.04, cannot compile UVM.
> **Why z3?** Verilator uses the Z3 solver for constrained `randomize()`.

Manual alternative:

```bash
git clone --depth 1 -b v5.054 https://github.com/verilator/verilator && cd verilator
autoconf && ./configure --prefix=$HOME/verilator && make -j$(nproc) && make install && cd ..
git clone --depth 1 -b uvm-2020-3.2-vlt https://github.com/chipsalliance/uvm-verilator uvm
make VERILATOR=$HOME/verilator/bin/verilator UVM_HOME=$PWD/uvm/src
```

---

## 4. The design under test

```
         +-------------------------------------------------------------+
  APB4   |  apb_uart_regs   +---------+   +---------+                  |
  ------>|  (CSRs, PSLVERR, |TX FIFO  |-->| uart_tx |--+---------------|--> uart_txd
  <------|   wait states,   |16 x 8   |   +---------+  | loopback      |
         |   IRQ logic)     +---------+                v               |
         |                  +---------+   +---------+ mux  +-------+   |
         |                  |RX FIFO  |<--| uart_rx |<-----| 2FF   |<--|--- uart_rxd
  irq <--|                  |16 x 8   |   +---------+      | sync  |   |
         |                  +---------+                    +-------+   |
         |          uart_baud_gen (16x tick) shared by TX and RX       |
         +-------------------------------------------------------------+
```

| Offset | Register | Access | Contents |
|---:|---|:---:|---|
| 0x000 | TXDATA | WO | byte into the TX FIFO (PSLVERR if full) |
| 0x004 | RXDATA | RO | byte from the RX FIFO |
| 0x008 | STATUS | RO | empty/full, busy, idle, FIFO levels (reset 0x45) |
| 0x00C | CTRL | RW | TX_EN, RX_EN, PAR_EN, PAR_ODD, STOP2, LOOPBACK, DLEN[9:8] (reset 0x300) |
| 0x010 | BAUD | RW | DIV[15:0]; baud = f<sub>PCLK</sub> / (16 × (DIV+1)); reset 26 → 115 200 Bd @ 50 MHz |
| 0x014 | IER | RW | interrupt enables |
| 0x018 | ISR | RO/W1C | TXE, RXNE (level); PERR, FERR, OVR, TXOVF (sticky) |
| 0x01C | FIFOCTRL | RW | TX/RX flush, RX threshold |
| 0x020 | SCRATCH | RW | 32-bit scratch register |
| 0x024 | ID | RO | `0x52564345` = **"RVCE"** |
| 0x028 | VERSION | RO | `0x00010000` |

**PSLVERR** is returned for:
- an unmapped or misaligned address
- a write to a read-only register
- a read of TXDATA
- a TXDATA write while the TX FIFO is full

Full bit tables are in [`docs/register_map.md`](docs/register_map.md).

---

## 5. The UVM testbench

```
 tb_top: 50 MHz clock, reset, apb_if, uart_if, DUT + bound SVA, run_test()
 └── uart_base_test → uart_env
      ├── apb_agt   sequencer → driver → apb_if → DUT        monitor → sb, cov, predictor
      ├── uart_agt  sequencer → driver → uart_rxd             tx_mon (TXD), rx_mon (RXD)
      ├── regmodel  uart_reg_block ← uvm_reg_predictor ← APB monitor   (check-on-read)
      ├── sb        scoreboard: TX queue, 16-deep RX FIFO model, loopback, PSLVERR prediction
      ├── cov       cg_apb, cg_frame, cg_irq, cg_ctrl
      └── vsqr      virtual sequencer → virtual sequences
```

- **APB driver:** runs IDLE → SETUP → ACCESS, waits on PREADY, and returns PRDATA/PSLVERR to the register layer.
- **UART driver:** produces clock-accurate frames and can inject parity errors, framing errors and ¼-bit glitches.
- **UART monitors:** two instances, one on TXD and one on RXD. Each samples every bit in its middle and checks parity and the stop bit.
- **Register model:** describes all 11 registers. It is updated by explicit prediction, every read is compared with the mirror, and the UVM built-in `hw_reset` and `bit_bash` sequences run on it.
- **Scoreboard:**
  - Every TXDATA byte must appear on TXD.
  - Every frame sent on RXD must be read back in order. A full FIFO model drops bytes on overrun, as the DUT should.
  - PSLVERR is predicted for every access.
- **SVA:** 8 APB rules (A1–A8), 1 UART rule (U1) and 5 cover properties.

---

## 6. Tests

| Test | What it checks |
|---|---|
| `uart_rohit_rvce_test` *(default)* | reads ID ("RVCE"); full-duplex **"Rohit RVCE"** at 115200 8N1 |
| `uart_reg_reset_test` | `uvm_reg_hw_reset_seq` + directed reset values |
| `uart_reg_access_test` | `uvm_reg_bit_bash_seq`, patterns, all 16 PSTRB combinations, 10 illegal accesses → PSLVERR |
| `uart_loopback_test` | internal loopback, TXD held idle |
| `uart_format_sweep_test` | all 24 frame formats (5–8 bits × N/E/O × 1/2 stop), both directions |
| `uart_baud_sweep_test` | DIV = 1 … 325 (down to 9600 Bd), back-to-back frames |
| `uart_error_inject_test` | parity/framing errors, ¼-bit glitch, ISR, irq, W1C, masking |
| `uart_fifo_overflow_test` | FIFO full, TX overflow, RX overrun, flush |
| `uart_interrupt_test` | TXE, RXNE with threshold, TXOVF |
| `uart_random_test` | constrained-random formats and traffic, corner bytes 0x00/0xFF/0x55/0xAA |

---

## 7. Results

All results come from this code (Verilator 5.054, seed 1). Logs and summaries are in [`results/`](results).

### Regression

| Test | Result | UVM errors | SVA failures | Simulated time | Wall time | With 2 wait states |
|---|:---:|---:|---:|---:|---:|:---:|
| `uart_rohit_rvce_test` | **PASS** | 0 | 0 | 960 µs | 6.3s | PASS |
| `uart_reg_reset_test` | **PASS** | 0 | 0 | 10 µs | 0.1s | PASS |
| `uart_reg_access_test` | **PASS** | 0 | 0 | 35 µs | 0.9s | PASS |
| `uart_loopback_test` | **PASS** | 0 | 0 | 886 µs | 5.8s | PASS |
| `uart_format_sweep_test` | **PASS** | 0 | 0 | 750 µs | 6.0s | PASS |
| `uart_baud_sweep_test` | **PASS** | 0 | 0 | 4 ms | 16.4s | PASS |
| `uart_error_inject_test` | **PASS** | 0 | 0 | 322 µs | 1.6s | PASS |
| `uart_fifo_overflow_test` | **PASS** | 0 | 0 | 511 µs | 2.6s | PASS |
| `uart_interrupt_test` | **PASS** | 0 | 0 | 585 µs | 2.6s | PASS |
| `uart_random_test` | **PASS** | 0 | 0 | 1 ms | 10.3s | PASS |

*Wall times are from a 2-core cloud machine with `OPT=-O0`.*

The whole regression also passes with **2 APB wait states** (`make regress WAIT_STATES=2`), as shown in [`results/regression_ws2.txt`](results/regression_ws2.txt).

### Coverage (`make cov`)

| Metric | Covered | Result |
|---|---:|---:|
| Functional (covergroup bins) | 125 / 125 | **100 %** |
| SVA cover properties | 5 / 5 | **100 %** |
| RTL branch | 94 / 94 | **100 %** |
| RTL line | 51 / 52 | **98.1 %** |
| RTL toggle | 1641 / 1910 | 85.9 % |

The one unhit line is the APB wait-state counter, which `make cov WAIT_STATES=2` covers.

![Coverage closure](docs/images/coverage_closure.png)

The first coverage run found two holes: the receiver's glitch (false-start) branch, and the 0x00/0xFF data bins. Both were closed by adding a ¼-bit glitch scenario and corner-value bytes.

### Bug hunt: verifying the verifier (`make bug_hunt`)

| Injected bug | Caught by |
|---|---|
| TX parity bit inverted | `uart_format_sweep_test` |
| RX overrun flag never set | `uart_fifo_overflow_test` |
| STATUS writable (no PSLVERR) | `uart_reg_access_test` |
| Baud divisor off by one | `uart_baud_sweep_test` (also `uart_rohit_rvce_test`) |
| FIFO reports full one entry early | `uart_fifo_overflow_test` |

**Case study: the baud bug.** With the divisor off by one, every bit is 3.7 % short at 115 200 Bd. That is still inside the receiver's sampling window, so every character is decoded correctly.
- `uart_loopback_test` **passes**, because TX and RX share the same faulty clock.
- `uart_rohit_rvce_test` fails with 8 errors. The scoreboard sees each byte arrive before its stop bit.
- `uart_baud_sweep_test` fails with 65 errors. At DIV = 1 the error is 50 %.

### Error injection and interrupts

![Error injection waveform](docs/images/wave_error_inject.png)

| Bad frame | ISR | Result |
|---|---|---|
| 'P', parity error | 0x07 (PERR) | irq rises; W1C clears it within 2 clocks |
| 'F', framing error | 0x0B (FERR) | byte still delivered to RXDATA |
| 'B', both errors | 0x0F | after this, a ¼-bit glitch is rejected and a masked error keeps irq low |

---

## 8. Waveforms: seeing "Rohit RVCE"

```bash
make            # writes sim/waves/uart_rohit_rvce_test.vcd
make wave       # whole run
make wave_frame # zoom on the first character 'R'
```

`waves/apb_uart.gtkw` sets every text signal to ASCII:

| Signal | Shows |
|---|---|
| `tb_top.banner_name` | `Rohit RVCE` for the whole run |
| `apb.reg_name` | `TXDATA`, `STATUS`, `RXDATA` … for each access |
| `apb.wr_text` / `apb.rd_text` | text the CPU wrote to TXDATA / read from RXDATA |
| `uart.tx_text` / `uart.rx_text` | text decoded from TXD / sent on RXD, growing `R → Ro → … → Rohit RVCE` |
| `uart.tx_field`, `uart.tx_sample` | `START D0 … D7 PARITY STOP` per bit, and the mid-bit sample pulses |
| `dut.tx_state`, `dut.rx_state` | FSM states (`IDLE/START/DATA/PARITY/STOP` via `waves/uart_state.txt`) |

![First frame 'R' = 0x52](docs/images/wave_frame_R.png)
*'R' = 0x52 on the wire: START, D0–D7 = 0 1 0 0 1 0 1 0 (LSB first), STOP. One bit lasts 8.64 µs at 115 200 Bd.*

To do it by hand in GTKWave, right-click a signal and choose **Data Format → ASCII**. Use `make run PLUSARGS="+MSG=Hello_RVCE"` to send your own text.

---

## 9. Make targets and options

| Command | Action |
|---|---|
| `make` / `make run TEST=<name>` | build if needed, run one test |
| `make regress` | run all 10 tests and print a PASS/FAIL table |
| `make cov` | build with coverage, run all tests, merge, annotate (HTML with lcov) |
| `make bug_hunt` | rebuild once per injected bug and check that each one is caught |
| `make wave` / `make wave_frame` | open GTKWave |
| `make list` / `make lint` / `make clean` | list tests / run `verilator -Wall` on the RTL / clean |

| Option | Default | Meaning |
|---|---|---|
| `TEST` | `uart_rohit_rvce_test` | test to run |
| `SEED` | 1 | random seed |
| `VERBOSITY` | `UVM_MEDIUM` | UVM verbosity |
| `WAVES` | `vcd` | `vcd`, `fst` (about 100× smaller) or `none` |
| `WAIT_STATES` | 0 | APB wait states inserted by the DUT |
| `BUG` | – | inject one RTL bug (`TX_PARITY`, `RX_OVERRUN`, `RO_WRITE`, `BAUD`, `FIFO_FULL`) |
| `OPT` / `JOBS` | `-O0` / min(nproc,4) | C++ optimisation / parallel compile jobs |

---

## 10. Notes on UVM with Verilator

- The flow uses `--binary --timing --vpi` with the UVM DPI layer, so `+UVM_TESTNAME`, `+UVM_VERBOSITY` and the RAL built-in sequences work.
- The UVM C++ model is large. `-O0` builds in about 80 s on 2 cores. Higher optimisation needs much more RAM, so lower `JOBS` if the compiler gets killed. Each build directory is about 1 GB.
- Verilator is 2-state: X and Z are not modelled.
- Classes are not traced into waveforms. The monitors therefore copy key information into ASCII interface signals.
- UVM predicts a register field only when the byte enable of its lowest byte is set. SCRATCH is therefore modelled as four byte fields so that PSTRB partial writes are predicted correctly.

---

## 11. Troubleshooting

| Symptom | Fix |
|---|---|
| `ERROR: UVM not found` | run `./setup/install_tools.sh`, or pass `UVM_HOME=/path/to/uvm/src` |
| many `%Error` lines in `uvm_*.svh` | Verilator is too old: it must be ≥ 5.052 |
| `g++: fatal error: Killed` | out of memory: `make JOBS=1`, keep `OPT=-O0` |
| Arch: `zlib` and `zlib-ng-compat` conflict | answer **N** and keep `zlib-ng-compat`; the current script no longer requests `zlib` |
| `randomize()` / solver errors | install `z3` |
| GTKWave: `Could not initialize '(null)'` | give it the waveform too: `gtkwave sim/waves/<test>.vcd waves/apb_uart.gtkw` (or `make wave`) |
| text shows as hex | use `waves/apb_uart.gtkw` or set Data Format → ASCII |

---

## Citation

```
Pruthvi Raj R, Rohit N Katti, Vishwanatha K M, and Veenadivya K, "UVM-Based Verification of
an APB Peripheral with UART Using the Open-Source Verilator Simulator," Dept. of ECE,
R V College of Engineering, Bengaluru, India, 2026.
```

The UVM library (Apache-2.0) and Verilator (LGPL-3.0 / Artistic-2.0) are downloaded by the setup script. They are not part of this repository.
