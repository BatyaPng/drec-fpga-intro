SIM ?= verilator
WAVES ?= 0
VENV ?= $(HOME)/.venvs/cocotb

SA_DIR := ../03_syst_array/src

TOPLEVEL_LANG = verilog

VERILOG_SOURCES := \
	waives.vlt \
	$(SA_DIR)/credit_slice/generic_fifo.sv \
	$(SA_DIR)/credit_slice/credit_slice.sv \
	$(SA_DIR)/pe/pe_pipe.sv \
	$(SA_DIR)/sa/sa_sr.sv \
	$(SA_DIR)/sa/sa_pipe_grid.sv \
	$(SA_DIR)/sa/sa_pipe_idle_we_fsm.sv \
	$(SA_DIR)/sa/sa_core.sv \
	$(SA_DIR)/sa/sa_credit.sv \
	$(SA_DIR)/sa/sa_pipe.sv \
	src/axi_addr_gen.sv \
	src/sa_axi.sv \

MODULE   = sa_axi_tb
TOPLEVEL = sa_axi

ifeq ($(SIM),verilator)
ifeq ($(WAVES),1)
	EXTRA_ARGS += --trace --trace-fst --trace-structs
endif
endif

.PHONY: cocotb lint

ifeq ($(shell command -v cocotb-config 2>/dev/null),)
cocotb:
	PATH=$(VENV)/bin:$$PATH $(MAKE) cocotb
else
include $(shell cocotb-config --makefiles)/Makefile.sim

cocotb: sim
endif

lint: $(VERILOG_SOURCES)
	verilator --lint-only -Wall --top-module sa_axi $^
