#!/usr/bin/env bash
#==============================================================================
#  Project : UVM-Based Verification of an APB Peripheral with UART
#  Author  : Rohit, RV College of Engineering (RVCE)
#  File    : scripts/bug_hunt.sh
#  Desc    : "Verify the verifier". Each entry injects one realistic RTL bug
#            (via `ifdef BUG_<name> hooks in rtl/) and runs the test that is
#            expected to expose it. A bug that is NOT detected means a hole
#            in the testbench. Called by 'make bug_hunt'.
#==============================================================================
set -u
cd "$(dirname "$0")/.."

#        BUG name       test expected to catch it         description
BUGS=(
  "TX_PARITY     uart_format_sweep_test   TX parity bit has the wrong polarity"
  "RX_OVERRUN    uart_fifo_overflow_test  RX overrun flag is never set"
  "RO_WRITE      uart_reg_access_test     STATUS register accepts writes (no PSLVERR)"
  "BAUD          uart_baud_sweep_test     baud divisor off by one"
  "FIFO_FULL     uart_fifo_overflow_test  FIFO reports full one entry early"
)

GREEN=$'\e[32m'; RED=$'\e[31m'; BOLD=$'\e[1m'; RST=$'\e[0m'
caught=0; missed=0; results=()
mkdir -p sim/logs

printf "\n${BOLD}Bug hunt: every injected bug must be detected by the UVM testbench${RST}\n\n"
for entry in "${BUGS[@]}"; do
  read -r bug test desc <<<"$entry"
  printf "  building with BUG_%-12s ... " "$bug"
  if ! make --no-print-directory build BUG="$bug" WAVES=none > "sim/logs/bug_${bug}_build.log" 2>&1; then
    printf "${RED}build failed${RST}\n"; missed=$((missed+1)); continue
  fi
  bin="sim/build_none_ws0_bug_${bug}/Vtb_top"
  log="sim/logs/bug_${bug}_${test}.log"
  "$bin" +UVM_TESTNAME="$test" +UVM_VERBOSITY=UVM_LOW +UVM_NO_RELNOTES +NOWAVES > "$log" 2>&1
  errs=$(grep -E "^UVM_ERROR :" "$log" | awk '{print $3}')
  first=$(grep -m1 -E "^UVM_ERROR [^:]" "$log" | sed -E 's/.*\] //' | cut -c1-70)
  if grep -q "TEST PASSED" "$log"; then
    printf "${RED}MISSED${RST}  (%s passed)\n" "$test"; missed=$((missed+1))
    results+=("MISSED  BUG_$bug  $desc")
  else
    printf "${GREEN}CAUGHT${RST}  by %-26s (%s errors) %s\n" "$test" "${errs:-?}" "$first"
    caught=$((caught+1))
    results+=("CAUGHT  BUG_$bug  $desc  -> $test")
  fi
  # each build is ~1 GB: remove it unless asked to keep it
  [ "${KEEP_BUILDS:-0}" = "1" ] || rm -rf "sim/build_none_ws0_bug_${bug}"
done

printf "\n${BOLD}  %d of %d injected bugs caught${RST}\n\n" "$caught" "${#BUGS[@]}"
printf "%s\n" "${results[@]}" > sim/logs/bug_hunt_summary.txt
[ "$missed" -eq 0 ]
