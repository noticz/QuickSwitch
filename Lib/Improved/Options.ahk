ExtensionDefaults(ByRef _defaults) {
    _defaults.ShowRecents := false
    _defaults.NumberOfRecents := 5
    _defaults.MenuDockSide := 1
    _defaults.MenuFollowMode := 1
    _defaults.MenuOffsetX := 0
    _defaults.MenuOffsetY := 0
    _defaults.ShowAfterDrag := false
    _defaults.ShowAfterFolderChange := false
    _defaults.ClearClassicSelection := false
}

ValidateExtensions() {
    global ShowRecents, NumberOfRecents
    global MenuDockSide, MenuFollowMode
    global MenuOffsetX, MenuOffsetY
    if MenuOffsetX is not integer
        MenuOffsetX := 0
    if MenuOffsetY is not integer
        MenuOffsetY := 0
    MenuOffsetX := Max(-9999, Min(9999, MenuOffsetX))
    MenuOffsetY := Max(-9999, Min(9999, MenuOffsetY))
    if (MenuFollowMode != 2 && MenuFollowMode != 3)
        MenuFollowMode := 1
    if (MenuDockSide != 2 && MenuDockSide != 3)
        MenuDockSide := 1
    ShowRecents := (ShowRecents = 1)
    if NumberOfRecents is not integer
        NumberOfRecents := 5
    NumberOfRecents := Max(0, Min(9999, NumberOfRecents))
}

ToggleMenuPlacement() {
    GuiControlGet, _side,, MenuDockSide
    for _, _control in ["OffsetCaption", "OffsetLabelX", "OffsetEditX", "MenuOffsetX"
                      , "OffsetLabelY", "OffsetEditY", "MenuOffsetY"]
        GuiControl, % "Show" (_side = 1), % _control
    for _, _control in ["FollowCaption", "MenuFollowMode"]
        GuiControl, % "Show" (_side != 1), % _control
}
