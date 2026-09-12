"""Shared runner for the latest virtual-time policies.

This module connects only to the already-started official practice interface
on 127.0.0.1:2026.  It deliberately has no formal-test mode and writes only
redacted plaintext logs.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import math
import os
import sys
import time
import uuid
from datetime import datetime
from pathlib import Path
from typing import Callable

PROJECT_ROOT = Path(__file__).resolve().parents[3]
ALGORITHM_ROOT = PROJECT_ROOT / "local" / "B_Virtual_Time_Optimization"
if str(ALGORITHM_ROOT) not in sys.path:
    sys.path.insert(0, str(ALGORITHM_ROOT))

from bsim.client import LoopbackTransport, RobotClient  # noqa: E402
from vtime.policy import run_q3, run_q4  # noqa: E402


ENDPOINT = "http://127.0.0.1:2026"
CSV_ROOT = PROJECT_ROOT / "simulation" / "automation" / "csv"
CSV_FIELDS = [
    "run_time", "avg_time_per_source_s", "table_avg_time_per_source_s",
    "mode", "seed", "source_count", "cleared_count", "clear_rate",
    "completion_certified", "unresolved_count", "safe_containment_passed",
    "virtual_time_s", "distance_m", "measure_count", "clear_count",
    "failed_clear_count", "run_directory",
]


def _redact_event(event: dict) -> dict:
    copied = json.loads(json.dumps(event, ensure_ascii=False))
    request = copied.get("request")
    if isinstance(request, dict) and "robot_id" in request:
        request["robot_id"] = "<redacted>"
    return copied


def _write_logs(log_root: Path, question: int, started: float,
                robot: RobotClient, result: dict | None,
                error: Exception | None) -> Path:
    run_dir = log_root / (
        f"practice-q{question}-{time.strftime('%Y%m%d_%H%M%S')}-"
        f"{uuid.uuid4().hex[:8]}"
    )
    run_dir.mkdir(parents=True, exist_ok=False)

    events_path = run_dir / "events.jsonl"
    with events_path.open("w", encoding="utf-8", newline="\n") as handle:
        for event in robot.history:
            handle.write(json.dumps(
                _redact_event(event), ensure_ascii=False,
                separators=(",", ":"), allow_nan=False,
            ) + "\n")

    last_response = robot.history[-1]["response"] if robot.history else {}
    summary = {
        "mode": "official_practice",
        "formal_test": False,
        "official_result": False,
        "question": question,
        "loopback_endpoint": ENDPOINT,
        "wall_runtime_s": time.monotonic() - started,
        "action_count": len(robot.history),
        "last_virtual_time_s": robot.virtual_time_s,
        "last_exit_reason": last_response.get("exit_reason"),
        "client_closed": robot.closed,
        "policy_result": result,
        "error": None if error is None else f"{type(error).__name__}: {error}",
    }
    summary_path = run_dir / "summary.json"
    summary_path.write_text(
        json.dumps(summary, ensure_ascii=False, indent=2, allow_nan=False),
        encoding="utf-8",
    )
    manifest = {
        "files": {
            name: hashlib.sha256((run_dir / name).read_bytes()).hexdigest()
            for name in ("events.jsonl", "summary.json")
        },
        "robot_id_in_plaintext": False,
    }
    (run_dir / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    return run_dir


def _append_simulation_csv(question: int, result: dict, robot: RobotClient,
                           run_dir: Path) -> Path:
    """Append the same one-run summary row produced by MATLAB runQ3/runQ4."""
    CSV_ROOT.mkdir(parents=True, exist_ok=True)
    path = CSV_ROOT / f"problem{question}.csv"
    cleared = len(result.get("cleared_channels", ()))
    average = robot.virtual_time_s / cleared if cleared else math.nan

    previous: list[dict[str, str]] = []
    if path.exists():
        with path.open(encoding="utf-8-sig", newline="") as handle:
            previous = list(csv.DictReader(handle))
    table_values = []
    for old in previous:
        try:
            value = float(old.get("avg_time_per_source_s", "nan"))
            if not math.isnan(value):
                table_values.append(value)
        except ValueError:
            pass
    if not math.isnan(average):
        table_values.append(average)
    table_average = (
        sum(table_values) / len(table_values) if table_values else math.nan
    )

    position = (0.0, 0.0)
    distance = 0.0
    measure_count = clear_count = failed_clear_count = 0
    for event in robot.history:
        request, response = event.get("request", {}), event.get("response", {})
        if response.get("accepted") is not True:
            continue
        if event.get("path") == "/measure":
            measure_count += 1
        elif event.get("path") == "/clear":
            clear_count += 1
            failed_clear_count += response.get("clear_result") != "success"
        point = request.get("position")
        if point is not None:
            next_position = (float(point["x"]), float(point["y"]))
            distance += math.dist(position, next_position)
            position = next_position

    now = datetime.now()
    row = {
        "run_time": now.strftime("%Y-%m-%d %H:%M:%S.") + f"{now.microsecond // 1000:03d}",
        "avg_time_per_source_s": average,
        "table_avg_time_per_source_s": table_average,
        "mode": "online",
        "seed": "NaN",
        "source_count": "NaN",
        "cleared_count": cleared,
        "clear_rate": "NaN",
        "completion_certified": int(bool(result.get("completion_certified"))),
        "unresolved_count": result.get("unresolved_count", 0),
        "safe_containment_passed": "NaN",
        "virtual_time_s": robot.virtual_time_s,
        "distance_m": distance,
        "measure_count": measure_count,
        "clear_count": clear_count,
        "failed_clear_count": failed_clear_count,
        "run_directory": str(run_dir),
    }
    write_header = not path.exists() or path.stat().st_size == 0
    if not write_header:
        with path.open("rb+") as handle:
            handle.seek(-1, 2)
            if handle.read(1) not in (b"\n", b"\r"):
                handle.write(b"\r\n")
    with path.open("a", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=CSV_FIELDS)
        if write_header:
            writer.writeheader()
        writer.writerow(row)
    return path


def run(question: int, argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Run the latest policy in official practice mode only"
    )
    parser.add_argument(
        "--robot-id",
        default=os.environ.get("JAMMERS_ROBOT_ID"),
        help="队号；也可通过 JAMMERS_ROBOT_ID 环境变量提供",
    )
    parser.add_argument(
        "--log-root", type=Path, default=ROOT / "official_practice_logs"
    )
    args = parser.parse_args(argv)
    if not args.robot_id:
        parser.error("请提供 --robot-id 或设置 JAMMERS_ROBOT_ID")

    robot = RobotClient(LoopbackTransport(ENDPOINT), args.robot_id)
    started = time.monotonic()
    result = None
    error = None
    try:
        policy: Callable[[RobotClient], dict] = run_q3 if question == 3 else run_q4
        result = policy(robot)
    except Exception as exc:  # logs are still written before reporting failure
        error = exc
        if not robot.closed and robot.history:
            try:
                robot.exit()
            except Exception:
                pass

    log_dir = _write_logs(args.log_root, question, started, robot, result, error)
    csv_file = None
    if error is None and result is not None:
        csv_file = _append_simulation_csv(question, result, robot, log_dir)
    public = {
        "question": question,
        "success": error is None,
        "action_count": len(robot.history),
        "last_virtual_time_s": robot.virtual_time_s,
        "client_closed": robot.closed,
        "log_dir": str(log_dir),
        "csv_file": None if csv_file is None else str(csv_file),
        "error": None if error is None else f"{type(error).__name__}: {error}",
    }
    print(json.dumps(public, ensure_ascii=False))
    return 0 if error is None else 1
