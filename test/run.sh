#!/usr/bin/env bash
# The unit tests, a type-check of every backend, and on Linux with an X server (`xvfb-run test/run.sh`) the examples in real
# windows.
set -u
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fail=0
check() { local name=$1; shift; if "$@"; then echo "ok   [$name]"; else echo "FAIL [$name]"; fail=1; fi; }
window() { xl build "examples/$1.xl" --crt dynamic --link-arg -lX11 -o "$work/$1" && timeout 60 "$work/$1" "${@:2}"; }

xl pkg install || exit 1
check "xl test" xl test
for target in x86_64-linux aarch64-linux x86_64-pc-windows-msvc x86_64-apple-darwin aarch64-apple-darwin; do
  for src in examples/*.xl; do check "$target $src" xl check --target "$target" "$src"; done
done
if [ "$(uname -s)" = Linux ] && [ -n "${DISPLAY:-}" ]; then
  check window window window --frames 5
  check multi_window window multi_window --auto
  check input_logger window input_logger --seconds 1
fi
exit $fail
