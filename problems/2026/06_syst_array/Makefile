SIM ?= verilator
WAVES ?= 0
VENV ?= $(HOME)/.venvs/cocotb
PEAKRDL ?= $(or $(shell command -v peakrdl 2>/dev/null),$(VENV)/bin/peakrdl)

SA_DIR  := ../03_syst_array/src
AXI_DIR := ../05_syst_array/src
GEN_DIR := gen

GEN_SOURCES := $(GEN_DIR)/sa_regs_pkg.sv $(GEN_DIR)/sa_regs.sv
GEN_RAL     := $(GEN_DIR)/SA/__init__.py

export PYTHONPATH := $(CURDIR)/$(GEN_DIR):$(PYTHONPATH)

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
	$(AXI_DIR)/axi_addr_gen.sv \
	$(AXI_DIR)/sa_axi.sv \
	$(GEN_SOURCES) \
	src/sa_ctrl.sv \
	src/sa_axil.sv \

MODULE   = sa_axil_tb
TOPLEVEL = sa_axil

ifeq ($(SIM),verilator)
ifeq ($(WAVES),1)
	EXTRA_ARGS += --trace --trace-fst --trace-structs
endif
endif

.PHONY: cocotb lint regs

ifeq ($(shell command -v cocotb-config 2>/dev/null),)
cocotb:
	PATH=$(VENV)/bin:$$PATH $(MAKE) cocotb
else
include $(shell cocotb-config --makefiles)/Makefile.sim

cocotb: sim
endif

regs: $(GEN_SOURCES) $(GEN_RAL)

$(GEN_SOURCES) $(GEN_RAL) &: src/sa_regs.rdl
	mkdir -p $(GEN_DIR)
	$(PEAKRDL) regblock $< -o $(GEN_DIR) --module-name sa_regs --package-name sa_regs_pkg --cpuif axi4-lite-flat --default-reset arst_n
	$(PEAKRDL) python --async $< -o $(GEN_DIR)

lint: $(VERILOG_SOURCES)
	verilator --lint-only -Wall --top-module sa_axil $^

clean::
	rm -rf $(GEN_DIR)
