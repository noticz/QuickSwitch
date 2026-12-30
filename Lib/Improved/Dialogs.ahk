TrackDialogFocus(_hook, _event, _window, _object, _child, _thread, _time) {
    global HandledDialogs
    if (!_window || !HandledDialogs.Count() || _window = A_ScriptHwnd)
        return
    if !DllCall("IsWindowVisible", "Ptr", _window)
        return
    WinGetClass, _class, % "ahk_id " _window
    if (_class = "#32768" || _class = "ComboLBox" || _class = "tooltips_class32")
        return
    ; An owned prompt or dropdown is part of the same dialog interaction.
    for _dialog, _away in HandledDialogs {
        if (_away || _window = _dialog)
            continue
        _owner := DllCall("GetWindow", "Ptr", _window, "UInt", 4, "Ptr")
        while (_owner && _owner != _dialog)
            _owner := DllCall("GetWindow", "Ptr", _owner, "UInt", 4, "Ptr")
        if (!_owner && !DllCall("IsChild", "Ptr", _dialog, "Ptr", _window))
            HandledDialogs[_dialog] := true
    }
}


; Keep the detection and file name transfer routines in FileDialogs.ahk upstream.
WaitForFileControls(_dialog, ByRef _edit, ByRef _enter) {
    Loop, 12 {
        if !WinActive("ahk_id " _dialog)
            return false
        if IsFileDialog(_dialog, _edit, _enter)
            return true
        Sleep, 40
    }
    return false
}

; Optional compatibility for the classic common dialog. Missing controls are normal.
PrepareClassicSelection(_edit) {
    ; Windows exposes list selections via MSAA. Avoid sending keys or touching
    ; the filename. Unsupported controls simply use the normal upstream path.
    if (DllCall("GetDlgCtrlID", "Ptr", _edit) != 1148)
        return
    _dlg := DllCall("GetAncestor", "Ptr", _edit, "UInt", 2, "Ptr")
    if !DllCall("GetDlgItem", "Ptr", _dlg, "Int", 1137, "Ptr")
        return
    ControlGet, _list, Hwnd,, SysListView321, ahk_id %_dlg%
    SendMessage, 0x1032, 0, 0,, ahk_id %_list%,,,, 500
    if (ErrorLevel != 1)
        return
    SendMessage, 0x100C, -1, 2,, ahk_id %_list%,,,, 500
    _row := ErrorLevel
    if (_row = "FAIL" || _row < 0 || _row >= 0x7FFFFFFF)
        return
    VarSetCapacity(_iid, 16, 0)
    DllCall("ole32\CLSIDFromString", "WStr", "{618736E0-3C3D-11CF-810C-00AA00389B71}", "Ptr", &_iid)
    _ptr := 0
    if !DllCall("oleacc\AccessibleObjectFromWindow", "Ptr", _list, "UInt", 0xFFFFFFFC, "Ptr", &_iid, "Ptr*", _ptr)
        ComObject(9, _ptr, 1).accSelect(16, _row + 1)
}

FirstDialogActivation(_id) {
    global HandledDialogs
    for _previous in HandledDialogs
        if !IsWindow(_previous)
            HandledDialogs.Delete(_previous)
    return !HandledDialogs.HasKey(_id)
}
