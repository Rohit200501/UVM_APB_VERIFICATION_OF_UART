#!/usr/bin/env bash
#==============================================================================
#  Project : UVM-Based Verification of an APB Peripheral with UART
#  Author  : Rohit, RV College of Engineering (RVCE)
#  File    : setup/install_tools.sh
#
#  Installs everything needed to run the project on Linux:
#    1. OS packages   : compiler, flex/bison, z3 (constraint solver), GTKWave
#    2. Verilator     : built from source (tag v5.054) into ./tools/verilator
#                       (UVM support needs Verilator >= 5.052)
#    3. UVM library   : Accellera UVM 2020-3.2 (CHIPS Alliance Verilator
#                       branch) cloned into ./tools/uvm
#
#  Usage:   ./setup/install_tools.sh            (full install)
#           SKIP_APT=1 ./setup/install_tools.sh (no sudo / packages already there)
#           USE_SYSTEM_VERILATOR=1 ...          (use verilator from PATH if new enough)
#  Env:     VERILATOR_TAG (v5.054)  UVM_BRANCH (uvm-2020-3.2-vlt)  JOBS (nproc)
#==============================================================================
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOOLS="$ROOT/tools"
VERILATOR_TAG="${VERILATOR_TAG:-v5.054}"
UVM_BRANCH="${UVM_BRANCH:-uvm-2020-3.2-vlt}"
JOBS="${JOBS:-$(nproc 2>/dev/null || echo 2)}"
MIN_VERILATOR="5.052"

BOLD=$'\e[1m'; GREEN=$'\e[32m'; YELLOW=$'\e[33m'; RED=$'\e[31m'; RST=$'\e[0m'
step() { printf "\n${BOLD}==> %s${RST}\n" "$*"; }
ok()   { printf "${GREEN}    %s${RST}\n" "$*"; }
warn() { printf "${YELLOW}    %s${RST}\n" "$*"; }
die()  { printf "${RED}ERROR: %s${RST}\n" "$*"; exit 1; }

# returns 0 if version $1 >= $2  (format X.YYY)
ver_ge() { [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -1)" = "$2" ]; }

mkdir -p "$TOOLS"

#------------------------------------------------------------------------------
step "1/3  Installing OS packages"
#------------------------------------------------------------------------------
pkg_fail() {
  warn "Package installation reported an error - continuing anyway."
  warn "Make sure these are installed: g++ make autoconf flex bison help2man perl python3 z3 gtkwave"
}
if [ "${SKIP_APT:-0}" = "1" ]; then
  warn "SKIP_APT=1 - skipping package installation"
elif command -v apt-get >/dev/null; then
  { sudo apt-get update && sudo apt-get install -y git make autoconf g++ flex bison libfl2 libfl-dev \
       help2man perl python3 z3 zlib1g zlib1g-dev liblz4-dev ccache gtkwave lcov; } || pkg_fail
elif command -v dnf >/dev/null; then
  sudo dnf install -y git make autoconf gcc-c++ flex bison flex-devel help2man \
       perl python3 z3 zlib-devel lz4-devel ccache gtkwave lcov || pkg_fail
elif command -v pacman >/dev/null; then
  # zlib is not listed: Arch provides it via zlib-ng-compat (base system)
  sudo pacman -S --needed --noconfirm git make autoconf gcc flex bison help2man \
       perl python z3 lz4 ccache gtkwave || pkg_fail
else
  warn "Unknown package manager - install manually: g++ make autoconf flex bison"
  warn "libfl-dev help2man perl python3 z3 zlib-dev lz4 gtkwave"
fi
command -v z3 >/dev/null && ok "z3 solver: $(z3 --version)" \
  || warn "z3 not found: constrained randomize() needs it"

#------------------------------------------------------------------------------
step "2/3  Verilator ($VERILATOR_TAG)"
#------------------------------------------------------------------------------
build_verilator=1
if [ "${USE_SYSTEM_VERILATOR:-0}" = "1" ] && command -v verilator >/dev/null; then
  sysver="$(verilator --version | awk '{print $2}')"
  if ver_ge "$sysver" "$MIN_VERILATOR"; then
    ok "Using system Verilator $sysver"
    build_verilator=0
  else
    warn "System Verilator $sysver is older than $MIN_VERILATOR (no UVM) - building $VERILATOR_TAG"
  fi
fi

if [ $build_verilator = 1 ]; then
  if [ -x "$TOOLS/verilator/bin/verilator" ] && \
     "$TOOLS/verilator/bin/verilator" --version | grep -q "${VERILATOR_TAG#v}"; then
    ok "Already installed: $("$TOOLS/verilator/bin/verilator" --version)"
  else
    rm -rf "$TOOLS/verilator-src"
    git clone --depth 1 --branch "$VERILATOR_TAG" \
        https://github.com/verilator/verilator.git "$TOOLS/verilator-src"
    pushd "$TOOLS/verilator-src" >/dev/null
    unset VERILATOR_ROOT
    autoconf
    ./configure --prefix="$TOOLS/verilator"
    echo "    compiling Verilator with $JOBS jobs (10-30 minutes) ..."
    make -j"$JOBS"
    make install
    popd >/dev/null
    rm -rf "$TOOLS/verilator-src"
    ok "Installed: $("$TOOLS/verilator/bin/verilator" --version)"
  fi
fi

#------------------------------------------------------------------------------
step "3/3  UVM library ($UVM_BRANCH)"
#------------------------------------------------------------------------------
if [ -f "$TOOLS/uvm/src/uvm_pkg.sv" ]; then
  ok "Already present: $TOOLS/uvm"
else
  rm -rf "$TOOLS/uvm"
  git clone --depth 1 --branch "$UVM_BRANCH" \
      https://github.com/chipsalliance/uvm-verilator.git "$TOOLS/uvm"
  ok "UVM installed in $TOOLS/uvm  (UVM_HOME=$TOOLS/uvm/src)"
fi

#------------------------------------------------------------------------------
printf "\n${BOLD}${GREEN}Setup complete.${RST}\n"
cat <<EOF

  Next steps (from $ROOT):
    make                 # build + run the "Rohit RVCE" test
    make wave            # open the waveform in GTKWave
    make regress         # run all 10 tests

EOF
