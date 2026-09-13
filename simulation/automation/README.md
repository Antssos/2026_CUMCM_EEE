# Q3/Q4 演练单轮 AHK 自动化

`Q3PracticeOneRound.ahk` 与 `Q4PracticeOneRound.ahk` 分别执行一次问题3/4演练：点击开始后按各自时序启动 MATLAB `-batch`，等待完成弹窗、点击确认并返回演练页。两者都没有正式测试入口、循环、OCR、截图识别或图像识别；默认启动等待均为 5 秒，完成弹窗最多等待 5 秒，确认后仅等待 100 ms。

## 运行一轮

保持模拟器在演练主页，直接启动对应小问的 AHK；脚本会自动运行一轮、确认、返回并退出，不需要按 `F9`，也不需要任何参数。

agent 启动 Q3 一轮：

```powershell
& "$env:LOCALAPPDATA\Programs\AutoHotkey\v2\AutoHotkey64.exe" ".\simulation\automation\Q3PracticeOneRound.ahk"
```

Q4 使用同样命令，仅将脚本名替换为 `Q4PracticeOneRound.ahk`。

任何时刻按 `Esc` 或 `F10` 停止 AHK，并终止该脚本启动的 MATLAB 批处理进程。出现找不到窗口、MATLAB 异常、像素超时等情况时，脚本停止且不再继续点击。

`PostMatlabDelay` 默认是 `0`。通常不必改，完成弹窗由 10 ms 像素轮询等待；仅当应用渲染确实需要额外缓冲时再设为几十毫秒。

## MATLAB 入口

`Q3.m` 和 `Q4.m` 各自包含路径初始化、线上/离线分支和对应 CSV 追加逻辑。修改文件顶部的 `offlineSet`：`0` 连接本机 2026 演练接口，`1` 使用 `simulation/offline` 离线环境。`support/` 仅存放入口调用的官方客户端与队号读取支持文件，不作为单独交付入口。
