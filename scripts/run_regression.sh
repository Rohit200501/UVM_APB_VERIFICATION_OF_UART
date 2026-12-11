#!/usr/bin/env bash
#==============================================================================
#  Project : UVM-Based Verification of an APB Peripheral with UART
#  Author  : Rohit, RV College of Engineering (RVCE)
#  File    : scripts/run_regression.sh
#  Usage   : run_regression.sh <sim_binary> <seed> <wave_ext|none> <test>...
#            (normally called by 'make regress')
#==============================================================================
set -u

SIM_BIN="$1"; SEED="$2"; WAVE_EXT="$3"; shift 3
TESTS=("$@")
LOG_DIR=sim/logs
WAVE_DIR=sim/waves
mkdir -p "$LOG_DIR" "$WAVE_DIR"

GREEN=$'\e[32m'; RED=$'\e[31m'; BOLD=$'\e[1m'; RST=$'\e[0m'
pass=0; fail=0
summary=()

printf "\n${BOLD}APB-UART UVM regression  |  Rohit, RVCE  |  seed %s${RST}\n\n" "$SEED"

for t in "${TESTS[@]}"; do
  log="$LOG_DIR/$t.log"
  if [ "$WAVE_EXT" = "none" ]; then wave_arg="+NOWAVES"; else wave_arg="+WAVE=$WAVE_DIR/$t.$WAVE_EXT"; fi
  cov_arg=""
  if [ "${COV:-0}" = "1" ]; then mkdir -p "${COV_DIR:-sim/cov}"; cov_arg="+verilator+coverage+file+${COV_DIR:-sim/cov}/$t.dat"; fi
  start=$(date +%s.%N)
  "$SIM_BIN" +UVM_TESTNAME="$t" +UVM_VERBOSITY=UVM_LOW +verilator+seed+"$SEED" \
             +UVM_NO_RELNOTES "$wave_arg" $cov_arg > "$log" 2>&1
  end=$(date +%s.%N)
  dur=$(awk -v a="$start" -v b="$end" 'BEGIN{printf "%.1f", b-a}')
  errs=$(grep -E "^UVM_ERROR :" "$log" | awk '{print $3}')
  fats=$(grep -E "^UVM_FATAL :" "$log" | awk '{print $3}')
  simt=$(grep -oE "\\\$finish at [0-9.]+[a-z]+" "$log" | awk '{print $3}')
  sva=$(grep -c "\[SVA\]" "$log")
  if grep -q "TEST PASSED" "$log" && [ "$sva" = "0" ]; then
    status="${GREEN}PASS${RST}"; pass=$((pass+1))
  else
    status="${RED}FAIL${RST}"; fail=$((fail+1))
  fi
  line=$(printf "%-28s %b   errors=%-3s fatals=%-3s sva=%-3s sim=%-10s wall=%ss" \
         "$t" "$status" "${errs:-?}" "${fats:-?}" "$sva" "${simt:-?}" "$dur")
  echo "  $line"
  summary+=("$line")
done

printf "\n${BOLD}  %d passed, %d failed (of %d)${RST}\n" "$pass" "$fail" "${#TESTS[@]}"

{
  echo "APB-UART UVM regression - seed $SEED - $(date)"
  for l in "${summary[@]}"; do echo "$l" | sed 's/\x1b\[[0-9;]*m//g'; done
  echo "$pass passed, $fail failed"
} > "$LOG_DIR/regression_summary.txt"
echo "  summary: $LOG_DIR/regression_summary.txt"

[ "$fail" -eq 0 ]
