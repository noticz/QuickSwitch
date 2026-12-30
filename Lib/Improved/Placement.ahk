; Native menu dimensions are available only after Windows lays out the popup.
; Use a short-lived native timer, like the existing menu-dismissal timer.
StartMenuDock() {
    global MenuDockSide, IsDialogClosed, DialogId, MenuDockTries
    static callback := RegisterCallback("DockVisibleMenu", "F", 4)
    if (MenuDockSide = 1 || IsDialogClosed)
        return
    WinGetClass, class, % "ahk_id " DialogId
    if (class != "#32770")
        return
    MenuDockTries := 0
    DllCall("SetTimer", "Ptr", A_ScriptHwnd, "Ptr", 2, "UInt", 10, "Ptr", callback)
}

DockVisibleMenu(owner, message, timer, tick) {
    global DialogId, MenuDockSide, MenuDockTries
    if (++MenuDockTries > 25 || !DllCall("IsWindow", "Ptr", DialogId)) {
        DllCall("KillTimer", "Ptr", owner, "Ptr", timer)
        return
    }
    menuWindow := 0
    Loop {
        menuWindow := DllCall("FindWindowEx", "Ptr", 0, "Ptr", menuWindow, "Str", "#32768", "Ptr", 0, "Ptr")
        if !menuWindow
            return
        pid := 0
        DllCall("GetWindowThreadProcessId", "Ptr", menuWindow, "UIntP", pid)
        if (pid = DllCall("GetCurrentProcessId") && DllCall("IsWindowVisible", "Ptr", menuWindow))
            break
    }
    DllCall("KillTimer", "Ptr", owner, "Ptr", timer)
    PlaceAtVisibleDialogEdge(DialogId, menuWindow, MenuDockSide)

}

MenuDockLayout(dx, dy, dw, mw, mh, left, top, right, dockWorkBottom, side) {
    gap := 0
    newX := dx
    if (dw + mw + gap <= right - left) {
        if (side = 2)
            newX := Max(left + mw + gap, Min(dx, right - dw))
        else
            newX := Max(left, Min(dx, right - dw - mw - gap))
    }
    ; If both cannot fit, keep the dialog in place and the menu on-screen.
    mx := side = 2 ? newX - mw - gap : newX + dw + gap
    return {dialogX: newX, menuX: Max(left, Min(mx, right - mw))
          , menuY: Max(top, Min(dy, dockWorkBottom - mh))}
}



; Use visible DWM frames instead of invisible resize margins. All coordinates
; in this operation use a per-monitor-aware thread context where available.
PlaceAtVisibleDialogEdge(dialogHwnd, dockHwnd, side, matchHeight := false, allowMove := true) {
    static dpiProc := DllCall("GetProcAddress", "Ptr", DllCall("GetModuleHandle", "Str", "user32", "Ptr"), "AStr", "SetThreadDpiAwarenessContext", "Ptr")
    previousDpi := dpiProc ? DllCall(dpiProc, "Ptr", -4, "Ptr") : 0
    try {
        d := VisibleDockBounds(dialogHwnd), p := VisibleDockBounds(dockHwnd)
        if (!IsObject(d) || !IsObject(p))
            return
        monitor := DllCall("MonitorFromWindow", "Ptr", dialogHwnd, "UInt", 2, "Ptr")
        VarSetCapacity(mi, 40, 0), NumPut(40, mi, 0, "UInt")
        if !DllCall("GetMonitorInfo", "Ptr", monitor, "Ptr", &mi)
            return
        workLeft := NumGet(mi, 20, "Int"), workTop := NumGet(mi, 24, "Int")
        workRight := NumGet(mi, 28, "Int"), workBottom := NumGet(mi, 32, "Int")
        visibleHeight := matchHeight ? Min(d.h, workBottom-workTop) : p.h
        plan := MenuDockLayout(d.x, d.y, d.w, p.w, visibleHeight, workLeft, workTop, workRight, workBottom, side)
        if !allowMove {
            plan.menuX := side = 2 ? d.x - p.w : d.x + d.w
            plan.menuY := d.y
        } else if (plan.dialogX != d.x) {
            DllCall("SetWindowPos", "Ptr", dialogHwnd, "Ptr", 0, "Int", plan.dialogX - d.insetX, "Int", d.rawY, "Int", 0, "Int", 0, "UInt", 0x15)
            ; GetWindowRect reflects a move immediately; DWM may lag one frame.
            VarSetCapacity(actual, 16, 0)
            if DllCall("GetWindowRect", "Ptr", dialogHwnd, "Ptr", &actual)
                d.x += NumGet(actual, 0, "Int") - d.rawX
            plan.menuX := side = 2 ? d.x - p.w : d.x + d.w
            plan.menuX := Max(workLeft, Min(plan.menuX, workRight - p.w))
        }
        targetX := plan.menuX - p.insetX, targetY := plan.menuY - p.insetY
        targetHeight := matchHeight ? visibleHeight + p.rawH - p.h : p.rawH
        if (targetX != p.rawX || targetY != p.rawY || targetHeight != p.rawH)
            DllCall("SetWindowPos", "Ptr", dockHwnd, "Ptr", 0, "Int", targetX, "Int", targetY, "Int", p.rawW, "Int", targetHeight, "UInt", 0x14)
        return targetHeight
    } finally {
        if previousDpi
            DllCall(dpiProc, "Ptr", previousDpi, "Ptr")
    }
}
VisibleDockBounds(hwnd) {
    VarSetCapacity(raw, 16, 0), VarSetCapacity(frame, 16, 0)
    if !DllCall("GetWindowRect", "Ptr", hwnd, "Ptr", &raw)
        return
    rawX := NumGet(raw, 0, "Int"), rawY := NumGet(raw, 4, "Int")
    rawW := NumGet(raw, 8, "Int") - rawX, rawH := NumGet(raw, 12, "Int") - rawY
    x := rawX, y := rawY, w := rawW, h := rawH
    if (DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hwnd, "UInt", 9, "Ptr", &frame, "UInt", 16, "Int") = 0) {
        fw := NumGet(frame, 8, "Int") - NumGet(frame, 0, "Int")
        fh := NumGet(frame, 12, "Int") - NumGet(frame, 4, "Int")
        if (fw > 0 && fh > 0) {
            x := NumGet(frame, 0, "Int"), y := NumGet(frame, 4, "Int"), w := fw, h := fh
        }
    }
    return {x:x, y:y, w:w, h:h, rawX:rawX, rawY:rawY, rawW:rawW, rawH:rawH, insetX:x-rawX, insetY:y-rawY}
}
