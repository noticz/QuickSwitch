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

        if (DialogAction = 1) {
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

        ; Turn on registered hotkey
        ValidateKey("MainKey", MainKey,, "On")

        ArmPopupFollow()
        if IsMenuReady() {
            FromSettings := false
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
    ValidateKey("MainKey", MainKey,, "Off")

    ; Clean-up paths from clipboard in the new process
    if (Last.DialogProcess != DialogProcess && Last.DialogProcess)
        ClipboardPaths := []

    Last.DialogProcess := DialogProcess
    Last.DialogId  := WatchedDialog
    IsDialogClosed := !IsWindow(WatchedDialog) || DialogId != WatchedDialog

}   ; End of main loop


Terminate("An error occurred while waiting for the file dialog to appear.")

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

