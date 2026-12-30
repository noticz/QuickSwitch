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

; Watch the address only while this file dialog is active.
WaitForDialogDeactivation(_dialog) {
    global ShowAfterFolderChange, DialogId, DialogAction, MenuDockSide, MenuFollowMode
    global IsDialogClosed, IsFromSettings, FolderSwitchCount
    if (ShowAfterFolderChange && !IsDialogClosed && DialogAction != -1
     && (MenuDockSide = 1 || MenuFollowMode != 3))
        _control := FolderAddressControl(_dialog)
    else
        _control := 0
    if !_control {
        WinWaitNotActive, ahk_id %_dialog%
        return
    }
    _switches := FolderSwitchCount
    _previous := ReadFolderAddress(_control)
    Loop {
        WinWaitNotActive, ahk_id %_dialog%,, 0.25
        if (!ErrorLevel || !WinActive("ahk_id " _dialog) || DialogId != _dialog)
            return
        if !IsWindow(_control) {
            _control := FolderAddressControl(_dialog)
            if !_control {
                WinWaitNotActive, ahk_id %_dialog%
                return
            }
        }
        _location := ReadFolderAddress(_control)
        if (_location = "")
            continue
        ; QuickSwitch selections have their own "Selecting path" setting.
        _changed := (_previous != "" && _previous != _location && _switches = FolderSwitchCount)
        _previous := _location, _switches := FolderSwitchCount
        if (_changed && ShowAfterFolderChange && DialogAction != -1 && !IsFromSettings
         && !IsDialogClosed && WinActive("ahk_id " _dialog))
            ShowMenu()
    }
}

FolderAddressControl(_dialog) {
    ; Classic "Look in" combo, or the modern breadcrumb toolbar.
    _combo := DllCall("GetDlgItem", "Ptr", _dialog, "Int", 1137, "Ptr")
    if _combo
        return _combo
    try WinGet, _controls, ControlListHwnd, ahk_id %_dialog%
    catch
        return 0
    Loop, Parse, _controls, `n
    {
        if (DllCall("GetDlgCtrlID", "Ptr", A_LoopField) != 1001)
            continue
        try WinGetClass, _parent, % "ahk_id " DllCall("GetParent", "Ptr", A_LoopField, "Ptr")
        catch
            continue
        if (_parent = "Breadcrumb Parent")
            return A_LoopField
    }
    return 0
}


ReadFolderAddress(_control) {
    try {
        ControlGetText, _address,, ahk_id %_control%
        return _address
    } catch {
        return ""
    }
}
