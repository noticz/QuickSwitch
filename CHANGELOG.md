# Changelog

## 1.10 Improved

### Why we rebuilt the fork

The 1.9.23 fork accumulated fixes for dialog focus, menu timing and folder navigation. After adding an option to reopen the menu on folder changes, we saw folder selections fail in an Open dialog. We rebuilt on [Rafaello’s 1.10 source](https://github.com/JoyHak/QuickSwitch/tree/906ec1d28e936dccc8b6c6920a360d2dbd59fb01) so future menu changes are easier to review and test independently of folder switching.

### Changes

- Restored upstream dialog detection, path entry, Send Enter handling and filename restoration. QuickSwitch waits for the dialog controls to become available.
- Moved optional behavior into [Lib/Improved](Lib/Improved). Recent items use the same selection callback as other paths. Duplicate filtering includes hidden pins, favorites and open folders.
- Kept the recent-folder cache, compact settings, menu offsets, side docking and floating panel. Reopening after dragging or browsing remains optional.
- Replaced the classic-dialog keyboard workaround with an opt-in setting that clears a single selected item before switching. Unsupported controls fall back to the upstream routine.
- Preserved explicit per-dialog settings and Unicode configuration files.
- Added regression checks for extension settings and isolation. See [verification results and remaining checks](REBUILD.md#verification-and-release-checks).

## 1.9.23 Improved — 2026-12-22 update

- Fixed repeated menu popups in Open and Save As dialogs, including Photoshop. With **Always** off, clicking inside the dialog or closing one of its prompts leaves the menu dismissed. Switching to another window and returning shows the menu once if your settings allow it.
- Fixed a menu timer that could pull focus away from the window you clicked. QuickSwitch now dismisses the popup when another window takes focus and safely handles delayed timer messages.
- Limited automatic folder switching to the first activation of each dialog so returning to it preserves the folder you chose.
- Restored the frame around all five Settings tabs and visible borders on text fields, numeric inputs, font selectors, and hotkey controls.
- Widened the numeric fields and adjusted the Auto Switch dropdown so values are easier to read while keeping the Settings window compact.

## 1.9.23 Improved — 2026-12-18 update

- Added **Show Menu after dragging dialog** under Settings → App, enabled by default. The popup reopens after the active Open or Save dialog moves, using the configured placement and offsets. Blacklisted dialogs and floating panels are excluded. The separate docked **Reopen after move** mode remains available when this checkbox is off.
- Added signed X and Y pixel offsets under Settings → Menu → Menu position → Normal. Both default to zero and accept −9,999 through 9,999. Negative values move left or up. Positive values move right or down. The offsets leave side docking and cursor-positioned menus unchanged.
- Narrowed the settings window and aligned the Menu position and On dialog move dropdowns. Normal placement uses the second row for X and Y offsets with the same spinner widths as the recent count.
- Fixed automatic Open and Save popups by looking up the application using its process ID and ignoring empty blacklist keys. Existing named rules remain in effect.
- Retry detection while file controls load, keep the watcher attached to the original dialog during hotkey use, and recover when Windows destroys a floating panel with its owner.
- Warm recent-folder existence checks at startup and reuse results for up to 30 seconds to reduce repeated disk and network checks.

## 1.9.23 Improved — 2026-12-17 (beta)

- Verified an in-place upgrade from 1.9.19 with existing settings and favorites. On Windows 10, the floating panel attached to a real Open dialog and followed its movement without new logged errors.
- Merged [upstream 1.9.23](https://github.com/JoyHak/QuickSwitch/tree/1b421a4c1e729a5b2722e7951329175089531aa2), including the new path and string helpers, Total Commander fixes, settings and theme changes, and upstream tests.
- Restored upstream Explorer cleanup and virtual-folder handling while isolating disconnected Explorer entries.
- For standalone Explorer navigation, match the active tab through IShellBrowser when several entries share one window. Skip ambiguous navigation if the tab cannot be identified. Windows 11 multi-tab behavior still needs live verification.
- Warm the Recent shortcut cache at startup and refresh on new dialogs, settings saves, and standalone menu invocation. Removed the two-second background scan.
- Share SelectPath and its menu offset with recent folders. Match pins by folder, independent of row number.
- Retain short-label disambiguation and panel docking. Use upstream duplicate handling for standard sections and compare recent-folder keys without changing displayed paths.
- Keep valid sign-extended bitmap handles when drawing panel icons.
- Corrected the test runner success exit code and made test fixtures independent of personal logs. Guarded hotkey focus changes and keyed the favorites cache by directory and timestamp.
- Split settings validation by purpose and honor an explicitly blank tray icon for portable installations.


## 1.9.22 Improved — 2026-12-13 (beta)

This fork is based on [JoyHak/QuickSwitch 1.9.22](https://github.com/JoyHak/QuickSwitch/tree/2ff907934b882bb7fb7f24b0fb0dadc67d0cf0c6). Upstream marks this version as a beta. The script's numeric version remains 1.9.22; “Improved” identifies this fork. Only the Improved implementation is maintained.

### Updated upstream base

- Updated the fork from its 1.9.19 development base to the current 1.9.22 source, replacing the older 1.7.4 entry point previously on this repository's main branch.
- Retained upstream Total Commander encoding corrections and improved configuration-file discovery.
- Retained the expanded icon-format support and icon cache, font selection, and updated theme handling.
- Retained the enforced menu's remembered position, default file-manager handling from the desktop, and hiding of dialog-only options when no file dialog is active.
- Retained upstream changes to pinned-path write-error reporting and window/process helpers.

### Added: recent folders

- Added a Recent folders section, an enable checkbox, and a numeric count with up/down controls. The default count is five.
- Read Windows Recent shortcuts in newest-first order, using the folder target or the parent directory of a file target.
- Exclude folders already represented by open file managers, favorites, or pinned folders, including pinned and favorite paths hidden by the display limit.
- Normalize case, slash direction, and trailing separators when comparing paths.
- Skip a parent folder when a valid, more specific descendant is also a recent-folder candidate.
- Share the existing total path limit with pinned, favorite, file-manager, and clipboard paths. Apply the remaining allowance before adding recent entries.
- Bind recent-folder actions to their full paths while keeping displayed labels shortened.

### Added: positioning and floating panel

- Added normal, left-of-dialog, and right-of-dialog placement settings.
- Shift the file dialog horizontally when there is room for both windows but not enough room on the selected side. If both cannot fit, keep the panel on screen with overlap as a fallback.
- Added normal popup, reopen-after-dragging, and floating-panel follow modes.
- Added a small close button, mouse-wheel scrolling, keyboard selection, and pinning support to the floating panel.
- Use the dialog's visible frame bounds for flush side alignment and matching panel height. Keep the panel aligned when the dialog moves.
- Use compact text, extra panel width, section headings, separators, and icons based on the native menu.

### Fixed

- **Closed-dialog owner error:** validate the dialog before creating its floating panel and handle the race where the dialog closes during panel creation. Cancel panel setup and clean up resources when its owner disappears.
- **Explorer `0x80004005` errors:** isolate property reads for each Explorer entry. A disconnected or inaccessible entry no longer aborts collection of later valid entries. Preserve active-tab filtering and ordering.
- Remove the older recent-folder injection from favorites, which produced duplicate entries with different icons.
- Assign path icons by menu position and distinguish shortened-label collisions without appending an unshortened full path.
- Refresh file-manager paths when rebuilding the menu and show when the total path limit hides entries.
- Restore the bundled tray icon when the configured icon is blank, while retaining custom icon support.
- Reduce panel flicker with buffered painting, redraw only affected hover rows, and avoid redundant window moves.
- Resolve local/global variable-name warnings in docking code.
- Allow settings to open when the menu-font field is blank (system default).
- Load the Windows theme libraries before resolving their functions, and guard unavailable theme entry points.

### Performance

- Cache resolved shortcut targets by modification timestamp and size.
- Warm the shortcut cache at startup and refresh it every two seconds while recent folders are enabled.
- Read local shortcut metadata instead of checking every historical target. Limit live existence checks to folders relevant to selection and ancestor filtering.

### Compatibility and validation

- Requires AutoHotkey v1.1.37.02 Unicode; this is not an AutoHotkey v2 script.
- Existing configuration values are retained. Missing new settings receive defaults.
- Passed the full-script load check, simulated closed-owner and disconnected-Explorer regression checks, menu-limit and duplicate checks, settings persistence and settings-window checks, and synthetic left/right panel alignment tests.
- Panel checks verified movement, equal visible height, no side gap, icon extraction, compact font size, and the close button.
- Real application dialogs, mixed-DPI displays, and all supported third-party file managers still need broader testing.

### Known limitations

- Windows Recent does not record every Explorer navigation. The cache follows the shortcuts Windows creates or updates.
- The shortcut cache is warmed; menu-time filtering and relevant folder existence checks still run. Unavailable network locations can therefore cause delays.
- Reopen a visible menu or panel to refresh its entries.
- The floating panel is custom drawn, so it can differ from a native menu under some themes or DPI settings.
- Personal configuration, favorite shortcuts, error logs, screenshots, editor backups, and temporary test artifacts are not included in this publication.
