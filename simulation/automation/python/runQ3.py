"""双击启动问题 3 的虚拟时间策略本机演练。

仅连接已启动的 ``127.0.0.1:2026`` 演练接口；不包含正式测试模式。
队号优先取 ``JAMMERS_ROBOT_ID``，未设置时在控制台中询问一次。
"""
from __future__ import annotations

import os
import sys

from _official_practice_runner import run


def main() -> int:
    robot_id = <redacted>
    os.environ["JAMMERS_ROBOT_ID"] = str(robot_id)
    return run(3, sys.argv[1:])


if __name__ == "__main__":
    raise SystemExit(main())
