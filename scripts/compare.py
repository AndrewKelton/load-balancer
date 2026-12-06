import sys
from pathlib import Path
import pandas as pd

run_dir = Path(sys.argv[1])
rows = []
for algo_dir in sorted(p for p in run_dir.iterdir() if p.is_dir() and p.name != "logs"):
    for csv in sorted(algo_dir.glob("rep_*.csv")):
        df = pd.read_csv(csv)
        lat = df["response-time"] * 1000 # seconds -> ms
        rows.append({
            "algorithm": algo_dir.name,
            "rep": csv.stem,
            "p50_ms": lat.quantile(0.50),
            "p95_ms": lat.quantile(0.95),
            "p99_ms": lat.quantile(0.99),
            "errors": (df["status-code"] != 200).sum(),
            "rps": len(df) / (df["offset"].max() + df["response-time"].iloc[-1])
        })
        
summary = pd.DataFrame(rows)
print(summary.groupby("algorithm")[["p50_ms", "p95_ms", "p99_ms", "rps", "errors"]]
      .agg(["mean", "std"]).round(2))