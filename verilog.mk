# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026  Nicolas Gabriel Cotti

## This file contains the compilation and simulation targets for a
## SystemVerilog project
## All verilog-related targets are prepended with a "v".
##
## For the list of cocotb Makefile variables, see
## https://docs.cocotb.org/en/stable/building.html

#------------------------------------------------------------------------------
# File location
#------------------------------------------------------------------------------

V_FORMAL_BUILD_DIR := $(V_BUILD_DIR)/formal

# Source files
V_SRCS_EXTERNAL := $(foreach dir, $(V_SRC_DIRS_EXTERNAL), $(wildcard $(dir)/*.v) $(wildcard $(dir)/*.sv))
V_SRCS_EXTERNAL += $(V_SRC_FILES_EXTERNAL)
V_SRCS_EXTERNAL := $(sort $(V_SRCS_EXTERNAL))
V_SRCS_LINT := $(foreach dir, $(V_SRC_DIRS), $(wildcard $(dir)/*.v) $(wildcard $(dir)/*.sv))
V_SRCS_LINT += $(V_SRC_FILES)
V_SRCS_LINT := $(sort $(V_SRCS_LINT))
V_SRCS += $(V_SRCS_EXTERNAL) $(V_SRCS_LINT)
V_SRCS := $(sort $(V_SRCS))

# Header files
V_HEADERS := $(foreach dir, $(V_INC_DIRS), $(wildcard $(dir)/*.svh))

# Test files
V_TESTS := $(foreach dir, $(V_TEST_DIRS), $(wildcard $(dir)/*.py))

# Formal verification files
V_FORMAL_TESTS := $(foreach dir,$(V_TEST_DIRS),$(wildcard $(dir)/*.sby))

ifdef V_FORMAL_TOP

V_FORMAL_TESTS := $(foreach tb,$(V_FORMAL_TESTS),\
    $(if $(filter $(V_FORMAL_TOP) $(V_FORMAL_TOP)_tb,$(basename $(notdir $(tb)))),$(tb)))

V_FORMAL_TESTS := $(strip $(V_FORMAL_TESTS))

ifeq ($(V_FORMAL_TESTS),)
$(error $(MSG_WRONG_V_FORMAL_TOP) $(V_FORMAL_TOP))
endif

endif # V_FORMAL_TOP


ifdef V_TB_TOP
V_TESTS := $(foreach tb,$(V_TESTS),\
    $(if $(filter $(V_TB_TOP) $(V_TB_TOP)_tb,$(basename $(notdir $(tb)))),$(tb)))

V_TESTS := $(strip $(V_TESTS))

ifeq ($(V_TESTS),)
$(error $(MSG_WRONG_V_TB_TOP) $(V_TB_TOP))
endif

endif # V_TB_TOP

# Waveform files.
# A waveform is generated for each test, mimicking its path inside the
# "$(V_BUILD_DIR)/waves" folder.
V_WAVEFORMS := $(patsubst %.py,%_dump.fst,$(V_TESTS))
V_WAVEFORMS := $(addprefix $(V_BUILD_DIR)/waves/,$(V_WAVEFORMS))

# Formal verification proof files.
# This files are the proof that the formal verification script ran an
# finished successfully.
V_FORMAL_PROOFS := $(patsubst %.sby,%_proof.txt,$(V_FORMAL_TESTS))
V_FORMAL_PROOFS := $(addprefix $(V_FORMAL_BUILD_DIR)/,$(V_FORMAL_PROOFS))

# Whenever Surfer is launched, this file will store two values:
# PID
# FILE_BEING_READ
V_SURFER_PID_FILE := $(V_BUILD_DIR)/waves/surfer_pid.txt

# Create an extra copy of the PID file in the /tmp folder. If the user
# executes `make clean`, we want to keep track of the fact that surfer is
# still open.
V_SURFER_TMP_PID_FILE := /tmp/${V_SURFER_PID_FILE}

# Lint files
# This files are created as a "proof of work", showing that the given module
# was compiled.
V_LINT_OK_FILES := $(patsubst %.sv, %_lint_ok.txt, $(V_SRCS))
V_LINT_OK_FILES := $(patsubst %.v, %_lint_ok.txt, $(V_LINT_OK_FILES))
V_LINT_OK_FILES := $(addprefix $(V_BUILD_DIR)/linter/, $(V_LINT_OK_FILES))

# Test dirs as a colon-separated list
V_TEST_DIRS_COLON := $(strip $(V_TEST_DIRS))
V_TEST_DIRS_COLON := $(subst $(SPACE),:,$(V_TEST_DIRS_COLON))
V_TEST_DIRS_COLON := $(if $(PYTHONPATH),$(V_TEST_DIRS_COLON):$(PYTHONPATH),$(V_TEST_DIRS_COLON))

#------------------------------------------------------------------------------
# Intermediate variables
#------------------------------------------------------------------------------

# This is the name of the waveform file generated after running cocotb.
# Cocotb will always generate the file "dump.fst" in the directory from
# where it was invoked.
V_DUMP_FILE := dump.fst

V_FAILED_TB_FILE := $(V_BUILD_DIR)/failed_tb.txt

# Verilator configuration file, used to ignore all warnings on external
# verilog dependencies
V_LINT_CONFIG := $(V_BUILD_DIR)/lint.vlt

#------------------------------------------------------------------------------
# Compilation flags
#------------------------------------------------------------------------------

# Test dirs with the format -I<dir>, for using directly into verilator
V_INC_FLAGS := $(addprefix -I,$(V_INC_DIRS))

# Arguments passes to the compiler and simulator directly
V_FLAGS += -Wall -Wpedantic -Wwarn-lint -Wwarn-style $(V_LINT_CONFIG) \
	--MMD --MP -sv \
	$(if $(Q),--quiet,)

# Dump a VCD file for waveform visualization
V_FLAGS += --trace --trace-fst --trace-structs

#------------------------------------------------------------------------------
# User targets
#------------------------------------------------------------------------------
.PHONY: vrun ## Runs cocotb testbenches.
vrun: vcompile $(V_FAILED_TB_FILE) $(V_WAVEFORMS)
	@if [ -f "$(V_FAILED_TB_FILE)" ]; then \
		echo $${sv_failed}; \
		printf "$(RED)The following testbenches failed:\n$(NC)"; \
		while IFS= read -r line; do \
			printf "$(RED)  * $${line}$(NC)\n"; \
		done < "$(V_FAILED_TB_FILE)"; \
		exit 1; \
	fi

.PHONY: vrunf ## Forcefully re-runs the cocotb testbenches.
vrunf:
	@$(MAKE) -B --no-print-directory $(V_WAVEFORMS)

.PHONY: vcompile ## Lints and compiles the RTL design.
vcompile: $(V_LINT_CONFIG) $(V_LINT_OK_FILES)
	@true

.PHONY: vdebug ## Opens the RTL testbench waveform
vdebug: vcompile $(V_WAVEFORMS)
	@surfer_pid=""; \
	surfer_wave=""; \
	surfer_new="1"; \
	if [ -f "$(V_SURFER_PID_FILE)" ]; then \
		{ \
			read -r surfer_pid; \
			read -r surfer_wave; \
		} < "$(V_SURFER_PID_FILE)"; \
	fi; \
	if [ -z "$${surfer_pid}" ]; then \
		{ \
			read -r surfer_pid; \
			read -r surfer_wave; \
		} < "$(V_SURFER_TMP_PID_FILE)"; \
	fi; \
	ps --pid "$${surfer_pid}" | grep -q $(T_WAVEFORM); \
	if [ $$? == 0 ]; then \
		if [ "$(V_WAVEFORMS)" != "$${surfer_wave}" ]; then \
			kill "$${surfer_pid}" &>/dev/null || true; \
		else \
			surfer_new=""; \
			printf "$(MAGENTA)Surfer already open.\nReload waveform from GUI to see changes.$(NC)\n"; \
		fi; \
	fi; \
	if [ -n "$${surfer_new}" ]; then \
		$(if $(Q),RUST_LOG=warn,) $(T_WAVEFORM) "$(lastword $(^))" & echo $$! > $(V_SURFER_PID_FILE); \
		echo $(V_WAVEFORMS) >> $(V_SURFER_PID_FILE); \
		mkdir -p $$(dirname $(V_SURFER_TMP_PID_FILE)); \
		cp $(V_SURFER_PID_FILE) $(V_SURFER_TMP_PID_FILE); \
	fi

.PHONY: vfmt ## Format SystemVerilog files
vfmt: pfmt
	$(Q)$(T_V_FMT) \
	--column_limit=100 --indentation_spaces=4 \
	$(if $(filter 1,$(FMT_CHECK)),--verify --inplace,--inplace) \
	$(V_SRCS) $(V_HEADERS)

.PHONY: vformal ## Run formal verification with yosys sby
vformal: $(V_FORMAL_PROOFS) | $(V_FORMAL_BUILD_DIR)
	@true

.PHONY: vclean ## Same as clean
vclean: clean

#------------------------------------------------------------------------------
# Auxiliary targets
#------------------------------------------------------------------------------
$(V_BUILD_DIR) $(V_FORMAL_BUILD_DIR):
	@mkdir -p $@

$(V_LINT_CONFIG): $(V_SRCS_EXTERNAL) | $(V_BUILD_DIR)
	$(file >$@,`verilator_config)
	$(foreach f,$^,$(file >>$@,lint_off -file "$(f)"))

# This file should always be deleted before starting a run.
.PHONY: $(V_FAILED_TB_FILE)
$(V_FAILED_TB_FILE):
	@rm -rf "$(V_FAILED_TB_FILE)"

# Lint rule that supports either ".sv" or ".v"
define LINT_RULE
$(V_BUILD_DIR)/linter/%_lint_ok.txt: %.$(1) $(V_SRCS) $(V_HEADERS) $(MISC_DEPS) | $(V_BUILD_DIR)
	@mkdir -p $$(dir $$@)
	@printf "$(MSG_COMPILE_V_FILE)  $$<\n"
	$(Q)$(T_V_LINT) \
		--check_syntax --lint_fatal --parse_fatal \
		--rules typedef-structs-unions=allow_anonymous_nested:true \
		$(V_SRCS_LINT) $(V_HEADERS)
	$(Q)top=$$$$(basename "$$<" .sv); \
	top=$$$$(basename "$$$${top}" .v); \
	$(T_V_COMPILER) $(V_FLAGS) $(V_INC_FLAGS) \
		-Mdir "$$$$(dirname $$@)" \
		--top "$$$${top}" \
		--lint-only $(V_SRCS)

	$(Q)touch "$$@"
endef

$(eval $(call LINT_RULE,sv))
$(eval $(call LINT_RULE,v))

# The simulation might fail, but execution won't be stopped.
$(V_BUILD_DIR)/waves/%_dump.fst: %.py $(V_SRCS) $(V_HEADERS) $(MISC_DEPS) | $(V_BUILD_DIR)
	@mkdir -p "$$(dirname $@)"
	$(Q)tb=$$(basename "$<" .py); \
	top="$${tb%_tb}"; \
	sv_params=$$(grep '^##?' $< | sed 's/^##?[[:space:]]*//'); \
	while IFS= read -r params || [[ -n "$${params}" ]]; do \
		printf "$(MSG_V_TB) $< $${params}\n"; \
		while IFS= read -r line || [[ -n "$${line}" ]]; do \
			g_params="-G$${line// / -G}"; \
		done <<< "$${params}"; \
		g_params="$${g_params//\"/\\\"}"; \
		if [ -n "$${params}" ]; then \
			sv_file=$$(printf '%s' "$${params}" | sed -E 's/[[:space:]]+/__/g'); \
			sv_file=$$(printf '%s__%s' "$${top}" "$${sv_file}"); \
			sv_file="$${sv_file//[\"\\]/}"; \
		else \
			sv_file=$${top}; \
		fi; \
		sv_file=$${sv_file//=/-}; \
		$(MAKE) --no-print-directory --quiet \
			-f $(shell cocotb-config --makefiles)/Makefile.sim sim \
			SIM=verilator \
			WAVES=1 \
			COCOTB_TOPLEVEL="$${top}" \
			VERILOG_SOURCES="$(V_SRCS) $(V_HEADERS)" \
			VERILOG_INCLUDE_DIRS="$(V_INC_DIRS)" \
			EXTRA_ARGS="$(V_FLAGS) --top $${top} $${g_params}"\
			TOPLEVEL_LANG=verilog \
			SIM_BUILD="$(V_BUILD_DIR)/$${sv_file}/" \
			COCOTB_TEST_MODULES="$${tb}" \
			PYTHONPATH="$(V_TEST_DIRS_COLON)" \
			COCOTB_RESULTS_FILE="$(V_BUILD_DIR)/$${sv_file}/results.xml" || \
			echo "$${sv_file}" >> "$(V_FAILED_TB_FILE)"; \
	done <<< "$${sv_params}"

	@if [ -f $(V_DUMP_FILE) ]; then \
		mv "$(V_DUMP_FILE)" "$@"; \
	fi

$(V_FORMAL_BUILD_DIR)/%_proof.txt: %.sby | $(V_BUILD_DIR)
	@printf "$(MSG_V_FORMAL)  $<\n"
	$(Q)sby -d $(V_FORMAL_BUILD_DIR)/$< -f $<
