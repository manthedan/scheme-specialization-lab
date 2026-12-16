#!/bin/sh
# Restore the compiler used for the published runs in a disposable copy.
# Their original scripts still check the original hashes and outputs.
set -eu
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -R lisp challenges teaching examples Makefile lab.ss experiments.ss loom.ss \
  mix.scm interpreter.scm test-transfer.ss "$work/"
if test -d .tools; then ln -s "$PWD/.tools" "$work/.tools"; fi
mkdir -p out
ln -s "$PWD/out" "$work/out"
cd "$work"
patch --batch --silent --fuzz=0 -p1 < challenges/history/before-derived.patch
mv lisp/derived ./derived
patch --batch --silent --fuzz=0 -p1 < challenges/history/before-demand.patch
rm lisp/structural/demand.ss
sha256sum --check --quiet challenges/transfer/first/frozen.sha256
if test "$1" = arena-first; then
  # The first arena archive predates the transfer extension as well.
  patch --batch --silent --fuzz=0 -p1 < challenges/history/before-transfer.patch
fi
make --no-print-directory "$@"
