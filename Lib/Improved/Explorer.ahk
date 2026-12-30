; Refuse ambiguous navigation if the active tab cannot be identified.
SelectExplorerTab(_matches, _activeTab, _getTab := "") {
    if (!_activeTab && _matches.Length() = 1)
        return _matches[1]
    if !_activeTab
        return false
    if !IsObject(_getTab)
        _getTab := Func("ExplorerTabHandle")
    for _, _candidate in _matches {
        try {
            if (_getTab.Call(_candidate) = _activeTab)
                return _candidate
        }
    }
    return false
}

ExplorerTabHandle(_win) {
    static _iid := "{000214E2-0000-0000-C000-000000000046}"
    _browser := ComObjQuery(_win, _iid, _iid)
    if !_browser
        return 0
    try {
        ; IShellBrowser inherits IOleWindow::GetWindow (vtable slot 3).
        _tab := 0
        _method := NumGet(NumGet(_browser + 0, "Ptr"), 3 * A_PtrSize, "Ptr")
        if !DllCall(_method, "Ptr", _browser, "Ptr*", _tab, "Int")
            return _tab
        return 0
    } finally {
        ObjRelease(_browser)
    }
}

ActiveExplorerWindow(_shell, _id) {
    _tab := 0, _matches := []
    try ControlGet, _tab, Hwnd,, ShellTabWindowClass1, ahk_id %_id%
    for _candidate in _shell.windows {
        try {
            if (_candidate.hwnd = _id)
                _matches.Push(_candidate)
        }
    }
    return SelectExplorerTab(_matches, _tab)
}
