#!/usr/bin/env bash
# Build + run + record a playtest on the Raspberry Pi.
#
#   ./scripts/pi-playtest.sh [--no-build] [--seconds N] [scene]
#
# Builds the "Raspberry Pi" export (skip with --no-build), launches
# the FRT binary, and logs everything to
# godot/builds/playtest-logs/playtest-<timestamp>.log:
#   - game stdout/stderr (errors, prints)
#   - perf[engine]: fps every 5s (PLAYTEST_PERF)
#   - perf[os]:     game cpu%/mem%/rss + temp/arm-clock/volts/throttle
#                   flags every 2s
# Quit the game normally (in-game "quit" action or FRT_EXIT_SHORTCUT);
# --seconds N terminates it after N s (needed for scenes with no quit
# path, e.g. graphics_test run standalone). Summary footer appended.
#
# scene: res:// path or a bare name under scenes/tests/. The canonical
# perf baseline:
#   ./scripts/pi-playtest.sh --no-build --seconds 60 graphics_test
#   ./scripts/pi-playtest.sh --no-build main   # test lab (1-9 switch)
set -uo pipefail

cd "$(dirname "$0")/.."

BUILD=1
MAX_SECONDS=0
SCENE=""
while [ $# -gt 0 ]; do
	case "$1" in
		--no-build) BUILD=0 ;;
		--seconds) MAX_SECONDS="${2:?--seconds needs a value}"; shift ;;
		-*) echo "usage: $0 [--no-build] [--seconds N] [scene]" >&2; exit 2 ;;
		*) SCENE="$1" ;;
	esac
	shift
done

case "$SCENE" in
	"") ;;
	res://*) ;;
	main | test_lab) SCENE="res://main.tscn" ;;
	*.tscn) SCENE="res://scenes/tests/$SCENE" ;;
	*) SCENE="res://scenes/tests/$SCENE.tscn" ;;
esac

logdir="godot/builds/playtest-logs"
mkdir -p "$logdir"
log="$logdir/playtest-$(date +%Y%m%d-%H%M%S).log"
bin="godot/builds/rpi/godot3-platform.arm64"

{
	echo "# playtest log - $(date -Is)"
	echo "# host: $(uname -a)"
	echo "# git:  $(git rev-parse --short HEAD 2>/dev/null) $(git status --short | wc -l) uncommitted files"
	command -v vcgencmd >/dev/null && echo "# gpu fw: $(vcgencmd version 2>/dev/null | head -1)"
	# ALSA route: numid=3 value 0=auto 1=analog-jack 2=hdmi (Pi OS default)
	command -v amixer >/dev/null && \
		echo "# audio route: $(amixer cget numid=3 2>/dev/null | grep -o 'values=[0-9]*' | head -1) (0=auto 1=jack 2=hdmi)"
} >>"$log"

if [ "$BUILD" -eq 1 ]; then
	echo "== build -> $log"
	./scripts/build-pi.sh 2>&1 | tee -a "$log" || exit 1
fi
if [ ! -x "$bin" ]; then
	echo "FAIL: $bin missing - build first" | tee -a "$log"
	exit 1
fi

# vcgencmd get_throttled hex -> readable flags (bits 0-3 = now,
# 16-19 = since boot). Empty/unknown input yields an empty string.
throttle_text() {
	case "$1" in 0x*) ;; *) return ;; esac
	local t=$((16#${1#0x})) out=""
	[ $((t & 0x1)) -ne 0 ] && out="${out}undervolt,"
	[ $((t & 0x2)) -ne 0 ] && out="${out}freqcap,"
	[ $((t & 0x4)) -ne 0 ] && out="${out}throttled,"
	[ $((t & 0x8)) -ne 0 ] && out="${out}templimit,"
	[ $((t & 0xF0000)) -ne 0 ] && out="${out}since-boot,"
	echo "${out%,}"
}

monitor() {
	local pid=$1 deadline=${2:-0}
	while kill -0 "$pid" 2>/dev/null; do
		if [ "$deadline" -gt 0 ] && [ "$(date +%s)" -ge "$deadline" ]; then
			echo "perf[os]: ${MAX_SECONDS}s limit - terminating game" >>"$log"
			kill "$pid" 2>/dev/null
			break
		fi
		local cpu mem rss temp clk volts thr
		read -r cpu mem rss < <(ps -p "$pid" -o %cpu=,%mem=,rss= 2>/dev/null | tr -s ' ')
		temp=$(vcgencmd measure_temp 2>/dev/null | sed 's/temp=//')
		clk=$(vcgencmd measure_clock arm 2>/dev/null | sed 's/.*=//')
		[ -n "$clk" ] && clk=$(( clk / 1000000 ))MHz
		volts=$(vcgencmd measure_volts core 2>/dev/null | sed 's/volt=//')
		thr=$(vcgencmd get_throttled 2>/dev/null | sed 's/throttled=//')
		local thr_txt=""
		[ -n "$thr" ] && [ "$thr" != "0x0" ] && thr_txt=" [$(throttle_text "$thr")]"
		echo "perf[os]: $(date +%H:%M:%S) cpu=${cpu:-?}% mem=${mem:-?}% rss=${rss:-?}kB temp=${temp:-?} arm=${clk:-?} volts=${volts:-?} throttled=${thr:-?}${thr_txt}" >>"$log"
		sleep 2
	done
}

echo "== run (log: $log)${SCENE:+ scene=$SCENE}${MAX_SECONDS:+ $MAX_SECONDS}s"
start_ts=$(date +%s)
# exec keeps the game's real PID in $! (a plain pipe would hand us tee's).
(cd "$(dirname "$bin")" && PLAYTEST_PERF=1 exec "./$(basename "$bin")" ${SCENE:+"$SCENE"}) > >(tee -a "$log") 2>&1 &
game_pid=$!
deadline=0
[ "$MAX_SECONDS" -gt 0 ] && deadline=$(( start_ts + MAX_SECONDS ))
monitor "$game_pid" "$deadline" &
monitor_pid=$!

wait "$game_pid"
kill "$monitor_pid" 2>/dev/null
sleep 0.5  # let tee flush before the footer
elapsed=$(( $(date +%s) - start_ts ))

{
	echo "# ----"
	echo "# finished: $(date -Is), ran ${elapsed}s"
	echo "# fps samples:"
	grep "perf\[engine\]" "$log" | tail -5 | sed 's/^/#   /'
} >>"$log"
echo "== done in ${elapsed}s - log: $log"
