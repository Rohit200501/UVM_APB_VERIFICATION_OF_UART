# Results

Every file here was produced by the code in this repository, with Verilator 5.054, UVM 2020-3.2 and seed 1.

| Path | Content | Reproduce with |
|---|---|---|
| `regression_ws0.txt` | PASS/FAIL table of the 10 tests, DUT with 0 APB wait states | `make regress` |
| `regression_ws2.txt` | the same regression with 2 APB wait states | `make regress WAIT_STATES=2` |
| `bug_hunt.txt` | the 5 injected RTL bugs and the test that caught each one | `make bug_hunt` |
| `logs/<test>.log` | UVM log of every test (UVM_LOW), including the scoreboard and coverage summaries | `make run TEST=<test> VERBOSITY=UVM_LOW` |
| `waves/uart_rohit_rvce_test.fst` | waveform of the default "Rohit RVCE" test | `make run WAVES=fst` |
| `coverage/coverage_summary.txt` | merged coverage: line, toggle, branch, covergroup, cover properties | `make cov` |
| `coverage/html/index.html` | lcov HTML report of RTL code coverage | `make cov` (needs lcov) |
| `coverage/annotated/` | RTL source annotated with hit counts (`%000000` = never hit) | `make cov` |
| `coverage/merged.info` | merged coverage in lcov format | `make cov` |
| `coverage/coverage_closure.csv` | cumulative coverage after each test (data for `docs/images/coverage_closure.png`) | merge the per-test `.dat` files in order with `verilator_coverage` |

Open the waveform without building anything (run this from the repository root):

```bash
gtkwave results/waves/uart_rohit_rvce_test.fst waves/apb_uart.gtkw
```

In FST files the FSM state is shown as a number: 0 = IDLE, 1 = START, 2 = DATA, 3 = PARITY, 4 = STOP.
