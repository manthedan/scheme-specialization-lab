#!/bin/sh
# Replay the pre-tuning compiler in a disposable directory. An exact
# hash check prevents reporting a replay against changed source files.
set -eu
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -R lisp challenges Makefile lab.ss experiments.ss loom.ss mix.scm interpreter.scm examples "$work/"
if test -d .tools; then ln -s "$PWD/.tools" "$work/.tools"; fi
cd "$work"
patch --batch --silent --fuzz=0 -p1 < challenges/history/first-compiler.patch
sha256sum --check --quiet challenges/history/first-compiler.sha256 challenges/history/corpus.sha256
make --no-print-directory arena CHALLENGE=
cmp challenges/first-pass.scm out/arena.scm
echo "First-pass scores reproduced exactly."
