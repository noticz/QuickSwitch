ScriptName    := "QuickSwitch"
;@Ahk2Exe-SetProductName %A_PriorLine~.*"(.*)"~$1%
ScriptVersion := "1.9.23"
;@Ahk2Exe-SetVersion %A_PriorLine~.*"(.*)"~$1%
;@Ahk2Exe-Set IsPreRelease, 1
ScriptRepo    := "https://github.com/noticz/QuickSwitch"
IssueTracker  := "https://github.com/noticz/QuickSwitch/issues/new?template=bug-report.yaml"
ScriptDescription := "Quickly Switch to the folder from any file manager v" ScriptVersion
;@Ahk2Exe-SetDescription %A_PriorLine~.*"(.*)v" ScriptVersion~$1%
;@Ahk2Exe-SetMainIcon Icons\QuickSwitch.ico
;@Ahk2Exe-SetCopyright Rafaello
;@Ahk2Exe-SetCompanyName ToYu studio
;@Ahk2Exe-SetLegalTrademarks GPL-3.0 license

#Requires AutoHotkey v1.1.37.02 Unicode
#Warn
#NoEnv
#Persistent
#SingleInstance force
#KeyHistory 0
ListLines Off
SetBatchLines, -1
SetWinDelay, -1
SetKeyDelay, -1

SetWorkingDir, % A_ScriptDir
CoordMode, % "Menu", % "Screen"
CoordMode, % "Mouse", % "Screen"
FileEncoding, % "UTF-8"

INI         := ScriptName ".ini"     ; see Lib\Values.ahk for details about .ini
ErrorsLog   := "Errors.log"          ; file for error dumps and tracing
ErrorsCount := 0                     ; track how many errors occurred in a short period of time

PinnedPaths    := []
FavoritePaths  := []
ManagersPaths  := []
ClipboardPaths := []

#Include <Log>
#Include <String>
#Include <Path>
#Include <Tray>
#Include <Values>

#Include <Elevated>
#Include <Windows>

#Include <FileDialogs>
#Include <ManagerMessages>
#Include <ManagerClasses>
#Include <TotalCommander>
#Include <GetPaths>

#Include <SettingsBackend>
#Include <SettingsMouse>
#Include <MenuBackend>
#Include <DarkTheme>
#Include <Fonts>

#Include <SettingsFrontend>
#Include <MenuFrontend>
#Include <MenuFollow>
#Include <RecentFolders>

InitLog()
SetDefaultValues()

if IsFile(INI) {
    ReadValues()
    ReadDialogs()
    ReadPinnedPaths(PinnedPaths)
    Last.AutoStartup  := AutoStartup
} else {
    IsNewUser := true
    Last.AutoStartup  := false
    Last.MenuFont     := MenuFont
    Last.MenuFontSize := MenuFontSize
    WriteValues()
}

InitTrayMenu()
ValidateTrayIcon("MainIcon", MainIcon)
ValidateKey("PinKey",      PinKey,      "",   "Off",  "Dummy")
ValidateKey("MainKey",     MainKey,     "",   "Off",  "ShowMenu")
ValidateKey("EnforceKey",  EnforceKey,  "$",  "On",   "EnforceShowMenu")

InitAutoStartup()
SetMenuDarkTheme()
InitWelcomeMessage()
RefreshRecentFolderCache()
if (ShowRecents && NumberOfRecents > 0)
    GetRecentFilePaths([], NumberOfRecents)

OnClipboardChange("GetClipboardPaths", ShowClipboard)
if ShowFavorites
    GetFavoritePaths(FavoritePaths, FavoritesDir)

OnExit("OnExitCleanup")

;@Ahk2Exe-IgnoreBegin
ValidateKey("RestartKey",  RestartKey,  "~",  "On",   "RestartApp")
if ShowUiAfterRestart
    ShowSettings()
if ShowAfterRestart
    EnforceShowMenu()
;@Ahk2Exe-IgnoreEnd

; A dialog can regain focus many times while its controls or child windows are in use.
HandledDialogs := {}
; EVENT_SYSTEM_FOREGROUND, skipping QuickSwitch's own menus and settings.
FocusCallback := RegisterCallback("TrackDialogFocus", "", 7)
FocusHook := DllCall("SetWinEventHook", "UInt", 3, "UInt", 3, "Ptr", 0
                  , "Ptr", FocusCallback, "UInt", 0, "UInt", 0, "UInt", 2, "Ptr")
Loop {
    ; Wait for any "Open/Save as" file dialog
    WinWaitActive, % "ahk_class #32770"

    try {
        ; Menu hotkeys can change DialogId while the watcher is suspended.
        WatchedDialog := WinActive("ahk_class #32770")
        if !WatchedDialog
            continue
        DialogId := WatchedDialog

        if FromSettings {
            GuiEscape()
        }

        SendEnter := Last.SendEnter
        if (IsDialogClosed || DialogId != Last.DialogId) {
            if !WaitForFileControls(WatchedDialog, EditId, SendEnter) {
                WinWaitNotActive, % "ahk_id " WatchedDialog,, 0.5
                continue
            }

            RefreshRecentFolderCache()
            DialogProcess := GetProcessName(GetProcessId(WatchedDialog), true)
            DialogTitle   := WinGetTitle(DialogId)
            FingerPrint   := DialogProcess "___" DialogTitle

            /*
            `DialogAction` represents user choice for current dialog:
            autoswitch = 1, black list = -1 or nothing = 0.
            `DialogProcess` key affects all dialogs of this process
            (currently used by Black List).
            */
            if (DialogProcess != "" && FileDialogs.HasKey(DialogProcess)) {
                DialogAction := FileDialogs[DialogProcess]
            } else if FileDialogs.HasKey(FingerPrint) {
                DialogAction := FileDialogs[FingerPrint]
            } else {
                ; Fallback to "Always AutoSwitch" value
                DialogAction := AutoSwitch
            }
        }

        ; Get paths for Menu sections
        if (ShowFavorites || ShowRecents)
            GetFavoritePaths(FavoritePaths, FavoritesDir)

        if (ShowManagers || ShowRecents) {
            ; Disable clipboard analysis while file managers transfer data through it
            OnClipboardChange("GetClipboardPaths", false)
            GetPaths(ManagersPaths := []
                   , ListerIndex,    ShowAllDesktops
                   , ActivePaneOnly, ActiveTabOnly, ShowLockedTabs)
        }

        OnClipboardChange("GetClipboardPaths", ShowClipboard)

        ; Force menu re-creation on first hotkey press
        DeleteMenu()

        if (DialogId != WatchedDialog || !WinActive("ahk_id " WatchedDialog))
            continue
        for PreviousDialog in HandledDialogs {
            if !IsWindow(PreviousDialog)
                HandledDialogs.Delete(PreviousDialog)
        }
        FirstActivation := !HandledDialogs.HasKey(WatchedDialog)
        if (FirstActivation && DialogAction = 1) {
            ; Perform AutoSwitch after preparation
            if (AutoSwitchTarget = "MenuStack")
                CreateMenu()  ; create MenuStack

            if IsDialogClosed {
                ; Add delay between actions to prevent accidental dialog closing (issue #77)
                SetWinDelay, 120
                SetKeyDelay, 120
                try ControlFocus, % "SysTreeView321", % "ahk_id " DialogId
                try ControlSend,, % "{end}{space}",   % "ahk_id " EditId
            }

            ; AutoSwitch if all paths are recieved.
            if (%AutoSwitchTarget%.Length())
                SwitchPath(%AutoSwitchTarget%[AutoSwitchIndex][1])

            if IsDialogClosed {
                ; Remove delay
                SetWinDelay, -1
                SetKeyDelay, -1
            }
        }
        if (DialogId != WatchedDialog || !WinActive("ahk_id " WatchedDialog))
            continue
        IsDialogClosed := false
        ReturnedToDialog := HandledDialogs[WatchedDialog]
        HandledDialogs[WatchedDialog] := false

        ; Turn on registered hotkey
        ValidateKey("MainKey", MainKey,, "On")

        ArmPopupFollow()
        OpenPopup := (FirstActivation || ReturnedToDialog || ShowAlways || FromSettings && ShowAfterSettings)
                  && IsMenuReady() && DialogAction != -1
        FromSettings := false
        if OpenPopup {
            ShowMenu()  ; halt main thread
        }

        LogElevatedNames()
        ErrorsCount := 0

    } catch GlobalEx {
        LogException(GlobalEx)

        if (ErrorsCount > 10)
            Terminate("Too many errors occurred in a short period of time.")
    }

    ; Never wait on a different window selected by the standalone hotkey.
    WinWaitNotActive, % "ahk_id " WatchedDialog
    if !FocusHook
        TrackDialogFocus(0, 3, WinGetActive(), 0, 0, 0, 0)
    ValidateKey("MainKey", MainKey,, "Off")

    ; Clean-up paths from clipboard in the new process
    if (Last.DialogProcess != DialogProcess && Last.DialogProcess)
        ClipboardPaths := []

    Last.DialogProcess := DialogProcess
    Last.DialogId  := WatchedDialog
    IsDialogClosed := !IsWindow(WatchedDialog) || DialogId != WatchedDialog

}   ; End of main loop


Terminate("An error occurred while waiting for the file dialog to appear.")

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

;@Ahk2Exe-IgnoreBegin Alt + Tilde ~ (or backtick `)
!sc029::
    if ShowOpenDialog {
        SendEvent ^!o
        return
    } else if ShowSaveAsDialog {
        SendEvent ^!s
        return
    }
    EnforceShowMenu()
return
;@Ahk2Exe-IgnoreEnd

