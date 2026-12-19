; Popup mode uses the Windows move/size-ended event, not a guessed delay.
ArmPopupFollow() {
    global FollowDialog, DialogId, MenuFollowMode, MenuDockSide, IsDialogClosed
    static hook := 0, callback := RegisterCallback("PopupMoveEvent", "", 7)
    SetTimer, ReopenFollowPopup, Off
    FollowDialog := 0
    if !CanReopenDialogMenu()
        return
    FollowDialog := DialogId
    if !hook
        hook := DllCall("SetWinEventHook", "UInt", 0xA, "UInt", 0xB, "Ptr", 0
                      , "Ptr", callback, "UInt", 0, "UInt", 0, "UInt", 0, "Ptr")
}
CanReopenDialogMenu() {
    global ShowAfterDrag, MenuDockSide, MenuFollowMode, DialogAction, IsDialogClosed
    if (IsDialogClosed || DialogAction = -1)
        return false
    if (MenuDockSide != 1 && MenuFollowMode = 3)
        return false
    return ShowAfterDrag || (MenuDockSide != 1 && MenuFollowMode = 2)
}
PopupMoveEvent(hook, event, hwnd, objectId, childId, threadId, eventTime) {
    global FollowDialog
    static _moving := 0, _startX := 0, _startY := 0
    if (!FollowDialog || hwnd != FollowDialog)
        return
    if (event = 0xA) {
        SetTimer, ReopenFollowPopup, Off
        WinGetPos, _startX, _startY,,, % "ahk_id " hwnd
        _moving := hwnd
        return
    }
    if (_moving != hwnd)
        return
    _moving := 0
    WinGetPos, _endX, _endY,,, % "ahk_id " hwnd
    if (_endX != "" && _endY != "" && (_endX != _startX || _endY != _startY))
        SetTimer, ReopenFollowPopup, -80
}
ReopenFollowPopup() {
    global FollowDialog, DialogId
    if (FollowDialog && FollowDialog = DialogId && CanReopenDialogMenu()
     && WinActive("ahk_id " FollowDialog))
        ShowMenu()
}

ShowFollowingPanel() {
    global DialogId, PanelHwnd, PanelRows, PanelImages, PanelDialog
    global IconsSize, ShowIcons, MainFont, MainFontSize, GuiColor, DarkTheme, PanelPaintWidth, PanelPaintHeight, PanelCloseHwnd
    CloseFollowingPanel()
    PanelDialog := DialogId
    PanelRows := []
    if !CreateFollowingPanelWindow(PanelDialog)
        return
    Gui, QuickPanel:Margin, 0, 0
    Gui, QuickPanel:Color, % GuiColor
    BuildPaintedPanel(MenuGetHandle("ContextMenu"))
    if (!DllCall("IsWindow", "Ptr", PanelDialog) || !DllCall("IsWindow", "Ptr", PanelHwnd)) {
        CloseFollowingPanel()
        return
    }
    monitor := DllCall("MonitorFromWindow", "Ptr", DialogId, "UInt", 2, "Ptr")
    VarSetCapacity(mi, 40, 0), NumPut(40, mi, 0, "UInt")
    DllCall("GetMonitorInfo", "Ptr", monitor, "Ptr", &mi)
    panelWidth := Min(PanelPaintWidth + 50, NumGet(mi, 28, "Int") - NumGet(mi, 20, "Int") - 2)
    VarSetCapacity(dialogRect, 16, 0)
    DllCall("GetWindowRect", "Ptr", DialogId, "Ptr", &dialogRect)
    panelHeight := Min(NumGet(dialogRect, 12, "Int") - NumGet(dialogRect, 4, "Int") - 2, NumGet(mi, 32, "Int") - NumGet(mi, 24, "Int") - 2)
    Gui, QuickPanel:Font, s8, Segoe UI
    Gui, QuickPanel:Add, Button, % "x" (panelWidth - 23) " y2 w21 h20 hwndPanelCloseHwnd gCloseFollowingPanel", ×
    if !DllCall("IsWindow", "Ptr", PanelDialog) {
        CloseFollowingPanel()
        return
    }
    Gui, QuickPanel:Show, % "NA w" panelWidth " h" panelHeight, QuickSwitch folders
    Gui, 1:Default
    FollowPanelPosition()
    if PanelHwnd
        SetTimer, FollowPanelPosition, 30
    ; Keep the main dialog-watching loop from invalidating this menu's commands.
    _shownPanel := PanelHwnd
    while (_shownPanel && PanelHwnd = _shownPanel) {
        ; An owner can destroy its panel without sending a GUI close event.
        if (!DllCall("IsWindow", "Ptr", _shownPanel) || !DllCall("IsWindow", "Ptr", PanelDialog)
         || (WinActive("ahk_class #32770") && !WinActive("ahk_id " PanelDialog))) {
            CloseFollowingPanel()
            break
        }
        Sleep, 50
    }
}

CreateFollowingPanelWindow(ownerHwnd) {
    global PanelHwnd
    ; The dialog may close while paths are being collected, or between this
    ; check and the GUI command. Handle both without creating an orphan panel.
    if !DllCall("IsWindow", "Ptr", ownerHwnd)
        return false
    try {
        Gui, QuickPanel:New, +HwndPanelHwnd +ToolWindow -Caption +Border +0x02000000 -DPIScale +Owner%ownerHwnd%
    } catch panelError {
        CloseFollowingPanel()
        if !DllCall("IsWindow", "Ptr", ownerHwnd)
            return false
        throw panelError
    }
    return true
}

FollowPanelPosition() {
    global PanelHwnd, PanelDialog, DialogId, MenuDockSide, PanelCloseHwnd, PanelPaintScroll, PanelPaintHeight
    if (!PanelHwnd || !WinExist("ahk_id " PanelDialog) || PanelDialog != DialogId) {
        CloseFollowingPanel()
        return
    }
    active := DllCall("GetForegroundWindow", "Ptr")
    if (active && active != PanelDialog && active != PanelHwnd && active != A_ScriptHwnd) {
        CloseFollowingPanel()
        return
    }
    ph := PlaceAtVisibleDialogEdge(PanelDialog, PanelHwnd, MenuDockSide, true, !GetKeyState("LButton", "P"))
    if (ph = "")
        return
    newScroll := Max(0, Min(PanelPaintScroll, PanelPaintHeight - ph + 2))
    if (newScroll != PanelPaintScroll) {
        PanelPaintScroll := newScroll
        DllCall("InvalidateRect", "Ptr", PanelHwnd, "Ptr", 0, "Int", false)
    }
}
FollowingPanelEvent() {
    global PanelRows, PinKey, MenuPanelPin
    if (A_GuiEvent != "Normal" && A_GuiEvent != "RightClick" && A_GuiEvent != "DoubleClick")
        return
    if (A_GuiEvent = "RightClick" && PinKey != "RButton")
        return
    command := PanelRows[A_EventInfo]
    if !command
        return
    MenuPanelPin := (A_GuiEvent = "RightClick" && PinKey = "RButton") || GetKeyState(PinKey)
    CloseFollowingPanel()
    SetForegroundWindow(A_ScriptHwnd)
    DllCall("SendMessage", "Ptr", A_ScriptHwnd, "UInt", 0x111, "Ptr", command, "Ptr", 0)
    MenuPanelPin := false
}
CloseFollowingPanel() {
    global PanelHwnd, PanelImages, PanelPaintFont
    SetTimer, FollowPanelPosition, Off
    Gui, QuickPanel:Destroy
    PanelHwnd := 0
    if PanelPaintFont {
        DllCall("DeleteObject", "Ptr", PanelPaintFont)
        PanelPaintFont := 0
    }
    if PanelImages {
        DllCall("Comctl32\ImageList_Destroy", "Ptr", PanelImages)
        PanelImages := 0
    }
}
QuickPanelGuiEscape() {
    CloseFollowingPanel()
}
QuickPanelGuiClose() {
    CloseFollowingPanel()
}


BuildPaintedPanel(menuHandle) {
    global PanelHwnd, PanelRows, PanelImages, IconsSize, ShowIcons, DarkTheme
    global MenuColor, MenuFont, MenuFontSize, MainFont, PanelPaintRows, PanelPaintFont
    global PanelPaintWidth, PanelPaintHeight, PanelPaintScroll, PanelPaintHover, PanelPaintColor
    PanelPaintRows := [], PanelPaintScroll := 0, PanelPaintHover := 0
    PanelPaintColor := MenuColor ? MenuColor : (DarkTheme ? "2B2B2B" : "F0F0F0")
    panelPoints := Max(6, (MenuFontSize > 0 ? MenuFontSize : 9) - 1)
    panelFace := MenuFont != "" ? MenuFont : MainFont
    PanelPaintFont := DllCall("CreateFont", "Int", -Round(panelPoints * A_ScreenDPI / 72), "Int", 0, "Int", 0, "Int", 0, "Int", 400
        , "UInt", 0, "UInt", 0, "UInt", 0, "UInt", 1, "UInt", 0, "UInt", 0, "UInt", 5, "UInt", 0, "Str", panelFace, "Ptr")
    dc := DllCall("GetDC", "Ptr", PanelHwnd, "Ptr")
    oldFont := DllCall("SelectObject", "Ptr", dc, "Ptr", PanelPaintFont, "Ptr")
    PanelImages := DllCall("Comctl32\ImageList_Create", "Int", Max(16, IconsSize), "Int", Max(16, IconsSize), "UInt", 0x21, "Int", 20, "Int", 10, "Ptr")
    itemCount := DllCall("GetMenuItemCount", "Ptr", menuHandle)
    PanelPaintWidth := 240
    rowY := 26
    Loop, % itemCount {
        menuIndex := A_Index - 1
        VarSetCapacity(info, A_PtrSize = 8 ? 80 : 48, 0)
        NumPut(A_PtrSize = 8 ? 80 : 48, info, 0, "UInt"), NumPut(0x183, info, 4, "UInt")
        DllCall("GetMenuItemInfo", "Ptr", menuHandle, "UInt", menuIndex, "Int", true, "Ptr", &info)
        itemType := NumGet(info, 8, "UInt"), itemState := NumGet(info, 12, "UInt")
        itemId := NumGet(info, 16, "UInt"), bitmap := NumGet(info, A_PtrSize = 8 ? 72 : 44, "Ptr")
        VarSetCapacity(textBuffer, 65536, 0)
        DllCall("GetMenuString", "Ptr", menuHandle, "UInt", menuIndex, "Ptr", &textBuffer, "Int", 32768, "UInt", 0x400)
        labelText := StrGet(&textBuffer)
        separator := (itemType & 0x800) != 0
        command := (itemState & 3 || separator) ? 0 : itemId
        rowHeight := separator ? 4 : Max(IconsSize + 6, Round(panelPoints * A_ScreenDPI / 72) + 10)
        iconIndex := -1
        ; GDI handles may be sign-extended. Exclude only null and menu pseudo-handles.
        if (ShowIcons && bitmap != -1 && (bitmap & 0xFFFFFFFF) > 12 && (bitmap & 0xFFFFFFFF) != 0xFFFFFFFF)
            iconIndex := DllCall("Comctl32\ImageList_Add", "Ptr", PanelImages, "Ptr", bitmap, "Ptr", 0)
        plainText := StrReplace(RegExReplace(labelText, "&(?!&)"), "&&", "&")
        VarSetCapacity(size, 8, 0)
        DllCall("GetTextExtentPoint32", "Ptr", dc, "Str", plainText, "Int", StrLen(plainText), "Ptr", &size)
        PanelPaintWidth := Max(PanelPaintWidth, NumGet(size, 0, "Int") + Max(38, IconsSize + 18) + 18)
        PanelRows.Push(command)
        PanelPaintRows.Push({text: labelText, command: command, separator: separator, checked: (itemState & 8), icon: iconIndex, y: rowY, h: rowHeight})
        rowY += rowHeight
    }
    PanelPaintHeight := rowY + 2
    DllCall("SelectObject", "Ptr", dc, "Ptr", oldFont), DllCall("ReleaseDC", "Ptr", PanelHwnd, "Ptr", dc)
    OnMessage(0xF, "PaintFollowingPanel")
    OnMessage(0x14, "PanelEraseBackground")
    OnMessage(0x200, "PaintedPanelMouse")
    OnMessage(0x202, "PaintedPanelClick")
    OnMessage(0x205, "PaintedPanelClick")
    OnMessage(0x20A, "PaintedPanelWheel")
    OnMessage(0x100, "PaintedPanelKey")
}
PanelRGB(hex) {
    value := "0x" . hex
    value += 0
    return ((value & 255) << 16) | (value & 0xFF00) | ((value >> 16) & 255)
}
PanelFill(dc, x, y, w, h, color) {
    VarSetCapacity(rect, 16, 0)
    NumPut(x, rect, 0, "Int"), NumPut(y, rect, 4, "Int"), NumPut(x+w, rect, 8, "Int"), NumPut(y+h, rect, 12, "Int")
    brush := DllCall("CreateSolidBrush", "UInt", color, "Ptr")
    DllCall("FillRect", "Ptr", dc, "Ptr", &rect, "Ptr", brush)
    DllCall("DeleteObject", "Ptr", brush)
}
PaintFollowingPanel(wParam, lParam, msg, hwnd) {
    global PanelHwnd, PanelPaintRows, PanelPaintFont, PanelPaintScroll, PanelPaintHover, PanelPaintColor, PanelImages, IconsSize, DarkTheme
    if (hwnd != PanelHwnd || !PanelHwnd)
        return
    VarSetCapacity(ps, 80, 0), VarSetCapacity(client, 16, 0)
    dc := DllCall("BeginPaint", "Ptr", hwnd, "Ptr", &ps, "Ptr")
    DllCall("GetClientRect", "Ptr", hwnd, "Ptr", &client)
    w := NumGet(client, 8, "Int"), h := NumGet(client, 12, "Int")
    ; Compose a whole frame off-screen, then copy it in a single operation.
    ; Never expose the background-clear stage while hovering between rows.
    memoryDC := DllCall("CreateCompatibleDC", "Ptr", dc, "Ptr")
    bitmap := DllCall("CreateCompatibleBitmap", "Ptr", dc, "Int", Max(1, w), "Int", Max(1, h), "Ptr")
    if (memoryDC && bitmap) {
        previousBitmap := DllCall("SelectObject", "Ptr", memoryDC, "Ptr", bitmap, "Ptr")
        RenderFollowingPanel(memoryDC, w, h)
        DllCall("BitBlt", "Ptr", dc, "Int", 0, "Int", 0, "Int", w, "Int", h, "Ptr", memoryDC, "Int", 0, "Int", 0, "UInt", 0xCC0020)
        DllCall("SelectObject", "Ptr", memoryDC, "Ptr", previousBitmap)
    } else {
        RenderFollowingPanel(dc, w, h)
    }
    if bitmap
        DllCall("DeleteObject", "Ptr", bitmap)
    if memoryDC
        DllCall("DeleteDC", "Ptr", memoryDC)
    DllCall("EndPaint", "Ptr", hwnd, "Ptr", &ps)
    return 0
}
PaintedPanelHit(lParam) {
    global PanelPaintRows, PanelPaintScroll
    y := (lParam >> 16) & 0xFFFF
    if (y >= 32768)
        y -= 65536
    if (y < 26)
        return 0
    y += PanelPaintScroll
    for index, row in PanelPaintRows
        if (y >= row.y && y < row.y + row.h && row.command)
            return index
    return 0
}
PaintedPanelMouse(wParam, lParam, msg, hwnd) {
    global PanelHwnd, PanelPaintHover
    if (hwnd != PanelHwnd || !PanelHwnd)
        return
    hover := PaintedPanelHit(lParam)
    if (hover != PanelPaintHover) {
        previousHover := PanelPaintHover
        PanelPaintHover := hover
        InvalidatePanelRow(previousHover)
        InvalidatePanelRow(hover)
    }
}
PaintedPanelClick(wParam, lParam, msg, hwnd) {
    global PanelHwnd, PanelRows, PinKey, MenuPanelPin
    if (hwnd != PanelHwnd || !PanelHwnd)
        return
    if (msg = 0x205 && PinKey != "RButton")
        return
    rowIndex := PaintedPanelHit(lParam)
    if !rowIndex
        return
    command := PanelRows[rowIndex]
    MenuPanelPin := (msg = 0x205 && PinKey = "RButton") || GetKeyState(PinKey)
    CloseFollowingPanel()
    SetForegroundWindow(A_ScriptHwnd)
    DllCall("SendMessage", "Ptr", A_ScriptHwnd, "UInt", 0x111, "Ptr", command, "Ptr", 0)
    MenuPanelPin := false
    return 0
}
PaintedPanelWheel(wParam, lParam, msg, hwnd) {
    global PanelHwnd, PanelPaintScroll, PanelPaintHeight
    if (hwnd != PanelHwnd || !PanelHwnd)
        return
    VarSetCapacity(rect, 16, 0)
    DllCall("GetClientRect", "Ptr", hwnd, "Ptr", &rect)
    delta := (wParam >> 16) & 0xFFFF
    if (delta >= 32768)
        delta -= 65536
    PanelPaintScroll := Max(0, Min(PanelPaintHeight - NumGet(rect, 12, "Int"), PanelPaintScroll - delta / 120 * 78))
    DllCall("InvalidateRect", "Ptr", hwnd, "Ptr", 0, "Int", false)
    return 0
}
PaintedPanelKey(wParam, lParam, msg, hwnd) {
    global PanelHwnd, PanelPaintHover, PanelPaintRows, PanelPaintScroll
    if (hwnd != PanelHwnd || !PanelHwnd)
        return
    if (wParam = 27) {
        CloseFollowingPanel()
        return 0
    }
    if (wParam = 13 && PanelPaintHover)
        return PaintedPanelClick(0, (PanelPaintRows[PanelPaintHover].y - PanelPaintScroll + 2) << 16, 0x202, hwnd)
    if (wParam != 38 && wParam != 40)
        return
    index := PanelPaintHover
    Loop, % PanelPaintRows.Length() {
        index += wParam = 40 ? 1 : -1
        if (index < 1)
            index := PanelPaintRows.Length()
        if (index > PanelPaintRows.Length())
            index := 1
        if PanelPaintRows[index].command {
            PanelPaintHover := index
            VarSetCapacity(rect, 16, 0)
            DllCall("GetClientRect", "Ptr", hwnd, "Ptr", &rect)
            PanelPaintScroll := Max(0, Min(PanelPaintRows[index].y - 26, Max(PanelPaintScroll, PanelPaintRows[index].y + PanelPaintRows[index].h - NumGet(rect, 12, "Int"))))
            break
        }
    }
    DllCall("InvalidateRect", "Ptr", hwnd, "Ptr", 0, "Int", false)
    return 0
}

RenderFollowingPanel(dc, w, h) {
    global PanelPaintRows, PanelPaintFont, PanelPaintScroll, PanelPaintHover, PanelPaintColor, PanelImages, IconsSize, DarkTheme
    PanelFill(dc, 0, 0, w, h, PanelRGB(PanelPaintColor))
    savedDC := DllCall("SaveDC", "Ptr", dc)
    DllCall("IntersectClipRect", "Ptr", dc, "Int", 0, "Int", 26, "Int", w, "Int", h)
    oldFont := DllCall("SelectObject", "Ptr", dc, "Ptr", PanelPaintFont, "Ptr")
    DllCall("SetBkMode", "Ptr", dc, "Int", 1)
    for index, row in PanelPaintRows {
        y := row.y - PanelPaintScroll
        if (y + row.h < 0 || y > h)
            continue
        if row.separator {
            PanelFill(dc, 1, y+1, w-2, 1, PanelRGB("707070"))
            PanelFill(dc, 1, y+2, w-2, 1, PanelRGB("101010"))
            continue
        }
        if (index = PanelPaintHover && row.command)
            PanelFill(dc, 1, y, w-2, row.h, PanelRGB(DarkTheme ? "414141" : "CDE8FF"))
        if (row.icon >= 0)
            DllCall("Comctl32\ImageList_Draw", "Ptr", PanelImages, "Int", row.icon, "Ptr", dc, "Int", 4, "Int", y + (row.h - Max(16, IconsSize)) // 2, "UInt", 1)
        DllCall("SetTextColor", "Ptr", dc, "UInt", PanelRGB(row.command ? (DarkTheme ? "FFFFFF" : "000000") : "808080"))
        VarSetCapacity(rect, 16, 0)
        NumPut(Max(38, IconsSize+18), rect, 0, "Int"), NumPut(y, rect, 4, "Int"), NumPut(w-8, rect, 8, "Int"), NumPut(y+row.h, rect, 12, "Int")
        DllCall("DrawText", "Ptr", dc, "Str", row.text, "Int", -1, "Ptr", &rect, "UInt", 0x8024)
        if (row.checked && row.icon < 0) {
            NumPut(5, rect, 0, "Int"), NumPut(30, rect, 8, "Int")
            DllCall("DrawText", "Ptr", dc, "Str", Chr(0x2713), "Int", -1, "Ptr", &rect, "UInt", 0x24)
        }
    }
    DllCall("SelectObject", "Ptr", dc, "Ptr", oldFont)
    DllCall("RestoreDC", "Ptr", dc, "Int", savedDC)
}


PanelEraseBackground(wParam, lParam, msg, hwnd) {
    global PanelHwnd
    if (hwnd = PanelHwnd && PanelHwnd)
        return 1  ; The buffered paint handler supplies the background.
}
InvalidatePanelRow(index) {
    global PanelHwnd, PanelPaintRows, PanelPaintScroll
    if (!index || !PanelPaintRows.HasKey(index))
        return
    row := PanelPaintRows[index]
    VarSetCapacity(rect, 16, 0)
    DllCall("GetClientRect", "Ptr", PanelHwnd, "Ptr", &rect)
    NumPut(Max(26, row.y - PanelPaintScroll), rect, 4, "Int")
    NumPut(row.y - PanelPaintScroll + row.h, rect, 12, "Int")
    DllCall("InvalidateRect", "Ptr", PanelHwnd, "Ptr", &rect, "Int", false)
}
