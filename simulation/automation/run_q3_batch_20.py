"""Launch ten Q3 practice rounds at a fixed interval.

The AHK script itself performs one complete practice round and exits.
This launcher only schedules starts; CSV writing remains the responsibility
of Q3.m.
"""

from pathlib import Path
import os
import shutil
import subprocess
import time

from prepare_sim_csv import prepare_csv


INTERVAL_SECONDS = 11.5
RUN_COUNT = 20


def find_autohotkey() -> str:
    candidates = [
        Path(os.environ.get("LOCALAPPDATA", "")) / "Programs" / "AutoHotkey" / "v2" / "AutoHotkey64.exe",
        Path(r"C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe"),
    ]
    for candidate in candidates:
        if candidate.is_file():
            return str(candidate)
    on_path = shutil.which("AutoHotkey64.exe")
    if on_path:
        return on_path
    raise FileNotFoundError("找不到 AutoHotkey v2（AutoHotkey64.exe）。")


def main() -> None:
    automation_dir = Path(__file__).resolve().parent
    ahk_script = automation_dir / "Q3PracticeOneRound.ahk"
    if not ahk_script.is_file():
        raise FileNotFoundError(f"找不到脚本：{ahk_script}")

    ahk_exe = find_autohotkey()
    prepare_csv(automation_dir, 3)
    print(f"脚本：{ahk_script}")
    print(f"间隔：{INTERVAL_SECONDS}s；次数：{RUN_COUNT}")

    for index in range(1, RUN_COUNT + 1):
        subprocess.Popen([ahk_exe, str(ahk_script)])
        print(f"已启动第 {index}/{RUN_COUNT} 次")
        if index < RUN_COUNT:
            time.sleep(INTERVAL_SECONDS)

    print("十次启动已完成；请查看 simulation/automation/csv/problem3.csv。")


if __name__ == "__main__":
    main()
