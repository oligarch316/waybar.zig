#!/usr/bin/env -S make -f

# ----- Boilerplate
.DELETE_ON_ERROR:
.ONESHELL:
.SILENT:
.SUFFIXES:

MAKEFLAGS += --no-builtin-rules
MAKEFLAGS += --no-builtin-variables
MAKEFLAGS += --no-print-directory
MAKEFLAGS += --warn-undefined-variables

SHELL       := bash
.SHELLFLAGS := -eu -o pipefail -c


# ----- Commands

cmdAwk = $(shell command -v awk || echo 'awk')
cmdNix = $(shell command -v nix || echo 'nix')
cmdZig = $(shell command -v zig || echo 'zig')


# ----- Default
.PHONY: default

default: install ## TODO Document


# ----- Alias
.PHONY: install generate test clean clean.deep

install: zig.install ## TODO Document
generate: zig.generate ## TODO Document
test:: ## Run all tests
clean:: ## Clean (shallow) all artifacts
clean.deep:: ## Clean (deep) all artifacts


# ----- Include
# Core sub-makefiles in desired order
include build/make/zig.mk
include build/make/nix.mk
include build/make/help.mk

# Optional local settings
-include build/make/local.mk
