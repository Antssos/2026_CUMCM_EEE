#Requires AutoHotkey v2.0
#SingleInstance Force
#Warn All, Off
#UseHook True

; Q4PracticeOneRound.ahk
; One problem-4 PRACTICE round only. It has no formal-test route.
; Launching this script runs one round immediately. Esc / F10 = emergency stop.

; ================= USER MUST EDIT THESE CONFIGURATION VALUES ==============
Config := {
    ; Exact title, ahk_exe, or an unambiguous AHK window selector.
    TargetWindow: "无线电干扰源环境模拟器",

    ; MATLAB executable and the batch bridge supplied beside this script.
    MatlabExe: "C:\Program Files\MATLAB\R2025b\bin\matlab.exe",
    MatlabScript: A_ScriptDir "\Q4.m",
    MatlabWorkingDir: A_ScriptDir "\..\..\src\matlab",

    ; All coordinates are TARGET WINDOW CLIENT coordinates. Fill with F8.
    StartQ4: {X: 1169, Y: 1199},          ; "开始问题4演练测试"
    Confirm: {X: 1067, Y: 1372},          ; completion dialog "确认"
    ReturnPractice: {X: 1379, Y: 655},   ; "返回演练测试"

    ; The mouse is moved onto Confirm before polling, so its hover color becomes
    ; a reliable positive feature together with stable popup/background pixels.
    DialogPixels: [
        {X: 1063, Y: 1350, Color: 0x0E594C}, ; 确认按钮悬停绿色
        {X: 1104, Y: 1063, Color: 0xFFFFFF}, ; 弹窗正文白色
        {X: 947, Y: 1354, Color: 0xF8F9FA},  ; 弹窗底部浅色
        {X: 281, Y: 1308, Color: 0x8E9395}   ; 外围灰色遮罩
    ],

    ColorTolerance: 20,                ; tolerate minor rendering differences
    PollPeriodMs: 1,                    ; high-frequency completion polling
    DialogTimeoutMs: 5000,              ; allow slower simulator dialog rendering
    ActivateTimeoutMs: 2000,
    StartToMatlabDelayMs: 2000,             ; start MATLAB immediately after entry
    PostMatlabDelay: 0,                 ; normally 0; polling handles rendering
    ConfirmHoverDelayMs: 100,           ; allow hover/click target to stabilize
    AfterConfirmDelayMs: 20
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
global CompletionHandled := false

; CoordMode is thread-local in AutoHotkey. Every hotkey/timer thread must
; reapply this setting, otherwise a moved simulator window breaks all clicks.
SetClientCoordMode() {
    CoordMode "Mouse", "Client"
    CoordMode "Pixel", "Client"
}

$F8::CalibrationMode()
$^F8::CalibrationMode()
Esc::EmergencyStop()
F10::EmergencyStop()

SetTimer(RunOneTest, -1)

RunOneTest() {
    global IsRunning, Config, CompletionHandled
    SetClientCoordMode()

    if IsRunning {
        MsgBox "一轮演练正在执行。Esc 可紧急停止。", "Q4 演练自动化", "Icon!"
        return
    }

    IsRunning := true
    try {
        ValidateConfig()
        roundStartedAt := A_TickCount
        ClickStartTest()
        Sleep Config.StartToMatlabDelayMs
        CompletionHandled := false
        RunMatlabAsync()
        ClickConfirmUntilFixedReturn(roundStartedAt)

        if Config.PostMatlabDelay > 0
            Sleep Config.PostMatlabDelay

        if !CompletionHandled {
            ActivateTargetWindow()
            if !WaitForFinishDialog()
                throw Error("等待完成弹窗超时；为避免误点，脚本没有点击确认或返回。")
            ClickConfirm()
            CompletionHandled := true
        }
        Sleep Config.AfterConfirmDelayMs
        ClickReturn()
        ExitApp
    } catch Error as err {
        MsgBox err.Message, "Q4 演练自动化已停止", "Iconx"
    } finally {
        IsRunning := false
    }
}

RunMatlabAsync() {
    global Config, MatlabPid

    escapedScript := StrReplace(Config.MatlabScript, "'", "''")
    batchExpression := "run('" . escapedScript . "')"
    quote := Chr(34)
    commandLine := quote . Config.MatlabExe . quote . " -batch " . quote . batchExpression . quote

    MatlabPid := 0
    Run(commandLine, Config.MatlabWorkingDir, "Hide", &MatlabPid)
    if !MatlabPid
        throw Error("无法启动 MATLAB。")
}

ClickConfirmUntilFixedReturn(roundStartedAt) {
    global CompletionHandled
    clickFrom := roundStartedAt + 16000
    returnAt := roundStartedAt + 16500

    while A_TickCount < clickFrom
        Sleep Min(50, clickFrom - A_TickCount)
    while A_TickCount < returnAt {
        try ForceClickConfirm()
        Sleep 100
    }
    CompletionHandled := true
}

CompletionOverlayVisible() {
    global Config
    sample := Config.DialogPixels[4]
    try color := PixelGetColor(sample.X, sample.Y, "RGB")
    catch
        return false
    return ColorNear(color, sample.Color, 35)
}

ForceClickConfirm() {
    global Config
    ActivateTargetWindow()
    MouseMove Config.Confirm.X, Config.Confirm.Y, 0
    Click "Down"
    Sleep 25
    Click "Up"
}

DismissExistingFinishDialog() {
    global Config
    ActivateTargetWindow()
    MouseMove Config.Confirm.X, Config.Confirm.Y, 0
    Sleep 80
    if !DialogPixelsMatch()
        return

    ; A previous interrupted round may have left its completion dialog open.
    ; Close only when the same multi-pixel signature used after MATLAB matches.
    ClickConfirm()
    Sleep Config.AfterConfirmDelayMs
    ClickReturn()
    Sleep 150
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
    MouseMove Config.StartQ4.X, Config.StartQ4.Y, 0
    Click
}

WaitForFinishDialog() {
    global Config
    ActivateTargetWindow()
    MouseMove Config.Confirm.X, Config.Confirm.Y, 0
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
    ; Fast path: check the hovered confirm button and popup body first.
    fastMatches := 0
    for index, sample in Config.DialogPixels {
        if index > 2
            break
        try actualColor := PixelGetColor(sample.X, sample.Y, "RGB")
        catch
            return false
        if ColorNear(actualColor, sample.Color, Config.ColorTolerance)
            fastMatches += 1
    }
    if fastMatches >= 2
        return true

    matches := fastMatches
    for index, sample in Config.DialogPixels {
        if index <= 2
            continue
        try actualColor := PixelGetColor(sample.X, sample.Y, "RGB")
        catch
            return false
        if ColorNear(actualColor, sample.Color, Config.ColorTolerance)
            matches += 1
    }
    return matches >= 2
}

ClickConfirm() {
    global Config
    ActivateTargetWindow()
    MouseMove Config.Confirm.X, Config.Confirm.Y, 0
    Sleep Config.ConfirmHoverDelayMs
    Click
}

ClickReturn() {
    global Config
    ActivateTargetWindow()
    MouseMove Config.ReturnPractice.X, Config.ReturnPractice.Y, 0
    Click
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
    SetClientCoordMode()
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
