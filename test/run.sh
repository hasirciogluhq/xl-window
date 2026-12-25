#!/usr/bin/env bash
# The unit tests (the `@test fn` of the source files), a type-check of every backend, and the examples and the end-to-end
# test with real windows: on Windows, on macOS, and on Linux with an X server (`xvfb-run test/run.sh`). On macOS nothing
# comes on the screen and no focus is taken, unless the argument is `--gui`.
set -u
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fail=0

case "$(uname -s)" in
  Linux) system=linux flags=(--crt dynamic --link-arg -lX11) ;;
  Darwin) system=macos flags=() ;;
  *) system=windows flags=() ;;
esac
[ "${1:-}" = --gui ] || export XL_WINDOW_HEADLESS=1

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

# The files with tests that this system can link: the key tables are for every system, a backend only for its own.
tests=()
while IFS= read -r file; do
  case "$file" in
    src/input/keymap/*) ;;
    *linux*) [ $system = linux ] || continue ;;
    *macos*) [ $system = macos ] || continue ;;
    *windows*) [ $system = windows ] || continue ;;
  esac
  tests+=("$file")
done < <(grep -rl '^@test fn' src | sort)
# The programs of the Windows backend share the clipboard and the global shortcuts of the desktop, so they run one by one.
jobs=()
[ $system != windows ] || jobs=(-j 1)
if xl test --test ${jobs[@]+"${jobs[@]}"} ${flags[@]+"${flags[@]}"} "${tests[@]}"; then
  echo "ok   [unit tests]"
else
  echo "FAIL [unit tests]"; fail=1
fi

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

if [ $system != linux ] || [ -n "${DISPLAY:-}" ]; then
  check window window examples/window.xl --frames 5
  check multi_window window examples/multi_window.xl --auto
  check input_logger window examples/input_logger.xl --seconds 1
  check desktop window examples/desktop.xl --seconds 1
  check events window "test/${system}_events.xl"
fi
exit $fail
