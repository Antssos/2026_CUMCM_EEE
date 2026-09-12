"""Prepare the stable per-question CSV before a practice batch starts."""

from __future__ import annotations

import csv
import re
import shutil
from datetime import datetime
from pathlib import Path

CSV_HEADER = (
    "run_time,algorithm_version,avg_time_per_source_s,recent30_avg_time_per_source_s,"
    "mode,seed,source_count,cleared_count,clear_rate,completion_certified,"
    "unresolved_count,safe_containment_passed,virtual_time_s,distance_m,measure_count,"
    "clear_count,failed_clear_count,run_directory\n"
)


def _algorithm_version(entrypoint: Path) -> str:
    text = entrypoint.read_text(encoding="utf-8")
    match = re.search(r'algorithmVersion\s*=\s*"([^"]+)"', text)
    if not match:
        raise RuntimeError(f"无法从 {entrypoint} 读取 algorithmVersion")
    return match.group(1)


def prepare_csv(automation_dir: Path, question: int) -> Path:
    """Archive the active table only when the MATLAB algorithm version changes."""
    csv_dir = automation_dir / "csv"
    csv_dir.mkdir(parents=True, exist_ok=True)
    active = csv_dir / f"problem{question}.csv"
    version = _algorithm_version(automation_dir / f"Q{question}.m")

    if not active.is_file() or active.stat().st_size == 0:
        active.write_text(CSV_HEADER, encoding="utf-8", newline="")
        return active

    with active.open("r", encoding="utf-8-sig", newline="") as handle:
        rows = csv.DictReader(handle)
        if "algorithm_version" not in (rows.fieldnames or []):
            versions = {"legacy"}
        else:
            versions = {row.get("algorithm_version", "").strip() for row in rows}
    versions.discard("")
    if not versions or versions == {version}:
        return active

    history = csv_dir / "history"
    history.mkdir(parents=True, exist_ok=True)
    old_label = "_".join(re.sub(r"[^A-Za-z0-9_.-]+", "_", item) for item in sorted(versions))
    stamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    archived = history / f"problem{question}_{old_label}_{stamp}.csv"
    shutil.copy2(active, archived)
    active.unlink()
    active.write_text(CSV_HEADER, encoding="utf-8", newline="")
    print(f"已归档旧表：{archived}")
    print(f"已初始化新表：{active}（算法版本 {version}）")
    return active
