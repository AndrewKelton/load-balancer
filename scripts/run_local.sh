#!/usr/bin/env bash
# scripts/run_local.sh 
# starts 3 backend + the load balancer, cleans up on exit

set -euo pipefail

BUILD_DIR="${BUILD_DIR:-./build}"
BACKEND_PORTS=(9001 9002 9003)
PIDS=()

cleanup() {
    echo "Shutting down..."
    for pid in "${PIDS[@]}"; do
        kill "$pid" 2>/dev/null || true
    done
    wait 2>/dev/null || true
}
trap cleanup EXIT INT TERM

# make sure the binaries exist
for bin in load_balancer backend; do
    [[ -x "$BUILD_DIR/$bin" ]] || { echo "Missing $BUILD_DIR/$bin - build first"; exit 1; }
done

# start backends
for port in "${BACKEND_PORTS[@]}"; do
    "$BUILD_DIR/backend" "$port" &
    PIDS+=($!)
    echo "Started backend on :$port (pid $!)"
done

sleep 0.5 # give backends a moment to bind

# start the load balancer
"$BUILD_DIR/load_balancer" $@ &
PIDS+=($!)
echo "Starting load balancer (pid $!)"

# block until any process dies, then trap cleans up rest
wait
echo "A process exited, stopping everything."