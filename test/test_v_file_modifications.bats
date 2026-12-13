#!/usr/bin/env bats
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026  Nicolas Gabriel Cotti

## This file tests that a recompilation is triggered whenever a
## Verilog source file, header, testbench or the Makefile are changed.

setup_file() {
    true
}

setup() {
    load "framework/bats-support/load"
    load "framework/bats-assert/load"
    load "framework/bats-file/load"

    export COTTI_MAKE_DIR="$BATS_TEST_DIRNAME/.."

    export MAKE_DIR="$BATS_TEST_TMPDIR"
    export BUILD_DIR="$BATS_TEST_TMPDIR/build"

    export src_dir="$BATS_TEST_TMPDIR/src1"
    export inc_dir="$BATS_TEST_TMPDIR/inc1"
    export tb_dir="$BATS_TEST_TMPDIR/tb1"
    export src_file1="${src_dir}/top.sv"
    export src_file2="${src_dir}/help.sv"
    export inc_file1="${inc_dir}/top_inc.svh"
    export tb_file1="${tb_dir}/top_tb.py"
    export tb_file2="${tb_dir}/help_tb.py"
    export make_file="$BATS_TEST_TMPDIR/Makefile"

    mkdir "${src_dir}" "${inc_dir}" "${tb_dir}"

    cat > "${make_file}" <<EOF
V_SRC_DIRS := ${src_dir}
V_INC_DIRS := ${inc_dir}
V_TEST_DIRS := ${tb_dir}
BUILD_DIR := ${BUILD_DIR}

include ${COTTI_MAKE_DIR}/cottimake.mk
EOF

    cat > "${src_file1}" <<EOF
module top(input logic clk, output logic clkN);
timeunit 1ns; timeprecision 1ns;
assign clkN = ~clk;
endmodule: top

EOF

    cat > "${src_file2}" <<EOF
module help(input logic clk, output logic clkN);
timeunit 1ns; timeprecision 1ns;
assign clkN = ~clk;
endmodule: help

EOF

    cat > "${inc_file1}" << EOF
\`ifndef TOP_INC_H_
\`define TOP_INC_H_
package top_inc;
timeunit 1ns; timeprecision 1ns;
endpackage: top_inc
\`endif // TOP_INC_H_

EOF

    cat > "${tb_file1}" <<EOF
import cocotb

@cocotb.test
async def test_hello(dut):
    cocotb.log.info("Hi from tb_file1")

EOF

    cat > "${tb_file2}" <<EOF
import cocotb

@cocotb.test
async def test_hello(dut):
    cocotb.log.info("Hi from tb_file2")

EOF

}

teardown() {
    true
}

teardown_file() {
    true
}

@test "Modifying a source file should trigger a re-compilation" {
    run make -C "${MAKE_DIR}" --no-print-directory vcompile
    assert_success
    assert_output --partial "${src_file1}"
    assert_output --partial "${src_file2}"

    run make -C "${MAKE_DIR}" --no-print-directory vcompile
    assert_success
    refute_output

    # Modifying one source file should trigger recompilation of all files
    printf "\n//Extra comment at the end\n" >> "${src_file1}"
    run make -C "${MAKE_DIR}" --no-print-directory vcompile
    assert_success
    assert_output --partial "${src_file1}"
    assert_output --partial "${src_file2}"

    run make -C "${MAKE_DIR}" --no-print-directory vcompile
    assert_success
    refute_output
}

@test "Modifying a header file should trigger a re-compilation" {
    run make -C "${MAKE_DIR}" --no-print-directory  vcompile
    assert_success
    assert_output --partial "${src_file1}"
    assert_output --partial "${src_file2}"

    run make -C "${MAKE_DIR}" --no-print-directory vcompile
    assert_success
    refute_output

    # Modifying top_inc.svh should trigger a recompilation
    printf "\n//Extra comment at the end\n" >> "${inc_file1}"
    run make -C "${MAKE_DIR}" --no-print-directory vcompile
    assert_success
    assert_output --partial "${src_file1}"
    assert_output --partial "${src_file2}"

    run make -C "${MAKE_DIR}" --no-print-directory vcompile
    assert_success
    refute_output
}

@test "Modifying the project's linker script should trigger a re-compilation" {
    run make -C "${MAKE_DIR}" --no-print-directory vcompile
    assert_success
    assert_output --partial "${src_file1}"
    assert_output --partial "${src_file2}"

    run make -C "${MAKE_DIR}" --no-print-directory vcompile
    assert_success
    refute_output

    printf "\n#Extra comment at the end\n" >> "${make_file}"
    run make -C "${MAKE_DIR}" --no-print-directory vcompile
    assert_success
    assert_output --partial "${src_file1}"
    assert_output --partial "${src_file2}"

    run make -C "${MAKE_DIR}" --no-print-directory vcompile
    assert_success
    refute_output
}

@test "Modifying the project's sources or includes should trigger a re-run" {
    ls "${MAKE_DIR}"
    cp -R "${MAKE_DIR}" tmp
    cat "${src_file1}"
    cat "${tb_file1}"
    run make -C "${MAKE_DIR}" --no-print-directory vrun
    assert_success
    assert_output --partial "${src_file1}"
    assert_output --partial "${src_file2}"
    assert_output --partial "${tb_file1}"
    assert_output --partial "${tb_file2}"

    run make -C "${MAKE_DIR}" --no-print-directory vrun
    assert_success
    refute_output

    printf "\n//Extra comment at the end\n" >> "${src_file1}"
    run make -C "${MAKE_DIR}" --no-print-directory vrun
    assert_success
    assert_output --partial "${src_file1}"
    assert_output --partial "${src_file2}"
    assert_output --partial "${tb_file1}"
    assert_output --partial "${tb_file2}"
}

@test "Modifying the testbench should only make that tb run again" {
    run make -C "${MAKE_DIR}" --no-print-directory vrun
    assert_success
    assert_output --partial "${src_file1}"
    assert_output --partial "${src_file2}"
    assert_output --partial "${tb_file1}"
    assert_output --partial "${tb_file2}"

    run make -C "${MAKE_DIR}" --no-print-directory vrun
    assert_success
    refute_output

    printf "\n#Extra comment at the end\n" >> "${tb_file1}"
    run make -C "${MAKE_DIR}" --no-print-directory vrun
    assert_success
    refute_output --partial "${src_file1}"
    refute_output --partial "${src_file2}"
    assert_output --partial "${tb_file1}"
    refute_output --partial "${tb_file2}"
}

@test "Modifying the Makefile should make all tb run again" {
    run make -C "${MAKE_DIR}" --no-print-directory vrun
    assert_success
    assert_output --partial "${src_file1}"
    assert_output --partial "${src_file2}"
    assert_output --partial "${tb_file1}"
    assert_output --partial "${tb_file2}"

    run make -C "${MAKE_DIR}" --no-print-directory vrun
    assert_success
    refute_output

    printf "\n#Extra comment at the end\n" >> "${make_file}"
    run make -C "${MAKE_DIR}" --no-print-directory vrun
    assert_success
    assert_output --partial "${src_file1}"
    assert_output --partial "${src_file2}"
    assert_output --partial "${tb_file1}"
    assert_output --partial "${tb_file2}"
}

@test "Running with V_TB_TOP defined should only run that tb" {
    run make -C "${MAKE_DIR}" --no-print-directory vrun \
        V_TB_TOP="top"
    assert_success
    assert_output --partial "${src_file1}"
    assert_output --partial "${src_file2}"
    assert_output --partial "${tb_file1}"
    refute_output --partial "${tb_file2}"
}
