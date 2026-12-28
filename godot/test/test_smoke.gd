extends "res://addons/gut/test.gd"

# Sanity check that the GUT harness itself is wired up correctly.
func test_gut_runs():
	assert_true(true, "GUT is installed and running")
