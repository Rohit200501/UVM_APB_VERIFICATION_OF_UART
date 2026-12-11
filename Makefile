#==============================================================================
#  Project : UVM-Based Verification of an APB Peripheral with UART
#  Author  : Rohit, RV College of Engineering (RVCE)
#  File    : Makefile
#
#  Quick start
#    make                         build + run the default "Rohit RVCE" test
#    make run TEST=<name>         run one test (re-uses the build)
#    make regress                 run every test, print a summary table
#    make wave                    open the default test's waveform in GTKWave
#    make wave_frame              same, zoomed onto the first UART frame
#    make cov                     regression with RTL code coverage + report
#    make bug_hunt                inject RTL bugs, prove the testbench finds them
#    make list                    list the available tests
#    make lint                    Verilator -Wall lint of the RTL
#    make clean                   remove build products
#
#  Knobs (override on the command line, e.g.  make run TEST=uart_loopback_test)
#    UVM_HOME     path to the UVM 'src' directory     (tools/uvm/src)
#    TEST         UVM test name                        (uart_rohit_rvce_test)
#    SEED         random seed                          (1)
#    VERBOSITY    UVM_NONE/LOW/MEDIUM/HIGH/FULL        (UVM_MEDIUM)
#    WAVES        vcd | fst | none                     (vcd)
#    WAIT_STATES  APB wait states inserted by the DUT  (0)
#    BUG          inject an RTL bug (see 'make bug_hunt')  (empty = none)
#    COV          1 = build with RTL code coverage     (0)
#    OPT          C++ optimisation for the model       (-O0, fastest build)
#    JOBS         parallel C++ compile jobs            (min(nproc,4))
#==============================================================================

SHELL        := /bin/bash
ROOT         := $(abspath .)

# Use the locally built Verilator if setup/install_tools.sh was run
ifneq ($(wildcard $(ROOT)/tools/verilator/bin/verilator),)
  VERILATOR  ?= $(ROOT)/tools/verilator/bin/verilator
  VERILATOR_COVERAGE ?= $(ROOT)/tools/verilator/bin/verilator_coverage
else
  VERILATOR  ?= verilator
  VERILATOR_COVERAGE ?= verilator_coverage
endif

UVM_HOME     ?= $(ROOT)/tools/uvm/src
TEST         ?= uart_rohit_rvce_test
SEED         ?= 1
VERBOSITY    ?= UVM_MEDIUM
WAVES        ?= vcd
WAIT_STATES  ?= 0
BUG          ?=
COV          ?= 0
OPT          ?= -O0
JOBS         ?= $(shell n=$$(nproc 2>/dev/null || echo 2); [ $$n -gt 4 ] && n=4; echo $$n)
PLUSARGS     ?=

TESTS := uart_rohit_rvce_test \
         uart_reg_reset_test \
         uart_reg_access_test \
         uart_loopback_test \
         uart_format_sweep_test \
         uart_baud_sweep_test \
         uart_error_inject_test \
         uart_fifo_overflow_test \
         uart_interrupt_test \
         uart_random_test

#------------------------------------------------------------------------------
# Derived settings
#------------------------------------------------------------------------------
ifeq ($(WAVES),fst)
  TRACE_FLAGS := --trace-fst --trace-structs
  WAVE_EXT    := fst
else ifeq ($(WAVES),vcd)
  TRACE_FLAGS := --trace-vcd --trace-structs
  WAVE_EXT    := vcd
else
  TRACE_FLAGS :=
  WAVE_EXT    := none
endif

BUILD_TAG    := $(WAVE_EXT)_ws$(WAIT_STATES)$(if $(BUG),_bug_$(BUG))$(if $(filter 1,$(COV)),_cov)
BUILD_DIR    := sim/build_$(BUILD_TAG)
SIM_BIN      := $(BUILD_DIR)/Vtb_top
LOG_DIR      := sim/logs
WAVE_DIR     := sim/waves
COV_DIR      := sim/cov

BUG_FLAGS    := $(if $(BUG),+define+BUG_$(BUG))
COV_FLAGS    := $(if $(filter 1,$(COV)),--coverage-line --coverage-toggle --coverage-branch --coverage-user tb/coverage.vlt)
COV_PLUSARG  := $(if $(filter 1,$(COV)),+verilator+coverage+file+$(COV_DIR)/$(TEST).dat)

# Warnings triggered by the (large) UVM library are silenced here; the RTL
# itself is linted with -Wall by 'make lint'.
VFLAGS := --binary -j $(JOBS) \
          --top-module tb_top \
          --timescale 1ns/1ps \
          --assert \
          --vpi \
          -Wno-fatal -Wno-lint -Wno-style \
          -Wno-SYMRSVDWORD -Wno-IGNOREDRETURN -Wno-CONSTRAINTIGN -Wno-ZERODLY \
          -Wno-MISINDENT -Wno-TIMESCALEMOD -Wno-REALCVT -Wno-UNSIGNED \
          -GWAIT_STATES=$(WAIT_STATES) \
          $(TRACE_FLAGS) $(BUG_FLAGS) $(COV_FLAGS) \
          --Mdir $(BUILD_DIR) \
          -CFLAGS "$(OPT) -Wno-unused -Wno-deprecated" \
          +incdir+$(UVM_HOME) \
          $(UVM_HOME)/uvm_pkg.sv \
          $(UVM_HOME)/dpi/uvm_dpi.cc \
          -f tb/files.f

SRCS := $(wildcard rtl/*.sv tb/*/*.sv tb/*/*.svh tb/files.f tb/coverage.vlt)

.PHONY: all build run regress wave wave_frame cov bug_hunt list lint clean distclean check_tools help

all: run

help:
	@sed -n '2,32p' Makefile | sed 's/^#//'

check_tools:
	@command -v $(VERILATOR) >/dev/null || { echo "ERROR: verilator not found - run ./setup/install_tools.sh"; exit 1; }
	@if [ ! -f "$(UVM_HOME)/uvm_pkg.sv" ]; then \
	  echo "ERROR: UVM not found at UVM_HOME=$(UVM_HOME)"; \
	  echo "       run ./setup/install_tools.sh  or  make UVM_HOME=/path/to/uvm/src"; \
	  exit 1; fi

#------------------------------------------------------------------------------
# Build (Verilate + C++ compile). Re-runs only when a source file changes.
#------------------------------------------------------------------------------
build: $(SIM_BIN)

$(SIM_BIN): $(SRCS) Makefile | check_tools
	@mkdir -p $(BUILD_DIR) $(LOG_DIR) $(WAVE_DIR)
	@echo "==> $$($(VERILATOR) --version)"
	@echo "==> Building $(BUILD_DIR)  (first build takes ~1-3 minutes)"
	@$(VERILATOR) $(VFLAGS) > $(LOG_DIR)/build_$(BUILD_TAG).log 2>&1 || true
	@grep -E "^%Error" $(LOG_DIR)/build_$(BUILD_TAG).log | head -20 || true
	@test -x $(SIM_BIN) || { echo "BUILD FAILED - see $(LOG_DIR)/build_$(BUILD_TAG).log"; exit 1; }
	@echo "==> Build OK: $(SIM_BIN)"

#------------------------------------------------------------------------------
# Run one test
#------------------------------------------------------------------------------
run: build
	@mkdir -p $(LOG_DIR) $(WAVE_DIR) $(COV_DIR)
	@echo "==> Running $(TEST)  (seed $(SEED))"
	@$(SIM_BIN) +UVM_TESTNAME=$(TEST) +UVM_VERBOSITY=$(VERBOSITY) \
	    +verilator+seed+$(SEED) +UVM_NO_RELNOTES $(COV_PLUSARG) \
	    $(if $(filter none,$(WAVE_EXT)),+NOWAVES,+WAVE=$(WAVE_DIR)/$(TEST).$(WAVE_EXT)) \
	    $(PLUSARGS) 2>&1 | tee $(LOG_DIR)/$(TEST).log
	@if grep -q "TEST PASSED" $(LOG_DIR)/$(TEST).log; then \
	   echo "==> $(TEST): PASSED"; \
	   echo "    log  : $(LOG_DIR)/$(TEST).log"; \
	   [ "$(WAVE_EXT)" != "none" ] && echo "    wave : $(WAVE_DIR)/$(TEST).$(WAVE_EXT)   (make wave TEST=$(TEST))"; true; \
	 else echo "==> $(TEST): FAILED   (log: $(LOG_DIR)/$(TEST).log)"; exit 1; fi

#------------------------------------------------------------------------------
# Regression (all tests)
#------------------------------------------------------------------------------
regress: build
	@COV=$(COV) COV_DIR=$(COV_DIR) ./scripts/run_regression.sh "$(SIM_BIN)" "$(SEED)" "$(WAVE_EXT)" $(TESTS)

#------------------------------------------------------------------------------
# Code coverage: build with coverage, run all tests, merge + annotate
#------------------------------------------------------------------------------
cov:
	@rm -rf $(COV_DIR); mkdir -p $(COV_DIR)
	@$(MAKE) --no-print-directory regress COV=1 WAVES=none
	@$(VERILATOR_COVERAGE) --write $(COV_DIR)/merged.dat $(COV_DIR)/*.dat
	@$(VERILATOR_COVERAGE) --write-info $(COV_DIR)/merged.info $(COV_DIR)/merged.dat
	@$(VERILATOR_COVERAGE) --annotate $(COV_DIR)/annotated --annotate-min 1 $(COV_DIR)/merged.dat | tee $(COV_DIR)/summary.txt
	@echo "==> Annotated RTL : $(COV_DIR)/annotated/   (lines starting with %000000 were never hit)"
	@if command -v genhtml >/dev/null; then \
	   genhtml -q --branch-coverage -o $(COV_DIR)/html $(COV_DIR)/merged.info && \
	   echo "==> HTML report   : $(COV_DIR)/html/index.html"; \
	 else echo "    (install lcov for an HTML report: sudo apt install lcov)"; fi

#------------------------------------------------------------------------------
# Bug hunt: every injected bug must make at least one test fail
#------------------------------------------------------------------------------
bug_hunt:
	@./scripts/bug_hunt.sh

#------------------------------------------------------------------------------
# Waveform viewer
#------------------------------------------------------------------------------
wave:
	@f=$(WAVE_DIR)/$(TEST).$(WAVE_EXT); \
	 if [ ! -f $$f ]; then echo "No waveform $$f - run 'make run TEST=$(TEST)' first"; exit 1; fi; \
	 gtkwave -S waves/zoom_full.tcl $$f waves/apb_uart.gtkw >/dev/null 2>&1 &

wave_frame:
	@f=$(WAVE_DIR)/$(TEST).$(WAVE_EXT); \
	 if [ ! -f $$f ]; then echo "No waveform $$f - run 'make run TEST=$(TEST)' first"; exit 1; fi; \
	 gtkwave -S waves/zoom_first_frame.tcl $$f waves/apb_uart.gtkw >/dev/null 2>&1 &

#------------------------------------------------------------------------------
list:
	@printf "Available tests:\n"; for t in $(TESTS); do printf "  %s\n" $$t; done

lint:
	$(VERILATOR) --lint-only -Wall -Wno-SYNCASYNCNET --timing --top-module apb_uart \
	    rtl/apb_uart_pkg.sv rtl/sync_fifo.sv rtl/uart_baud_gen.sv rtl/uart_tx.sv \
	    rtl/uart_rx.sv rtl/apb_uart_regs.sv rtl/apb_uart.sv && echo "==> RTL lint clean"

clean:
	rm -rf sim/build_* sim/logs sim/waves sim/cov

distclean: clean
	rm -rf tools
