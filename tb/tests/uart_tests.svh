//=============================================================================
//  Project : UVM-Based Verification of an APB Peripheral with UART
//  Author  : Rohit, RV College of Engineering (RVCE)
//  File    : uart_tests.svh
//  Desc    : Test library. Each test selects a virtual sequence and,
//            where needed, tweaks the environment configuration.
//
//   Test name                   What it checks
//   --------------------------  ---------------------------------------------
//   uart_rohit_rvce_test        Full-duplex "Rohit RVCE" @ 115200 8N1 (default)
//   uart_reg_reset_test         Reset values of every register (RAL)
//   uart_reg_access_test        Bit-bash, patterns, PSTRB, PSLVERR cases
//   uart_loopback_test          Internal loopback path
//   uart_format_sweep_test      5-8 data bits x N/E/O parity x 1/2 stop bits
//   uart_baud_sweep_test        BAUD.DIV from 1 up to 9600 Bd
//   uart_error_inject_test      Parity / framing errors, ISR, irq, W1C
//   uart_fifo_overflow_test     FIFO full, TX overflow, RX overrun, flush
//   uart_interrupt_test         TXE / RXNE (threshold) / TXOVF interrupts
//   uart_random_test            Constrained-random formats and traffic
//=============================================================================

class uart_rohit_rvce_test extends uart_base_test;
  `uvm_component_utils(uart_rohit_rvce_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  virtual function uart_base_vseq create_vseq();
    return rohit_rvce_vseq::type_id::create("vseq");
  endfunction
endclass

class uart_reg_reset_test extends uart_base_test;
  `uvm_component_utils(uart_reg_reset_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  virtual function uart_base_vseq create_vseq();
    return reg_reset_vseq::type_id::create("vseq");
  endfunction
endclass

class uart_reg_access_test extends uart_base_test;
  `uvm_component_utils(uart_reg_access_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  virtual function uart_base_vseq create_vseq();
    return reg_access_vseq::type_id::create("vseq");
  endfunction
endclass

class uart_loopback_test extends uart_base_test;
  `uvm_component_utils(uart_loopback_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  virtual function uart_base_vseq create_vseq();
    return loopback_vseq::type_id::create("vseq");
  endfunction
endclass

class uart_format_sweep_test extends uart_base_test;
  `uvm_component_utils(uart_format_sweep_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  virtual function uart_base_vseq create_vseq();
    return format_sweep_vseq::type_id::create("vseq");
  endfunction
endclass

class uart_baud_sweep_test extends uart_base_test;
  `uvm_component_utils(uart_baud_sweep_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  virtual function uart_base_vseq create_vseq();
    return baud_sweep_vseq::type_id::create("vseq");
  endfunction
endclass

class uart_error_inject_test extends uart_base_test;
  `uvm_component_utils(uart_error_inject_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  virtual function uart_base_vseq create_vseq();
    return error_inject_vseq::type_id::create("vseq");
  endfunction
endclass

class uart_fifo_overflow_test extends uart_base_test;
  `uvm_component_utils(uart_fifo_overflow_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  virtual function uart_base_vseq create_vseq();
    return fifo_overflow_vseq::type_id::create("vseq");
  endfunction
endclass

class uart_interrupt_test extends uart_base_test;
  `uvm_component_utils(uart_interrupt_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  virtual function uart_base_vseq create_vseq();
    return interrupt_vseq::type_id::create("vseq");
  endfunction
endclass

class uart_random_test extends uart_base_test;
  `uvm_component_utils(uart_random_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  virtual function uart_base_vseq create_vseq();
    random_vseq v = random_vseq::type_id::create("vseq");
    void'($value$plusargs("ITER=%d", v.iterations));
    return v;
  endfunction
endclass
