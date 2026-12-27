# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026  Nicolas Gabriel Cotti

## This file ensures that all user-defined variables are correct before
## proceeding with any compilation step

#------------------------------------------------------------------------------
# Clean-up any "rubbish" from the user input
#------------------------------------------------------------------------------

# Checks will be done on the raw sum of source and include files
ALL_SRC_DIRS := $(SRC_DIRS) $(TEST_SRC_DIRS) $(TEST_FRAMEWORK_SRC_DIRS)
ALL_INC_DIRS := $(INC_DIRS) $(TEST_INC_DIRS)

# If any of the paths contains a double "..", convert them to absolute paths
# "override" is used to enforce this change, even if these variables where
# passed from the command-line.
override SRC_DIRS := $(foreach dir,$(SRC_DIRS),\
    $(if $(findstring ..,$(dir)),$(realpath $(dir)),$(dir)))
override INC_DIRS := $(foreach dir,$(INC_DIRS),\
    $(if $(findstring ..,$(dir)),$(realpath $(dir)),$(dir)))

override TEST_SRC_DIRS := $(foreach dir,$(TEST_SRC_DIRS),\
    $(if $(findstring ..,$(dir)),$(realpath $(dir)),$(dir)))
override TEST_INC_DIRS := $(foreach dir,$(TEST_INC_DIRS),\
    $(if $(findstring ..,$(dir)),$(realpath $(dir)),$(dir)))

override TEST_FRAMEWORK_SRC_DIRS := $(foreach dir,$(TEST_FRAMEWORK_SRC_DIRS),\
    $(if $(findstring ..,$(dir)),$(realpath $(dir)),$(dir)))

override V_SRC_DIRS := $(foreach dir,$(V_SRC_DIRS),\
    $(if $(findstring ..,$(dir)),$(realpath $(dir)),$(dir)))
override V_SRC_DIRS_EXTERNAL := $(foreach dir,$(V_SRC_DIRS_EXTERNAL),\
    $(if $(findstring ..,$(dir)),$(realpath $(dir)),$(dir)))

override V_SRC_FILES := $(foreach f,$(V_SRC_FILES),\
    $(if $(findstring ..,$(f)),$(realpath $(f)),$(f)))
override V_SRC_FILES_EXTERNAL := $(foreach f,$(V_SRC_FILES_EXTERNAL),\
    $(if $(findstring ..,$(f)),$(realpath $(f)),$(f)))

override V_INC_DIRS := $(foreach dir,$(V_INC_DIRS),\
    $(if $(findstring ..,$(dir)),$(realpath $(dir)),$(dir)))
override V_TEST_DIRS := $(foreach dir,$(V_TEST_DIRS),\
    $(if $(findstring ..,$(dir)),$(realpath $(dir)),$(dir)))

# Sort files
override SRC_DIRS := $(sort $(SRC_DIRS))
override INC_DIRS := $(sort $(INC_DIRS))
override TEST_SRC_DIRS := $(sort $(TEST_SRC_DIRS))
override TEST_INC_DIRS := $(sort $(TEST_INC_DIRS))
override TEST_FRAMEWORK_SRC_DIRS := $(sort $(TEST_FRAMEWORK_SRC_DIRS))

override V_SRC_DIRS := $(sort $(V_SRC_DIRS))
override V_SRC_DIRS_EXTERNAL := $(sort $(V_SRC_DIRS_EXTERNAL))

override V_SRC_FILES := $(sort $(V_SRC_FILES))
override V_SRC_FILES_EXTERNAL := $(sort $(V_SRC_FILES_EXTERNAL))

override V_INC_DIRS := $(sort $(V_INC_DIRS))
override V_TEST_DIRS := $(sort $(V_TEST_DIRS))


#------------------------------------------------------------------------------
# C compilation, simulation or debugging targets
#------------------------------------------------------------------------------
ifneq ($(filter $(GOALS_C_TOOLCHAIN),$(GOALS)),)

# SRC_DIRS must be defined
ifndef SRC_DIRS
$(error $(MSG_NO_SRC_DIRS))
endif

# There should not be duplicates in SRC_DIRS
DUPLICATES := $(shell printf "%s\n" $(strip $(ALL_SRC_DIRS)) | tr ' ' '\n' | sort | uniq -d)
ifneq ($(strip $(DUPLICATES)),)
$(error $(MSG_REPEATED_SRC_DIRS) $(DUPLICATES))
endif

# There should not be duplicates in INC_DIRS
DUPLICATES := $(shell printf "%s\n" $(strip $(ALL_INC_DIRS)) | tr ' ' '\n' | sort | uniq -d)
ifneq ($(strip $(DUPLICATES)),)
$(error $(MSG_REPEATED_INC_DIRS) $(DUPLICATES))
endif

# All source directories must exist and be directories
NOT_DIRS := $(foreach dir, $(ALL_SRC_DIRS), $(shell [ ! -d $(dir) ] && echo "$(dir)"))
ifneq ($(strip $(NOT_DIRS)),)
$(error $(MSG_WRONG_SRC_DIRS) $(NOT_DIRS))
endif

# Source directories must not be empty
EMPTY_DIRS := $(foreach dir,$(ALL_SRC_DIRS), \
  $(shell find "$(dir)" -maxdepth 1 \
    \( -name "*.c" -o -name "*.s" -o -name "*.S" \) \
    -print -quit | grep -q . || echo "$(dir)"))
ifneq ($(strip $(EMPTY_DIRS)),)
$(error $(MSG_EMPTY_SRC_DIR) $(EMPTY_DIRS))
endif

# All include directories must exist and be directories
NOT_DIRS := $(foreach dir, $(ALL_INC_DIRS), $(shell [ ! -d $(dir) ] && echo "$(dir)"))
ifneq ($(strip $(NOT_DIRS)),)
$(error $(MSG_WRONG_INC_DIRS) $(NOT_DIRS))
endif

# Include directories must not be empty
EMPTY_DIRS := $(foreach dir,$(ALL_INC_DIRS), \
  $(shell find "$(dir)" -maxdepth 1 \
    \( -name "*.h" -o -name "*.s" -o -name "*.S" \) \
      -print -quit | grep -q . || echo "$(dir)"))
ifneq ($(strip $(EMPTY_DIRS)),)
$(error $(MSG_EMPTY_INC_DIR) $(EMPTY_DIRS))
endif

endif # GOALS_C_TOOLCHAIN

#------------------------------------------------------------------------------
# Verilog compilation or formatting
#------------------------------------------------------------------------------

ifneq ($(filter $(GOALS_VERILOG) $(GOALS_VERILOG_FMT) $(GOALS_WAVEFORM),$(GOALS)),)

# V_SRC_DIRS must be defined
ifndef V_SRC_DIRS
ifndef V_SRC_DIRS_EXTERNAL
ifndef V_SRC_FILES
ifndef V_SRC_FILES_EXTERNAL
$(error $(MSG_NO_V_SRC_DIRS))
endif
endif
endif
endif

# All source directories must exist and be directories
NOT_DIRS := $(foreach dir, $(V_SRC_DIRS) $(V_SRC_DIRS_EXTERNAL), $(shell [ ! -d $(dir) ] && echo "$(dir)"))
ifneq ($(strip $(NOT_DIRS)),)
$(error $(MSG_WRONG_V_SRC_DIRS) $(NOT_DIRS))
endif

# All source files must exist and be SystemVerilog files
NOT_SRCS := $(foreach f,$(V_SRC_FILES) $(V_SRC_FILES_EXTERNAL),$(if $(and $(wildcard $(f)),$(filter .sv .v,$(suffix $(f)))),,$(f)))
ifneq ($(strip $(NOT_SRCS)),)
$(error $(MSG_WRONG_V_SRC_FILES) $(NOT_SRCS))
endif

# Source directories must not be empty
EMPTY_DIRS := $(foreach dir,$(V_SRC_DIRS) $(V_SRC_DIRS_EXTERNAL), \
  $(shell find "$(dir)" -maxdepth 1 \
    \( -name "*.v" -o -name "*.sv" \) \
    -print -quit | grep -q . || echo "$(dir)"))
ifneq ($(strip $(EMPTY_DIRS)),)
$(error $(MSG_EMPTY_V_SRC_DIR) $(EMPTY_DIRS))
endif

# All include directories must exist and be directories
NOT_DIRS := $(foreach dir, $(V_INC_DIRS), $(shell [ ! -d $(dir) ] && echo "$(dir)"))
ifneq ($(strip $(NOT_DIRS)),)
$(error $(MSG_WRONG_V_INC_DIRS) $(NOT_DIRS))
endif

# Include directories must not be empty
EMPTY_DIRS := $(foreach dir,$(V_INC_DIRS), \
  $(shell find "$(dir)" -maxdepth 1 \
    \( -name "*.svh" \) \
      -print -quit | grep -q . || echo "$(dir)"))
ifneq ($(strip $(EMPTY_DIRS)),)
$(error $(MSG_EMPTY_V_INC_DIR) $(EMPTY_DIRS))
endif

endif # GOALS_VERILOG

#------------------------------------------------------------------------------
# Verilog simulation and waveform
#------------------------------------------------------------------------------

ifneq ($(filter $(GOALS_VERILOG_TB) $(GOALS_WAVEFORM),$(GOALS)),)

# V_TEST_DIRS must be defined
ifndef V_TEST_DIRS
$(error $(MSG_NO_V_TEST_DIRS))
endif

# All test directories must exist and be directories
NOT_DIRS := $(foreach dir, $(V_TEST_DIRS), $(shell [ ! -d $(dir) ] && echo "$(dir)"))
ifneq ($(strip $(NOT_DIRS)),)
$(error $(MSG_WRONG_V_TEST_DIRS) $(NOT_DIRS))
endif

# Test directories must not be empty
EMPTY_DIRS := $(foreach dir,$(V_TEST_DIRS), \
  $(shell find "$(dir)" -maxdepth 1 \
    \( -name "*.py" \) \
      -print -quit | grep -q . || echo "$(dir)"))
ifneq ($(strip $(EMPTY_DIRS)),)
$(error $(MSG_EMPTY_V_TEST_DIR) $(EMPTY_DIRS))
endif

endif # GOALS_VERILOG
