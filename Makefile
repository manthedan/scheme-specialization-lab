# Use a locally unpacked Chez if present, otherwise the system install.
LOCAL := .tools/chez/usr
BOOT := $(firstword $(wildcard $(LOCAL)/lib/csv*/*/scheme.boot))
SCHEME ?= $(if $(BOOT),$(LOCAL)/bin/chezscheme -b "$(CURDIR)/$(BOOT)",chezscheme)

.PHONY: demo test repl asm
demo:
	@mkdir -p out
	@$(SCHEME) --script demo.ss
	@$(SCHEME) --script replay.ss

test: demo worlds optimize upgrade pairs domains recursive structural collections challenges arena-test stress extra-test reflect research-test direct-test branches-test sudoku-test self-optimize runtime-test
	@$(SCHEME) --script test.ss
	@$(SCHEME) --script test-worlds.ss
	@$(SCHEME) --script test-optimize.ss
	@$(SCHEME) --script test-domains.ss
	@$(SCHEME) --script test-recursive.ss
	@$(SCHEME) --script test-structural.ss
	@$(SCHEME) --script test-suffix.ss
	@$(SCHEME) --script test-challenges.ss

repl:
	@$(SCHEME) -q lab.ss

asm: demo
	@$(SCHEME) --script word.ss > out/word.c
	@$(CC) -std=c99 -O2 -S out/word.c -o out/word.s
	@cat out/word.s

.PHONY: worlds explore
worlds:
	@mkdir -p out
	@$(SCHEME) --script save.ss
	@$(SCHEME) --script boot.ss
	@$(SCHEME) --script worlds.ss

explore:
	@$(SCHEME) -q experiments.ss

.PHONY: optimize
optimize:
	@mkdir -p out
	@$(SCHEME) --script optimize.ss
	@$(SCHEME) --script replay-search.ss

.PHONY: upgrade
upgrade:
	@$(SCHEME) --script upgrade.ss

.PHONY: pairs
pairs:
	@mkdir -p out
	@$(SCHEME) --script pair-demo.ss
	@$(SCHEME) --script replay-pairs.ss

.PHONY: domains
domains:
	@mkdir -p out
	@$(SCHEME) --script domain-demo.ss
	@$(SCHEME) --script replay-domains.ss

.PHONY: recursive
recursive:
	@mkdir -p out
	@$(SCHEME) --script recursive-demo.ss
	@$(SCHEME) --script replay-recursive.ss

.PHONY: structural
structural:
	@mkdir -p out
	@$(SCHEME) --script structural-demo.ss
	@$(SCHEME) --script replay-structural.ss

.PHONY: challenges
challenges:
	@mkdir -p out
	@$(SCHEME) --script challenges.ss

.PHONY: collections
collections:
	@mkdir -p out
	@$(SCHEME) --script test-collections.ss
	@$(SCHEME) --script replay-collections.ss

.PHONY: arena
arena:
	@mkdir -p out
	@$(SCHEME) --script challenges/arena.ss

.PHONY: arena-test
arena-test: override export CHALLENGE =
arena-test: arena
	@$(SCHEME) --script test-arena.ss

.PHONY: arena-first
arena-first:
	@sh challenges/history/replay.sh

.PHONY: stress
stress:
	@$(SCHEME) --script challenges/stress.ss

.PHONY: reflect
reflect:
	@$(SCHEME) --script reflect.ss

.PHONY: extra extra-test
extra:
	@mkdir -p out
	@SCHEME_CORPUS=extra $(SCHEME) --script challenges/arena.ss
extra-test: override export CHALLENGE =
extra-test: extra
	@$(SCHEME) --script test-extra.ss

.PHONY: report
report:
	@mkdir -p out
	@$(SCHEME) --script challenges/report.ss

.PHONY: research research-test research-repl
research:
	@mkdir -p out
	@$(SCHEME) --script research.ss
	@$(SCHEME) --script replay-research.ss

research-test: research
	@$(SCHEME) --script test-research.ss

research-repl:
	@$(SCHEME) -q research-lab.ss

.PHONY: direct direct-compare direct-test
direct:
	@mkdir -p out
	@$(SCHEME) --script direct.ss
	@$(SCHEME) --script replay-direct.ss

direct-compare:
	@mkdir -p out
	@$(SCHEME) --script direct.ss --compare
	@$(SCHEME) --script replay-direct.ss

direct-test: direct
	@$(SCHEME) --script test-direct.ss

.PHONY: branches branches-test
branches:
	@mkdir -p out
	@$(SCHEME) --script branches.ss
	@$(SCHEME) --script replay-branches.ss
	@$(SCHEME) --script test-branch-native.ss

branches-test: branches
	@$(SCHEME) --script test-branches.ss

.PHONY: sudoku sudoku-x sudoku-bench sudoku-test
sudoku:
	@$(SCHEME) --script sudoku.ss

sudoku-x:
	@$(SCHEME) --script sudoku.ss --diagonal

sudoku-bench:
	@mkdir -p out
	@$(SCHEME) --script sudoku-bench.ss

sudoku-test: sudoku-bench
	@$(SCHEME) --script test-sudoku.ss
	@$(SCHEME) --script replay-sudoku.ss

.PHONY: self-optimize
self-optimize:
	@mkdir -p out
	@$(SCHEME) --script self-optimize.ss > out/self-optimize.txt
	@cat out/self-optimize.txt

.PHONY: runtime runtime-test runtime-repl
runtime:
	@$(SCHEME) --script runtime.ss

runtime-test:
	@mkdir -p out
	@$(SCHEME) --script test-runtime.ss
	@$(SCHEME) --script replay-runtime.ss

runtime-repl:
	@$(SCHEME) -q runtime-lab.ss

.PHONY: paper-check
paper-check: test report arena-first direct-compare
	@cmp paper/self-optimize.txt out/self-optimize.txt
	@echo "The self-application experiment matches the paper transcript."
