# Q3/Q4 演练单轮 AHK 自动化

`Q3PracticeOneRound.ahk` 与 `Q4PracticeOneRound.ahk` 分别执行一次问题3/4演练：点击开始、等待 5 秒、以 MATLAB `-batch` 运行同目录的 `Q3.m`/`Q4.m`、等待完成弹窗、点击确认并返回演练页。两者都没有正式测试入口、循环、OCR、截图识别或图像识别。

## 首次标定

1. 安装并使用 **AutoHotkey v2**。本机解释器路径为 `AutoHotkey64.exe`。
2. 打开模拟器，停在演练主页；双击脚本不会点击任何位置。
3. 选择要运行的脚本，把鼠标依次放到对应的“开始问题3/4演练测试”“确认”“返回演练测试”上，按 `F8`。ToolTip 会显示客户区 `X/Y`，填到该脚本顶部对应配置。Q3 与 Q4 坐标必须分别标定。
4. 在完成弹窗已出现时，选 2--4 个不在文字或边缘上的固定像素：建议确认按钮内部两个绿色点、弹窗白色背景一个点、遮罩灰色区域一个点。每个位置按 `F8`，把坐标和 `0xRRGGBB` 填入 `DialogPixels`。
5. 用模拟器窗口标题填写 `TargetWindow`。推荐精确标题；若标题会变化，使用唯一的 `ahk_exe xxx.exe` 选择器。

## 运行一轮

保持模拟器在演练主页，按 `F9`。AHK 在点击前都会重新激活目标窗口；MATLAB 用 `RunWait` 等待到真实结束。成功时对应的 `Q3.m`/`Q4.m` 会向 `simulation/automation/csv/problem3.csv`/`problem4.csv` 追加一行。

完成标定后，可由 Codex 使用显式参数执行一轮：

```powershell
& 'AutoHotkey64.exe' '.simulation\automation\Q3PracticeOneRound.ahk' --run
```

Q4 使用同样命令，仅将脚本名替换为 `Q4PracticeOneRound.ahk`。

不带 `--run` 时，即使双击脚本也只注册快捷键，绝不自动开始测试。

任何时刻按 `Esc` 或 `F10` 停止 AHK，并终止该脚本启动的 MATLAB 批处理进程。出现找不到窗口、MATLAB 异常、像素超时等情况时，脚本停止且不再继续点击。

`PostMatlabDelay` 默认是 `0`。通常不必改，完成弹窗由 10 ms 像素轮询等待；仅当应用渲染确实需要额外缓冲时再设为几十毫秒。

## MATLAB 入口

`Q3.m` 和 `Q4.m` 各自包含路径初始化、线上/离线分支和对应 CSV 追加逻辑。修改文件顶部的 `offlineSet`：`0` 连接本机 2026 演练接口，`1` 使用 `simulation/offline` 离线环境。`support/` 仅存放入口调用的官方客户端与队号读取支持文件，不作为单独交付入口。
