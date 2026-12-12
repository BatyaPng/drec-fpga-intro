TOP_TB_NAME ?= sa_tb
TOP_TB_NAMES := sa_tb sa_idle_b_tb
TOP_RTL_NAMES := sa sa_idle_b

FILELIST := filelist.f
WAIVES   := waives.vlt

SRCS := $(shell sed -n 's/^\([^+].*\)$$/\1/p' $(FILELIST))
SV_SRCS := $(filter %.sv,$(SRCS))

VCD_FILE := dump.vcd

ifeq ($(GUI), 1)
VSIM_FLAGS :=
else
VSIM_FLAGS := -c -do 'vcd file $(VCD_FILE); vcd add -r /$(TOP_TB_NAME)/*; run -all'
endif

VERILATOR_FLAGS := --binary --timing --trace -Wno-fatal -Wno-INITIALDLY -j 0 --top-module $(TOP_TB_NAME) \
	--Mdir obj_dir_$(TOP_TB_NAME)

all: verilator

vsim: $(FILELIST) $(SRCS)
	vlog -sv -f $(FILELIST)
	vsim work.$(TOP_TB_NAME) $(VSIM_FLAGS) $(VSIM_LIBS)

verilator: $(FILELIST) $(SRCS)
	verilator $(VERILATOR_FLAGS) $(WAIVES) -f $(FILELIST)
	./obj_dir_$(TOP_TB_NAME)/V$(TOP_TB_NAME)

test:
	for tb in $(TOP_TB_NAMES); do \
		$(MAKE) verilator TOP_TB_NAME=$$tb || exit 1; \
	done

pe_test: src/pe/pe.sv src/pe/pe_tb.sv
	verilator --binary --timing --trace -Wno-fatal -Wno-INITIALDLY -j 0 --top-module pe_tb \
		--Mdir obj_dir_pe $^
	./obj_dir_pe/Vpe_tb

lint: $(FILELIST) $(SV_SRCS)
	for top in $(TOP_RTL_NAMES); do \
		verilator --lint-only -Wall --timing --top-module $$top $(WAIVES) \
			$(filter-out %_tb.sv %_pkg.sv,$(SV_SRCS)) || exit 1; \
	done

clean:
	rm -rf transcript work obj_dir* $(VCD_FILE)

waves: $(VCD_FILE)
	gtkwave $(VCD_FILE) &

.PHONY: all clean verilator test vsim pe_test lint waves
