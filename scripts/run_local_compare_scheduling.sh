#!/usr/bin/env bash
# scripts/run_local_compare_scheduling.sh 
# Starts 3 backend and starts the load balancer for each
# scheduling algorithm shutting it down before using the 
# next scheduling algorithm.

# Settings
ALGORITHMS=("least-connections" "round-robin")
REPS=2
HEY_PARAMS=(-n 2500 -c 100 -disable-keepalive -o csv "http://127.0.0.1:8080/slow?ms=50")
BACKEND_PORTS=(9001 9002 9003)
LB_PORT=8080
PIDS=()

BUILD_DIR="${BUILD_DIR:-./build}"
RUN_DIR="results/$(date +%Y-%m-%d_%H%M%S)"
mkdir -p "$RUN_DIR/logs"
for algo in "${ALGORITHMS[@]}"; do mkdir -p "$RUN_DIR/$algo"; done

# Cleanup
cleanup() {
    echo "Shutting down..."
    for pid in "${PIDS[@]}"; do
        kill "$pid" 2>/dev/null || true
    done
    wait 2>/dev/null || true

    PIDS=()
}
trap cleanup EXIT INT TERM

# Helpers

# make sure the binaries exist
for bin in load_balancer backend; do
    [[ -x "$BUILD_DIR/$bin" ]] || { echo "Missing $BUILD_DIR/$bin - build first"; exit 1; }
done

# start backends
start_backends() {
    for port in "${BACKEND_PORTS[@]}"; do
        "$BUILD_DIR/backend" "$port" > "$RUN_DIR/logs/backend_${port}.log" 2>&1 &
        PIDS+=($!)
        echo "Started backend on :$port (pid $!)"
    done
}

# start load balancer
start_load_balancer() {
    local lb_choice="$1"
    "$BUILD_DIR/load_balancer" "--rate-limit" "off" "--strategy" "$lb_choice" \
        > "$RUN_DIR/logs/lb_${lb_choice}.log" 2>&1 &
    PIDS+=($!)
    echo "Started load balancer using $lb_choice on :$LB_PORT (pid $!)"
}

cmake "--build" "build"

for ((i = 0; i < REPS; ++i)); do
    for algo in "${ALGORITHMS[@]}"; do
        echo "=== Rep $i: $algo ==="
        start_backends
        start_load_balancer "$algo"

        sleep 0.5

        hey "${HEY_PARAMS[@]}" > "$RUN_DIR/$algo/rep_${i}.csv"

        cleanup
        sleep 0.5
    done
done

python scripts/compare.py "$RUN_DIR"