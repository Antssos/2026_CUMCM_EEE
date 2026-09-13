"""运行最新问题4虚拟时间策略的本机演练。"""
from __future__ import annotations

import os
import sys

from _official_practice_runner import run


def main() -> int:
    if not os.environ.get("JAMMERS_ROBOT_ID") and "--robot-id" not in sys.argv[1:]:
        robot_id = input("请输入 JAMMERS_ROBOT_ID（参赛队号）: ").strip()
        if robot_id:
            os.environ["JAMMERS_ROBOT_ID"] = robot_id
    return run(4, sys.argv[1:])


if __name__ == "__main__":
    raise SystemExit(main())
