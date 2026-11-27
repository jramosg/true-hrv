# Reproducible validation & calibration suite for TrueHRV.
# Usage from repo root or research/:
#   make -C research unit
#   make -C research filter-study FAST=1
#   make -C research engine-calibration
#   CIQ_SDK=/path/to/sdk CIQ_KEY=/path/to/key.der make -C research simulator

PY := python3 -B
export PYTHONDONTWRITEBYTECODE := 1

HERE := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))
REPO_ROOT := $(abspath $(HERE)/..)
OUT_DIR := $(HERE)/out

FAST ?= 0
ifeq ($(FAST),1)
    N_MAIN := 5
    N_HO   := 5
else
    N_MAIN := 100
    N_HO   := 200
endif

.PHONY: all unit filter-study engine-calibration simulator clean

all: unit filter-study engine-calibration

unit:
	@echo "=== Running independent Monkey C port unit tests ==="
	$(PY) "$(HERE)/filter-validation/test_ports.py"
	$(PY) "$(HERE)/filter-validation/test_patched.py"
	$(PY) "$(HERE)/filter-validation/author_tests_on_port.py"
	$(PY) "$(HERE)/filter-validation/author_tests_on_patched.py"

filter-study:
	@echo "=== Running artifact filter study (FAST=$(FAST): main=$(N_MAIN), held-out=$(N_HO) trials/scenario) ==="
	@mkdir -p "$(OUT_DIR)"
	$(PY) "$(HERE)/filter-validation/run_study.py" $(N_MAIN) f32 "$(OUT_DIR)/results_main.json" main
	$(PY) "$(HERE)/filter-validation/summary3.py" "$(OUT_DIR)/main" "$(OUT_DIR)/results_main.json"
	$(PY) "$(HERE)/filter-validation/run_study.py" $(N_HO) f32 "$(OUT_DIR)/results_ho.json" ho
	$(PY) "$(HERE)/filter-validation/summary3.py" "$(OUT_DIR)/ho" "$(OUT_DIR)/results_ho.json"
	FAST=$(FAST) $(PY) "$(HERE)/filter-validation/sweep2.py" "$(OUT_DIR)/sweep2.json"
	$(PY) "$(HERE)/filter-validation/sweep2_report.py" "$(OUT_DIR)/sweep2.json" > "$(OUT_DIR)/sweep2_report.txt"
	FAST=$(FAST) $(PY) "$(HERE)/filter-validation/sawtooth2.py"
	FAST=$(FAST) $(PY) "$(HERE)/filter-validation/compare_mirror2.py" "$(REPO_ROOT)"

engine-calibration:
	@echo "=== Running readiness engine H0 calibration & rule trade-off ==="
	$(PY) "$(HERE)/engine-calibration/h0_false_alarms.py" "$(REPO_ROOT)"
	@echo ""
	$(PY) "$(HERE)/engine-calibration/rule_tradeoff.py" "$(REPO_ROOT)"

simulator:
	@echo "=== Running Connect IQ simulator harness (requires CIQ_SDK and CIQ_KEY) ==="
	cd "$(HERE)/simulator-harness" && ./run_sim.sh

clean:
	rm -rf "$(OUT_DIR)"
	rm -rf "$(HERE)"/__pycache__ "$(HERE)"/*/__pycache__
	rm -f "$(HERE)"/filter-validation/results*.json "$(HERE)"/filter-validation/agg_*.json "$(HERE)"/filter-validation/*_agg.json
	rm -f "$(HERE)"/filter-validation/sweep.json "$(HERE)"/filter-validation/sweep2.json
	rm -f "$(HERE)"/filter-validation/*_groups.txt "$(HERE)"/filter-validation/*_patched_worse_than_*.txt
	rm -f "$(HERE)"/filter-validation/report_tables.md "$(HERE)"/filter-validation/report_regressions.md "$(HERE)"/filter-validation/report_leaks.md
	rm -rf "$(HERE)"/simulator-harness/proj-* "$(HERE)"/simulator-harness/gen "$(HERE)"/simulator-harness/internal-mir "$(HERE)"/simulator-harness/external-mir
	rm -f "$(HERE)"/simulator-harness/*.prg "$(HERE)"/simulator-harness/*.prg.debug.xml "$(HERE)"/simulator-harness/*.raw
	rm -f "$(HERE)"/simulator-harness/Sequences.mc "$(HERE)"/simulator-harness/sim-*.txt "$(HERE)"/simulator-harness/compare_report.txt
	rm -f "$(HERE)"/real-data/*.png
