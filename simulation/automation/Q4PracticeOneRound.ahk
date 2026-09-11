#Requires AutoHotkey v2.0
#SingleInstance Force
#Warn All, Off
#UseHook True

; Q4PracticeOneRound.ahk
; One problem-4 PRACTICE round only. It has no formal-test route.
; F9 = run one round; F8 = show coordinates/color for calibration;
; Esc / F10 = emergency stop. Do not run before completing the config below.

; ================= USER MUST EDIT THESE CONFIGURATION VALUES ==============
Config := {
    ; Exact title, ahk_exe, or an unambiguous AHK window selector.
    TargetWindow: "无线电干扰源环境模拟器",

    ; MATLAB executable and the batch bridge supplied beside this script.
    MatlabExe: "C:\Program Files\MATLAB\R2025b\bin\matlab.exe",
    MatlabScript: A_ScriptDir "\Q4.m",
    MatlabWorkingDir: ".src\matlab",

    ; All coordinates are TARGET WINDOW CLIENT coordinates. Fill with F8.
    StartQ4: {X: 1169, Y: 1099},          ; "开始问题4演练测试"
    Confirm: {X: 1047, Y: 1359},          ; completion dialog "确认"
    ReturnPractice: {X: 1379, Y: 573},   ; "返回演练测试"

    ; Use 2 to 4 pixels jointly. All must match before clicking Confirm.
    ; Typical choices: two green pixels inside Confirm, one white dialog pixel,
    ; one dim gray overlay pixel. Colors use 0xRRGGBB and come from F8.
    ; Delete unused entries if you prefer only two or three joint samples.
    DialogPixels: [
        {X: 1104, Y: 1063, Color: 0xFFFFFF}, ; 弹窗白色背景
        {X: 1047, Y: 1359, Color: 0x0E594C}, ; 确认按钮绿色
        {X: 947, Y: 1354, Color: 0xF8F9FA}  ; 按钮区域浅色像素
    ],

    ColorTolerance: 10,                ; recommended: 5 to 15 RGB levels
    PollPeriodMs: 10,                   ; completion-dialog polling period
    DialogTimeoutMs: 30000,             ; never click after this timeout
    ActivateTimeoutMs: 2000,
    StartToMatlabDelayMs: 5000,         ; fixed practice-start wait
    PostMatlabDelay: 0,                 ; normally 0; polling handles rendering
    AfterConfirmDelayMs: 200
}
; ===========================================================================

; Keep mouse, pixel and click coordinates in the same physical client space
; on displays using non-100% Windows scaling.
try DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
CoordMode "Mouse", "Client"
CoordMode "Pixel", "Client"
TraySetIcon(A_AhkPath)
SetMouseDelay -1
SetWinDelay -1
SetControlDelay -1
Thread "Interrupt", 0

global IsRunning := false
global MatlabPid := 0

$F9::RunOneTest()
$F8::CalibrationMode()
$^F8::CalibrationMode()
Esc::EmergencyStop()
F10::EmergencyStop()

; Double-clicking never starts a test. This explicit opt-in argument permits
; a deliberately launched one-round run, for example from Codex.
if A_Args.Length = 1 && A_Args[1] = "--run"
    SetTimer(RunOneTest, -1)
else
    SetTimer(ShowReadyTip, -1)

ShowReadyTip() {
    ToolTip "Q4 AHK 已加载`nF8 / Ctrl+F8：标定`nF9：执行一轮`nEsc / F10：停止"
    SetTimer ClearToolTip, -3500
}

RunOneTest() {
    global IsRunning, Config

    if IsRunning {
        MsgBox "一轮演练正在执行。Esc 可紧急停止。", "Q4 演练自动化", "Icon!"
        return
    }

    IsRunning := true
    try {
        ValidateConfig()
        ClickStartTest()
        Sleep Config.StartToMatlabDelayMs
        RunMatlab()

        if Config.PostMatlabDelay > 0
            Sleep Config.PostMatlabDelay

        ActivateTargetWindow()
        if !WaitForFinishDialog()
            throw Error("等待完成弹窗超时；为避免误点，脚本没有点击确认或返回。")

        ClickConfirm()
        Sleep Config.AfterConfirmDelayMs
        ClickReturn()
        ToolTip "Q4 演练单轮完成。"
        SetTimer ClearToolTip, -2000
    } catch Error as err {
        MsgBox err.Message, "Q4 演练自动化已停止", "Iconx"
    } finally {
        IsRunning := false
    }
}

ActivateTargetWindow() {
    global Config

    hwnd := WinExist(Config.TargetWindow)
    if !hwnd
        throw Error("找不到目标窗口：`n" Config.TargetWindow)

    WinActivate "ahk_id " hwnd
    if !WinWaitActive("ahk_id " hwnd, , Config.ActivateTimeoutMs / 1000)
        throw Error("无法激活目标窗口：`n" Config.TargetWindow)
    return hwnd
}

ClickStartTest() {
    global Config
    ActivateTargetWindow()
    Click Config.StartQ4.X, Config.StartQ4.Y
}

RunMatlab() {
    global Config, MatlabPid

    escapedScript := StrReplace(Config.MatlabScript, "'", "''")
    batchExpression := "run('" . escapedScript . "')"
    quote := Chr(34)
    commandLine := quote . Config.MatlabExe . quote . " -batch " . quote . batchExpression . quote

    MatlabPid := 0
    exitCode := RunWait(commandLine, Config.MatlabWorkingDir, "Hide", &MatlabPid)
    MatlabPid := 0
    if exitCode != 0
        throw Error("MATLAB 非正常结束，退出码：" exitCode)
}

WaitForFinishDialog() {
    global Config
    deadline := A_TickCount + Config.DialogTimeoutMs
    while A_TickCount < deadline {
        if DialogPixelsMatch()
            return true
        Sleep Config.PollPeriodMs
    }
    return false
}

DialogPixelsMatch() {
    global Config
    if !WinActive(Config.TargetWindow) {
        try ActivateTargetWindow()
        catch
            return false
    }
    for sample in Config.DialogPixels {
        try actualColor := PixelGetColor(sample.X, sample.Y, "RGB")
        catch
            return false
        if !ColorNear(actualColor, sample.Color, Config.ColorTolerance)
            return false
    }
    return true
}

ClickConfirm() {
    global Config
    ActivateTargetWindow()
    Click Config.Confirm.X, Config.Confirm.Y
}

ClickReturn() {
    global Config
    ActivateTargetWindow()
    Click Config.ReturnPractice.X, Config.ReturnPractice.Y
}

ColorNear(actual, expected, tolerance) {
    actualR := (actual >> 16) & 0xFF
    actualG := (actual >> 8) & 0xFF
    actualB := actual & 0xFF
    expectedR := (expected >> 16) & 0xFF
    expectedG := (expected >> 8) & 0xFF
    expectedB := expected & 0xFF
    return Abs(actualR - expectedR) <= tolerance
        && Abs(actualG - expectedG) <= tolerance
        && Abs(actualB - expectedB) <= tolerance
}

CalibrationMode() {
    ToolTip
    Sleep 60
    MouseGetPos &x, &y
    try color := PixelGetColor(x, y, "RGB")
    catch {
        color := 0
    }
    title := WinGetTitle("A")
    ToolTip Format(
        "Client X/Y: {1}, {2}`nRGB: #{3:06X}`nAHK Color: 0x{3:06X}`nActive: {4}",
        x, y, color, title
    )
    SetTimer ClearToolTip, -8000
}

EmergencyStop() {
    global MatlabPid
    if MatlabPid && ProcessExist(MatlabPid)
        ProcessClose MatlabPid
    ExitApp
}

ClearToolTip() {
    ToolTip
}

ValidateConfig() {
    global Config
    if Config.TargetWindow = "" || InStr(Config.TargetWindow, "CHANGE_ME")
        throw Error("请先填写 Config.TargetWindow。")
    if !FileExist(Config.MatlabExe)
        throw Error("MATLAB 路径不存在：`n" Config.MatlabExe)
    if !FileExist(Config.MatlabScript)
        throw Error("MATLAB .m 文件不存在：`n" Config.MatlabScript)
    if !DirExist(Config.MatlabWorkingDir)
        throw Error("MATLAB 工作目录不存在：`n" Config.MatlabWorkingDir)

    RequirePoint(Config.StartQ4, "开始问题4演练测试")
    RequirePoint(Config.Confirm, "确认")
    RequirePoint(Config.ReturnPractice, "返回演练测试")
    if Config.DialogPixels.Length < 2 || Config.DialogPixels.Length > 4
        throw Error("DialogPixels 必须配置 2 到 4 个固定像素。")
    for sample in Config.DialogPixels {
        if !IsNumber(sample.X) || !IsNumber(sample.Y) || !IsNumber(sample.Color)
            throw Error("DialogPixels 中存在未标定的 X、Y 或 Color。")
    }
    if Config.PollPeriodMs < 1 || Config.DialogTimeoutMs < Config.PollPeriodMs
        throw Error("轮询周期或超时配置无效。")
}

RequirePoint(point, name) {
    if !IsNumber(point.X) || !IsNumber(point.Y)
        throw Error("请先用 F8 标定“" name "”的客户区坐标。")
}
