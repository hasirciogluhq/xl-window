#!/usr/bin/env bash
# The unit tests, a type-check of every backend, and the examples and the end-to-end test in real windows: on Windows, on
# Linux with an X server (`xvfb-run test/run.sh`), and on macOS with `test/run.sh --gui`, which needs a GUI session.
set -u
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fail=0

report() { # name status log
  if [ "$2" -eq 0 ]; then echo "ok   [$1]"; else echo "FAIL [$1]"; cat "$3"; fail=1; fi
}
check() { # name command...: runs it, shows the output of a failure
  local name=$1; shift
  "$@" >"$work/log" 2>&1
  report "$name" $? "$work/log"
}
window() { # source args...: builds a program and runs it, at most one minute
  local src=$1 bin="$work/program.exe"; shift
  local flags=()
  [ "$(uname -s)" = Linux ] && flags=(--crt dynamic --link-arg -lX11)
  xl build "$src" ${flags[@]+"${flags[@]}"} -o "$bin" || return 1
  "$bin" "$@" &
  local pid=$!
  ( sleep 60; kill "$pid" ) 2>/dev/null &
  local guard=$!
  wait "$pid"; local status=$?
  kill "$guard" 2>/dev/null
  return $status
}

xl pkg install || exit 1

unit=0
if [ "$(uname -s)" = Linux ]; then
  xl test --test --crt dynamic --link-arg -lX11 || unit=1
else
  xl test --test || unit=1
fi
[ $unit -eq 0 ] && echo "ok   [unit tests]" || { echo "FAIL [unit tests]"; fail=1; }

# One target at a time, its programs at once.
for target in x86_64-linux aarch64-linux x86_64-pc-windows-msvc x86_64-apple-darwin aarch64-apple-darwin; do
  names=() pids=()
  for src in examples/*.xl; do
    name=$(basename "$src" .xl)
    xl check --target "$target" "$src" >"$work/$name.log" 2>&1 &
    names+=("$name") pids+=($!)
  done
  for i in "${!pids[@]}"; do
    wait "${pids[$i]}"
    report "$target ${names[$i]}" $? "$work/${names[$i]}.log"
  done
done

events=
case "$(uname -s)" in
  Linux) [ -n "${DISPLAY:-}" ] && events=test/linux_events.xl ;;
  Darwin) [ "${1:-}" = --gui ] && events=test/macos_events.xl ;;
  MINGW* | MSYS* | CYGWIN*) events=test/windows_events.xl ;;
esac
if [ -n "$events" ]; then
  check window window examples/window.xl --frames 5
  check multi_window window examples/multi_window.xl --auto
  check input_logger window examples/input_logger.xl --seconds 1
  check desktop window examples/desktop.xl --seconds 1
  check events window "$events"
fi
exit $fail
