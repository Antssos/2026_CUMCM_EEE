"""运行最新问题4虚拟时间策略的本机演练。"""
from __future__ import annotations

import os
import sys

from _official_practice_runner import run


def main() -> int:
    os.environ["JAMMERS_ROBOT_ID"] = "<redacted>"
    return run(4, sys.argv[1:])


if __name__ == "__main__":
    raise SystemExit(main())
