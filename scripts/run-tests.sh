#!/usr/bin/env bash
# Runs the GUT test suite headlessly.
# Exit code is non-zero if any test fails.
#
# Pass extra GUT CLI options through, e.g.:
#   ./scripts/run-tests.sh -gtest=res://test/test_smoke.gd
set -uo pipefail

cd "$(dirname "$0")/../godot"
godot -d -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json "$@"
