# 仿真目录

```text
simulation/
├─ automation/
│  ├─ Q3.m                     # 问题3单文件入口，含CSV写入
│  ├─ Q4.m                     # 问题4单文件入口，含CSV写入
│  ├─ Q3PracticeOneRound.ahk   # Q3演练桌面自动化
│  ├─ Q4PracticeOneRound.ahk   # Q4演练桌面自动化
│  ├─ support/                 # 官方客户端与队号读取支持
│  ├─ python/                  # Python演练启动器
│  └─ csv/                     # problem3.csv、problem4.csv
└─ offline/                    # Q3/Q4离线环境
```

交付入口只有 `Q3.m`、`Q4.m`、`Q3PracticeOneRound.ahk` 和 `Q4PracticeOneRound.ahk`。Q3/Q4 文件顶部的 `offlineSet=0/1` 控制线上演练或离线环境；CSV 追加逻辑已分别内嵌，不再依赖独立 CSV m 文件。两个 AHK 均仅用于对应问题的演练，不包含正式测试入口，且坐标/像素需分别标定。
