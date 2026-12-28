#!/usr/bin/env bash
# Build + run + record a playtest on the Raspberry Pi.
#
#   ./scripts/pi-playtest.sh [--no-build]
#
# Builds the "Raspberry Pi" export (skip with --no-build), launches
# the FRT binary, and logs everything to
# godot/builds/playtest-logs/playtest-<timestamp>.log:
#   - game stdout/stderr (errors, prints)
#   - perf[engine]: fps + static memory every 5s (PLAYTEST_PERF)
#   - perf[os]:     cpu%/mem%/temp/throttle flags every 2s
# Quit the game normally (in-game "quit" action or FRT_EXIT_SHORTCUT)
# and the monitor stops; a summary footer is appended.
set -uo pipefail

cd "$(dirname "$0")/.."

BUILD=1
[ "${1:-}" = "--no-build" ] && BUILD=0

logdir="godot/builds/playtest-logs"
mkdir -p "$logdir"
log="$logdir/playtest-$(date +%Y%m%d-%H%M%S).log"
bin="godot/builds/rpi/godot3-platform.arm64"

{
	echo "# playtest log - $(date -Is)"
	echo "# host: $(uname -a)"
	echo "# git:  $(git rev-parse --short HEAD 2>/dev/null) $(git status --short | wc -l) uncommitted files"
	command -v vcgencmd >/dev/null && echo "# gpu fw: $(vcgencmd version 2>/dev/null | head -1)"
} >>"$log"

if [ "$BUILD" -eq 1 ]; then
	echo "== build -> $log"
	./scripts/build-pi.sh 2>&1 | tee -a "$log" || exit 1
fi
if [ ! -x "$bin" ]; then
	echo "FAIL: $bin missing - build first" | tee -a "$log"
	exit 1
fi

monitor() {
	local pid=$1
	while kill -0 "$pid" 2>/dev/null; do
		local cpu mem temp thr
		read -r cpu mem < <(ps -p "$pid" -o %cpu=,%mem= 2>/dev/null | tr -s ' ')
		temp=$(vcgencmd measure_temp 2>/dev/null | sed 's/temp=//')
		thr=$(vcgencmd get_throttled 2>/dev/null | sed 's/throttled=//')
		echo "perf[os]: $(date +%H:%M:%S) cpu=${cpu:-?}% mem=${mem:-?}% temp=${temp:-?} throttled=${thr:-?}" >>"$log"
		sleep 2
	done
}

echo "== run (log: $log)"
start_ts=$(date +%s)
(cd "$(dirname "$bin")" && PLAYTEST_PERF=1 "./$(basename "$bin")") 2>&1 | tee -a "$log" &
game_pid=$!
monitor "$game_pid" &
monitor_pid=$!

wait "$game_pid"
kill "$monitor_pid" 2>/dev/null
elapsed=$(( $(date +%s) - start_ts ))

{
	echo "# ----"
	echo "# finished: $(date -Is), ran ${elapsed}s"
	echo "# fps samples:"
	grep "perf\[engine\]" "$log" | tail -5 | sed 's/^/#   /'
} >>"$log"
echo "== done in ${elapsed}s - log: $log"
