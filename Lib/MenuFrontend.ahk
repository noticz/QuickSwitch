/*
This is the Context Menu which allows to select the any path/option.
Displayed and actual paths are independent of each other,
which allows menu to display anything (e.g. short path)
*/

LoadIcon(_icon, _iconNumber := 1, _options := "") {
    global IconsDir, IconsSize

    _file := _icon
    if !FileExist(_file) {
        _file := IconsDir "\" _icon
    }
    if !FileExist(_file) {
        for _, _ext in ["ico", "png", "jpg", "jpeg", "tiff", "tif", "bmp", "gif"] {
            _file := IconsDir "\" _icon "." _ext
            if FileExist(_file) {
                break
            }
        }
    }

    if !_options
        _options := "w" IconsSize * 2 " h" IconsSize * 2 " Icon" _iconNumber

    _id := LoadPicture(_file, _options, _type)
    _type := (_type = 1) ? "HICON" : "HBITMAP"

    return _type ":*" _id
}

CreateIcon(_icon, _iconNumber := 1) {
    global IconsDir, IconsSize, Last
    
    static icons := {}
    if (IconsDir != Last.IconsDir || IconsSize != Last.IconsSize) {
        ; Clean up cache
        for _, _id in icons {
            _arr := StrSplit(_id, ":*")
            switch _arr[1] {
            case "HICON":
                DllCall("DestroyIcon", "ptr", _arr[2] + 0)
            case "HBITMAP":
                DllCall("DeleteObject", "ptr", _arr[2] + 0)
            }
        }
    
        icons := {}
    }

    if !icons.hasKey(_icon) {
        ; Cache handle to the icon
        icons[_icon] := LoadIcon(_icon, _iconNumber)
    }    
    
    return icons[_icon]
}

AddMenuTitle(_title) {
    Menu, % "ContextMenu", % "Add", % _title, % "Dummy"
    Menu, % "ContextMenu", % "Disable", % _title
}

AddMenuIcon(_title, _icon, _iconNumber := 1, _isToggle := false) {
    /*
    Adds an icon to a menu item. If icons are disabled, adds a check mark.

    _icon:          absolute / relative to IconsDir path to the image resource.
    _iconNumber:    postive number from non-ICO resource.
    _isToggle:      add check mark if ShowIcons is false.
    */
    global ShowIcons, IconsDir, IconsSize

    try {
        if ShowIcons {
            Menu, % "ContextMenu", % "Icon", % _title, % CreateIcon(_icon, _iconNumber),, % IconsSize
        } else if (_isToggle != -1) {
            Menu, % "ContextMenu", % _isToggle ? "Check" : "UnCheck", % _title
        }
    } catch _ex {
        ShowIcons := false

        _what  := "icon"
        _extra := "`n" _ex.Message " (" _icon ") [" _title "]"

        _msg := "Wrong icon path: '" _ex.Extra "'. "
        if !FileExist(IconsDir)
            _msg .= "Make sure the icon directory exists."
        else if !FileExist(_icon)
            _msg .= "Make sure the icon file exists."

        return LogError(_msg, _what, _extra)
    }
}

AddMenuOption(_title, _function, _isToggle := false, _type := "Radio") {
    ; Underline the first letter to activate using keyboard
    _item := "&" _title
    Menu, % "ContextMenu", % "Add", % _item, % _function, % _type

    if (_type && _isToggle != -1) {
        _title .= (_isToggle ? "On" : "Off")
    }

    ; Add icon with a postfix depending on the toggle
    AddMenuIcon(_item, _title, 1, _isToggle)
}

AddMenuOptions() {
    global DialogAction

    Menu, % "ContextMenu", % "Add"
    AddMenuTitle("Options")

    AddMenuOption("AutoSwitch", "ToggleAutoSwitch", DialogAction = 1)
    AddMenuOption("BlackList",  "ToggleBlackList",  DialogAction = -1)
}

AddMenuHelpers() {
    Menu, % "ContextMenu", % "Add"
    AddMenuOption("Settings",   "ShowSettings",, "")
}

;─────────────────────────────────────────────────────────────────────────────
;
AddMenuPaths(ByRef paths, _function) {
;─────────────────────────────────────────────────────────────────────────────
    ; Array must be array of arrays: [path, icon, iconNumber?, title?]
    ; If the "title" of menu item is specified, it will be used instead of short path.
    global ShortPath, PathNumbers

    for _index, _options in paths {
        _title := "&"

        if (PathNumbers && (_index < 10))
            _title .= _index " "
        if (_options.hasKey(4) && _options[4])
            _title .= _options[4]
        else if ShortPath
            _title .= GetShortPath(_options[1])
        else
            _title .= _options[1]

        _title := UniqueMenuPathLabel(_title, _options[1])
        Menu, % "ContextMenu", % "Insert",, % _title, % _function
        _iconItem := DllCall("GetMenuItemCount", "Ptr", MenuGetHandle("ContextMenu")) . "&"
        if _options.hasKey(3)
            AddMenuIcon(_iconItem, _options[2], _options[3] + 0)
        else
            AddMenuIcon(_iconItem, _options[2])
    }
}

;─────────────────────────────────────────────────────────────────────────────
;
CreateMenu() {
;─────────────────────────────────────────────────────────────────────────────
    global
    try Menu, % "ContextMenu", % "Delete"  ; Delete previous menu

    if (ShowFavorites || ShowRecents)
        GetFavoritePaths(FavoritePaths, FavoritesDir)
    if (ShowManagers || ShowRecents) {
        OnClipboardChange("GetClipboardPaths", false)
        try {
            GetPaths(ManagersPaths := [], ListerIndex, ShowAllDesktops, ActivePaneOnly, ActiveTabOnly, ShowLockedTabs)
        } finally {
            OnClipboardChange("GetClipboardPaths", ShowClipboard)
        }
    }
    MenuStack := []
    MenuPathLabels := {}

    if ShowPinned
        MenuStack.Push(PinnedPaths*)
    if ShowFavorites
        MenuStack.Push(FavoritePaths*)
    if ShowManagers
        MenuStack.Push(ManagersPaths*)
    if ShowClipboard
        MenuStack.Push(ClipboardPaths*)

    if MenuStack.Length() {
        local _offset := 0
        if (ShowPinned && !PinnedPaths.length()) {
            AddMenuTitle("Hold " PinKey " and click on any path to pin it")
            _offset++
        }
        if (ShowFavorites && !FavoritePaths.length()) {
            AddMenuTitle("Create .lnk in '" FavoritesDir "' dir to make it favorite")
            _offset++
        }

        if DeleteDuplicates
            MenuStack := GetUniqPaths(MenuStack)

        local _hiddenCount := Max(0, MenuStack.Length() - PathLimit)
        if _hiddenCount
            MenuStack.RemoveAt(PathLimit + 1, _hiddenCount)
        AddMenuPaths(MenuStack, Func("SelectPath").Bind(MenuStack, _offset))
        if _hiddenCount
            AddMenuTitle(_hiddenCount " more paths hidden by limit (" PathLimit ")")
        AddMenuRecentFolders()

        if !IsDialogClosed
            AddMenuOptions()

        AddMenuHelpers()
    } else {
        AddMenuTitle("No available paths")

        if LogElevatedNames() {
            AddMenuTitle("Restart as admin")
        } else if ShowManagers {
            local _winIdList := ""
            WinGet, _winIdList, % "list", % "ahk_group ManagerClasses"
            if _winIdList {
                AddMenuTitle("Close locked tabs")
                AddMenuTitle("Close special tabs like 'This PC'")
            } else {
                AddMenuTitle("Open any file manager first")
            }
        }
        AddMenuRecentFolders()
        AddMenuHelpers()
    }

    Menu, % "ContextMenu", % "Color", % MenuColor
    return true
}

;─────────────────────────────────────────────────────────────────────────────
;
ShowMenu(_posX := "", _posY := "") {
;─────────────────────────────────────────────────────────────────────────────
    /*
    Rafaello: to prevent the Menu from stuck on the screen (issue #88),
    we must first activate the hidden (main) script window by its handle (A_ScriptHwnd):
    https://github.com/AutoHotkey/AutoHotkey/blob/16ea5db9247812593c53bbb0444422524cf1a1df/source/script_menu.cpp#L1389
    https://github.com/AutoHotkey/AutoHotkey/blob/16ea5db9247812593c53bbb0444422524cf1a1df/source/script_menu.cpp#L1429

    In rare cases, script window will suddenly appear in the middle of the screen, closing the file dialog.
    This occurs inside WinActivate() after WinShow() call if IsIconic() is `true`:
    https://github.com/AutoHotkey/AutoHotkey/blob/16ea5db9247812593c53bbb0444422524cf1a1df/source/window.cpp#L182
    To prevent this we must use different approach, see SetForegroundWindow() in Lib\Windows.ahk
    */
    global IsDialogClosed, DialogId, MenuFollowMode, MenuDockSide, FollowDialog
    if (MenuFollowMode = 3 && MenuDockSide != 1 && !IsDialogClosed) {
        FollowDialog := 0
        CreateMenu()
        return ShowFollowingPanel()
    }
    ArmPopupFollow()

    if (_posX = "" || _posY = "") {
        if IsDialogClosed {
            ; Use last position to avoid Menu "jumping" after each click
            static lastPosX := 0, lastPosY := 0
            _posX := lastPosX
            _posY := lastPosY
        } else {
            WinGetPos, _posX, _posY,,, % "ahk_id " DialogId
            _posY += 100  ; position just below the dialog title
        }
    }
    if (_posX = "" || _posY = "") {
        ; Unable to get position
        return false
    } else {
        ; Save position for future re-use
        lastPosX := _posX
        lastPosY := _posY
    }

    SetForegroundWindow(A_ScriptHwnd)  ; file dialog is not active anymore!

    CreateMenu()
    _menuId := MenuGetHandle("ContextMenu")
    if (!_menuId) {
        ; The Menu doesn't exist yet
        CreateMenu()
        _menuId := MenuGetHandle("ContextMenu")
    }

    /*
    FuPeiJiang: to fix menu problems, TrackPopupMenuEx() is called directly.
    The return value is the menu-item identifier of the item that the user selected.
    If the user cancels the Menu without making a selection, or if an error occurs, the return value is zero.
    https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-trackpopupmenuex

    Rafaello: to enforce returning from TrackPopupMenuEx() to ShowMenu(),
    polling is used using SetTimer() which calls HideMenu().
    If the menu does not respond for a long time and the active window has already changed,
    the menu will be hidden automatically.
    */
    _HideMenu := RegisterCallback("HideMenu", "F")
    DllCall("SetTimer"
        , "Ptr", A_ScriptHwnd, "Ptr", _timerId := 1
        , "UInt", 1000  ; polling time in milliseconds
        , "Ptr", _HideMenu)

    StartMenuDock()
    _cmd := DllCall("TrackPopupMenuEx"
        , "Ptr", _menuId
        , "Uint", 0x100  ; TPM_LEFTALIGN | TPM_LEFTBUTTON | TPM_RETURNCMD
        , "int", _posX, "int", _posY
        , "Ptr", A_ScriptHwnd  ; handle to the activated script window that will own the Menu
        , "Ptr", 0)

    DllCall("KillTimer", "Ptr", A_ScriptHwnd, "Ptr", 2)
    DllCall("KillTimer",  "Ptr", A_ScriptHwnd, "Ptr", _timerId)
    DllCall("GlobalFree", "Ptr", _HideMenu, "Ptr")

    if (_cmd) {
        ; Execute menu action (send WM_COMMAND)
        return SendMessageW(A_ScriptHwnd, 0x0111, _cmd)
    }

    ; Switch windows focus
    _activeId := WinGetActive()
    if (_activeId != A_ScriptHwnd) {
        ; Activate current visible window
        SetForegroundWindow(_activeId)
    } else {
        ; Activate file dialog again
        SetForegroundWindow(DialogId)
    }
}

EnforceShowMenu() {
    ; Enforces menu display. Used by Tray menu and special global shortcut.
    global DialogId, IsDialogClosed
    MouseGetPos, _mouseX, _mouseY

    _activeId := WinGetActive()
    if (_activeId != DialogId
     && _activeId != A_ScriptHwnd) {
        DialogId := _activeId
        IsDialogClosed := true
    }

    CreateMenu()
    ShowMenu(_mouseX, _mouseY)
}

HideMenu(_winId, _wmTimer, _timerId, _tickCount) {
    _id := WinGetActive()
    if (_id = _winId)
        return _winId

    _newId := SetForegroundWindow(_winId)
    if (_newId = _winId)
        DllCall("KillTimer", "Ptr", _winId, "Ptr", _timerId)

    return _newId
}

; Recent entries carry their actual path, independently of menu positions.
AddMenuRecentFolders() {
    global MenuStack, NumberOfRecents, ShortPath, ShowRecents, PathLimit
    if !ShowRecents
        return
    ; Favorites/Explorer consume MenuStack slots first. Trim before insertion,
    ; using the same RemoveAt pattern as CreateMenu's normal path list.
    available := Max(0, Min(NumberOfRecents, PathLimit - MenuStack.Length()))
    if !available
        return
    paths := GetRecentFilePaths(MenuStack)
    if (paths.Length() > available)
        paths.RemoveAt(available + 1, paths.Length() - available)
    if !paths.Length()
        return
    Menu, ContextMenu, Add
    AddMenuTitle("Recent folders")
    for index, path in paths {
        title := StrReplace(ShortPath ? GetShortPath(path) : path, "&", "&&")
        title := UniqueMenuPathLabel(title, path)
        callback := Func("SelectRecentFolder").Bind(path)
        Menu, ContextMenu, Insert,, % title, % callback
        iconItem := DllCall("GetMenuItemCount", "Ptr", MenuGetHandle("ContextMenu")) . "&"
        AddMenuIcon(iconItem, "Explorer")
    }
}
SelectRecentFolder(path, item := "", position := 0, menu := "") {
    global ShowPinned, PinKey, PinnedPaths, IsDialogClosed, ShowAlways, ShowAfterSelect, MenuPanelPin
    if (ShowPinned && (GetKeyState(PinKey) || MenuPanelPin)) {
        MenuPanelPin := false
        for index, entry in PinnedPaths {
            if (entry[1] = path) {
                PinnedPaths.RemoveAt(index)
                CreateMenu()
                return ShowMenu()
            }
        }
        PinnedPaths.InsertAt(1, [path, "Pin"])
        CreateMenu()
        return ShowMenu()
    }
    if IsDialogClosed
        return SendPath(path)
    SwitchPath(path, item)
    if (ShowAlways || ShowAfterSelect)
        return ShowMenu()
}

; Distinct folders can share a shortened label. Preserve a visible distinction.
UniqueMenuPathLabel(title, path) {
    global MenuPathLabels, DirNameLength, ShortNameIndicator
    if !IsObject(MenuPathLabels)
        MenuPathLabels := {}
    candidate := title
    if MenuPathLabels.HasKey(LTrim(candidate, "&")) {
        trimmed := RTrim(path, "\")
        SplitPath, trimmed, leaf
        if (StrLen(leaf) > DirNameLength)
            leaf := SubStr(leaf, 1, DirNameLength) . ShortNameIndicator
        candidate := title . " [" . StrReplace(leaf, "&", "&&") . "]"
    }
    base := candidate
    number := 2
    while MenuPathLabels.HasKey(LTrim(candidate, "&")) {
        candidate := base . " [" . number . "]"
        number++
    }
    MenuPathLabels[LTrim(candidate, "&")] := true
    return candidate
}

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
