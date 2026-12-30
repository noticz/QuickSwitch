# QuickSwitch Improved on 1.10

Built from [JoyHak 1.10](https://github.com/JoyHak/QuickSwitch/tree/906ec1d28e936dccc8b6c6920a360d2dbd59fb01). Compared with [upstream 1.9.23](https://github.com/JoyHak/QuickSwitch/tree/1b421a4c1e729a5b2722e7951329175089531aa2), [the previous fork revision](https://github.com/noticz/QuickSwitch/tree/096889f0973353e58a9bd3ea238f48b6aaee7021) and local changes made after that revision.

## What changed

- Lib/FileDialogs.ahk is byte-identical to upstream. Raf's IsFileDialog and FillDialog own detection, folder entry and filename restoration. The main loop waits for controls to appear. The optional address watcher runs while waiting for deactivation. It does not enter text.
- The previous classic-dialog keyboard workaround is gone. When enabled, a separate helper clears a single selected list item using Windows accessibility before the normal transfer. It skips unsupported controls. This is the only new compatibility step in SwitchPath.
- Recent folders use the normal SelectPath callback and menu offsets. Full paths remain separate from shortened labels. Startup warms the recent cache. Dialog refreshes replace periodic background scans.
- Lib/Improved contains the optional behavior. The main loop still coordinates focus and return, and the menu retains display and dismissal hooks. File manager integration retains Explorer tab handling. Settings backend, mouse handling, process helpers and theme implementation come from upstream.
- The new options default to normal placement, zero offsets and no automatic reopening on drag or navigation. Recents default off with a count of five. Existing settings take precedence.

## Verification and release checks

Run Tests/Tests.ahk from Tests in a disposable source copy with AutoHotkey v1.1.37.02 Unicode. The 16 upstream groups and extension group passed. Separate Windows tests used a modern Open dialog and classic Save As dialog with a selected decoy folder. With extensions disabled select a pinned target, then enable extensions and select a recent target. Check the resulting folder and unchanged filename for each. Both passes of this matrix succeeded. Side-panel bounds matched both dialog edges in separate tests.

The installed script displayed a popup, reopened after manual folder navigation, and switched to the expected favorite by a real menu click in a Windows Save As fixture. A synthetic character message and simulated number key did not establish keyboard navigation. Check numbered shortcuts separately.

The rebuilt script also ran for a week in everyday use with positive feedback. That feedback does not confirm every application or keyboard shortcut. Application-specific checks still worth repeating include ChatGPT Open, Composer Save As with an existing selection, CorelDRAW, Photoshop and Explorer tabs on Windows 11.

For future changes, compare against the pinned upstream revision and repeat the folder and filename checks with optional features off and on.
