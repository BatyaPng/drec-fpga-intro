SIM ?= verilator
WAVES ?= 0
VENV ?= $(HOME)/.venvs/cocotb

TOPLEVEL_LANG = verilog

VERILOG_SOURCES := \
	src/axis_fifo.sv \

MODULE   = axis_fifo_tb
TOPLEVEL = axis_fifo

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
	verilator --lint-only -Wall $^
