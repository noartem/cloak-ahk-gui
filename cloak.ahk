#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent

; =========================================================
; Cloak OTP Tray (AHK v2)
; - Tray left-click OR Win+Alt+O toggles popup
; - Popup bottom-right of PRIMARY work area with 16px margins
; - `cloak list` runs hidden (no terminal window)
; - Refresh aligned to UTC TOTP boundary (30s) + countdown
; - Keep focused row index on refresh
; - Click row or press Enter => copy OTP (excluded from clipboard history) + CLOSE window
; - Esc hides + destroys window (fully closes)
; - Status wraps + order: Copied; Rows; Last Update; Next refresh in
; =========================================================

global MARGIN_PX := 16
global TOTP_PERIOD := 30
global COUNTDOWN_TICK_MS := 250

global CLOAK_CMD := "cloak"

global gGui := 0
global gLv := 0
global gStatus := 0
global gVisible := false
global gRowCount := 0
global gLastUpdateStr := ""
global gNextRefreshAtUnix := 0
global gTimersOn := false

; For Enter/Esc without HotIf: hook WM_KEYDOWN only while popup exists/visible
global gPrevKeyHook := 0

; -------------------------
; Tray + hotkey
; -------------------------
A_TrayMenu.Delete()
A_TrayMenu.Add("Show OTPs (Win+Alt+O)", (*) => TogglePopup())
A_TrayMenu.Add("Refresh now", (*) => RefreshAndRender())
A_TrayMenu.Add()
A_TrayMenu.Add("Exit", (*) => ExitApp())
A_TrayMenu.Default := "Show OTPs (Win+Alt+O)"
A_TrayMenu.ClickCount := 1

#!o::TogglePopup() ; Win+Alt+O

; =========================================================
; Popup
; =========================================================
TogglePopup() {
    global gVisible
    if gVisible
        ClosePopup()
    else
        ShowPopup()
}

ShowPopup() {
    global gVisible
    BuildGuiIfNeeded()

    gVisible := true

    ; Measure actual size before positioning
    gGui.Show("Hide AutoSize")

    RefreshAndRender()
    StartTimers()

    ; Position by real size so margins look equal and no right-side clamp
    gGui.GetPos(&x, &y, &w, &h)
    PositionBottomRight(w, h)

    gGui.Show()
    WinActivate("ahk_id " gGui.Hwnd)

    ; If nothing focused yet -> focus first row
    if (GetFocusedRowIndex() = 0)
        FocusRow(1)

    HookKeys(true)
}

ClosePopup(*) {
    global gVisible, gGui

    StopTimers()
    HookKeys(false)

    if gGui {
        try gGui.Hide()
        try gGui.Destroy()
    }

    gGui := 0, gLv := 0, gStatus := 0
    gVisible := false
}

BuildGuiIfNeeded() {
    global gGui, gLv, gStatus

    if gGui
        return

    gGui := Gui("+AlwaysOnTop -MinimizeBox +ToolWindow", "Cloak OTP")
    gGui.MarginX := 12
    gGui.MarginY := 12

    gLv := gGui.AddListView("w300 r10 -Multi", ["Account", "OTP"])
    gLv.ModifyCol(1, 205)
    gLv.ModifyCol(2, 75)
    gLv.OnEvent("Click", OnRowClick)

    ; Wrap-enabled status line (AutoSize will expand window height if needed)
    gStatus := gGui.AddText("w300 cGray Wrap", "")
    gStatus.Text := ""  ; initialize

    ; Close by X or click outside
    gGui.OnEvent("Close", (*) => ClosePopup())
    OnMessage(0x0006, WM_ACTIVATE) ; WM_ACTIVATE

    ; GUI "Escape" event (works in many cases)
    gGui.OnEvent("Escape", (*) => ClosePopup())
}

WM_ACTIVATE(wParam, lParam, msg, hwnd) {
    global gGui, gVisible
    if !gVisible || !gGui
        return
    if (hwnd != gGui.Hwnd)
        return
    ; WA_INACTIVE
    if ((wParam & 0xFFFF) = 0)
        ClosePopup()
}

PositionBottomRight(w, h) {
    global gGui, MARGIN_PX
    MonitorGetWorkArea(1, &L, &T, &R, &B)
    x := R - w - MARGIN_PX
    y := B - h - MARGIN_PX
    gGui.Move(x, y, w, h)
}

; =========================================================
; Key handling (Enter/Esc) without HotIf
; =========================================================
HookKeys(enable) {
    global gPrevKeyHook
    if enable {
        if !gPrevKeyHook
            gPrevKeyHook := OnMessage(0x0100, WM_KEYDOWN) ; WM_KEYDOWN
    } else {
        if gPrevKeyHook {
            OnMessage(0x0100, WM_KEYDOWN, 0)
            gPrevKeyHook := 0
        }
    }
}

WM_KEYDOWN(wParam, lParam, msg, hwnd) {
    global gGui, gVisible
    if !gVisible || !gGui
        return
    if !WinActive("ahk_id " gGui.Hwnd)
        return

    vk := wParam & 0xFF

    if (vk = 0x0D) { ; Enter
        CopyFocusedRowAndClose()
        return 0
    }
    if (vk = 0x1B) { ; Esc
        ClosePopup()
        return 0
    }
}

; =========================================================
; Timers: UTC aligned refresh + countdown
; =========================================================
StartTimers() {
    global gTimersOn
    if gTimersOn
        return
    gTimersOn := true

    ScheduleNextAlignedRefresh()
    SetTimer(CountdownTick, COUNTDOWN_TICK_MS)
    CountdownTick()
}

StopTimers() {
    global gTimersOn
    if !gTimersOn
        return
    gTimersOn := false

    SetTimer(RefreshAligned, 0)
    SetTimer(CountdownTick, 0)
}

ScheduleNextAlignedRefresh() {
    global gVisible, TOTP_PERIOD, gNextRefreshAtUnix
    if !gVisible
        return

    now := GetUnixUtcSeconds()
    rem := Mod(now, TOTP_PERIOD)
    secsLeft := TOTP_PERIOD - rem
    if (secsLeft = 0)
        secsLeft := TOTP_PERIOD

    ; refresh slightly AFTER boundary so new code is definitely active
    gNextRefreshAtUnix := now + secsLeft

    ms := (secsLeft * 1000) + 120
    SetTimer(RefreshAligned, -ms) ; one-shot
}

RefreshAligned(*) {
    RefreshAndRender()
    ScheduleNextAlignedRefresh()
}

CountdownTick(*) {
    UpdateStatus()
}

GetUnixUtcSeconds() {
    ft := Buffer(8, 0)
    DllCall("Kernel32\GetSystemTimeAsFileTime", "Ptr", ft.Ptr)
    lo := NumGet(ft, 0, "UInt")
    hi := NumGet(ft, 4, "UInt")
    t  := (hi << 32) | lo
    return Floor((t - 116444736000000000) / 10000000)
}

; =========================================================
; Refresh + render (preserve focused row index)
; =========================================================
RefreshAndRender(*) {
    global gVisible, gLv, gRowCount, gLastUpdateStr

    if !gVisible || !gLv
        return

    prevFocus := GetFocusedRowIndex()
    if (prevFocus = 0)
        prevFocus := 1

    raw := ""
    try raw := RunCloakListHidden()
    catch as e {
        gLastUpdateStr := "error"
        UpdateStatus("Error: " e.Message)
        return
    }

    if (Trim(raw) = "") {
        gLastUpdateStr := "empty"
        UpdateStatus("No output from cloak list")
        return
    }

    items := ParseCloakList(raw)

    gLv.Opt("-Redraw")
    gLv.Delete()
    for item in items
        gLv.Add("", item.account, item.otp)
    gLv.Opt("+Redraw")

    gRowCount := items.Length
    gLastUpdateStr := FormatTime(A_Now, "HH:mm:ss")

    ; restore focus by index
    if (gRowCount > 0) {
        if (prevFocus > gRowCount)
            prevFocus := gRowCount
        FocusRow(prevFocus)
    }

    UpdateStatus()
}

ParseCloakList(raw) {
    items := []
    acc := "", otp := ""

    raw := StrReplace(raw, "`r`n", "`n")
    raw := StrReplace(raw, "`r", "`n")

    for line in StrSplit(raw, "`n") {
        line := Trim(line)
        if RegExMatch(line, "i)^Account:\s*(.+)$", &m) {
            acc := Trim(m[1])
            continue
        }
        if RegExMatch(line, "i)^TOTP:\s*([0-9]+)\s*$", &m) {
            otp := m[1]
            if (acc != "" && otp != "") {
                items.Push({account: acc, otp: otp})
                acc := "", otp := ""
            }
        }
    }
    return items
}

GetFocusedRowIndex() {
    global gLv
    return gLv ? gLv.GetNext(0, "F") : 0
}

FocusRow(row) {
    global gLv
    if !gLv || row <= 0
        return
    gLv.Modify(0, "-Select -Focus")
    gLv.Modify(row, "Select Focus Vis")
}

; =========================================================
; Copy (click or Enter) + CLOSE
; =========================================================
OnRowClick(lv, row) {
    if (row <= 0)
        return
    CopyRowAndClose(row)
}

CopyFocusedRowAndClose() {
    global gLv
    if !gLv
        return
    row := GetFocusedRowIndex()
    if (row <= 0)
        row := gLv.GetNext(0) ; selected fallback
    if (row <= 0)
        return
    CopyRowAndClose(row)
}

CopyRowAndClose(row) {
    CopyRow(row)
    ClosePopup()
}

CopyRow(row) {
    global gLv
    otp := gLv.GetText(row, 2)
    if (otp = "")
        return

    SetClipboardNoHistory(otp)
}

SetClipboardNoHistory(text) {
    try {
        fmtExclude := DllCall("User32\RegisterClipboardFormatW", "Str", "ExcludeClipboardContentFromMonitorProcessing", "UInt")
        if !fmtExclude
            return false

        bytes := (StrPut(text, "UTF-16") * 2)
        hMem := DllCall("Kernel32\GlobalAlloc", "UInt", 0x0042, "UPtr", bytes, "UPtr") ; MOVEABLE|ZEROINIT
        if !hMem
            return false

        pMem := DllCall("Kernel32\GlobalLock", "UPtr", hMem, "UPtr")
        if !pMem {
            DllCall("Kernel32\GlobalFree", "UPtr", hMem)
            return false
        }

        StrPut(text, pMem, "UTF-16")
        DllCall("Kernel32\GlobalUnlock", "UPtr", hMem)

        if !DllCall("User32\OpenClipboard", "UPtr", 0)
            return false

        DllCall("User32\EmptyClipboard")
        DllCall("User32\SetClipboardData", "UInt", fmtExclude, "UPtr", 0)
        if !DllCall("User32\SetClipboardData", "UInt", 13, "UPtr", hMem) { ; CF_UNICODETEXT
            DllCall("User32\CloseClipboard")
            DllCall("Kernel32\GlobalFree", "UPtr", hMem)
            return false
        }

        DllCall("User32\CloseClipboard")
        return true
    } catch {
        try DllCall("User32\CloseClipboard")
        return false
    }
}

UpdateStatus(extra := "") {
    global gStatus, gLastUpdateStr, gNextRefreshAtUnix

    if !gStatus
        return

    now := GetUnixUtcSeconds()
    secsLeft := (gNextRefreshAtUnix > now)
        ? (gNextRefreshAtUnix - now)
        : 0

    parts := []

    if (gLastUpdateStr != "")
        parts.Push("Last Update: " gLastUpdateStr)

    parts.Push("Next refresh in " secsLeft "s")

    if (extra != "")
        parts.Push(extra)

    txt := ""
    for i, p in parts
        txt .= (i=1 ? "" : "; ") p

    gStatus.Text := txt
}

; =========================================================
; Cloak runner (hidden)
; =========================================================
RunCloakListHidden() {
    global CLOAK_CMD
    tmp := A_Temp "\cloak_" A_TickCount ".txt"
    cmd := A_ComSpec ' /c ""' CLOAK_CMD '" list > "' tmp '" 2>&1"'
    RunWait(cmd, , "Hide")
    out := FileRead(tmp, "UTF-8")
    FileDelete(tmp)
    return out
}
