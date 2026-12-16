# Use the archived compiler for runs governed by the original manifest.
include Makefile
.PHONY: teach check-teacher record-teaching lessons
T := out/teaching
teach:
	@sh challenges/history/pinned.sh -f teaching/Makefile teach
record-teaching:
	@python3 teaching/run.py record
check-teacher:
	@sh challenges/history/pinned.sh -f teaching/Makefile check-teacher
lessons:
	@$(SCHEME) -q teaching/lab.ss
.PHONY: invoke-teaching
invoke-teaching:
	@$(SCHEME) --script teaching/$(PROGRAM).ss $(ARGS)
