GetRecentFilePaths(existingPaths) {
    global NumberOfRecents, FavoritePaths, ManagersPaths, PinnedPaths
    static linkCache := {}
    result := [], seen := {}, entries := "", currentLinks := {}
    if (NumberOfRecents <= 0)
        return result
    for index, entry in existingPaths
        seen[RecentFolderKey(entry[1])] := true
    ; Check full source lists, not just the menu trimmed to PathLimit.
    ; Skipped matches do not consume the recent-folder count.
    for index, entry in PinnedPaths
        seen[RecentFolderKey(entry[1])] := true
    for index, entry in FavoritePaths
        seen[RecentFolderKey(entry[1])] := true
    for index, entry in ManagersPaths
        seen[RecentFolderKey(entry[1])] := true
    Loop, Files, %A_AppData%\Microsoft\Windows\Recent\*.lnk, F
    {
        currentLinks[A_LoopFileFullPath] := A_LoopFileTimeModified . ":" . A_LoopFileSize
        entries .= A_LoopFileTimeModified . "`t" . A_LoopFileFullPath . "`n"
    }
    ; Discard deleted links; edits are detected by their timestamp and size.
    nextCache := {}
    Sort, entries, R
    Loop, Parse, entries, `n, `r
    {
        if (A_LoopField = "")
            continue
        link := SubStr(A_LoopField, InStr(A_LoopField, "`t") + 1)
        stamp := currentLinks[link]
        if (linkCache.HasKey(link) && linkCache[link].stamp = stamp)
            folder := linkCache[link].folder
        else
            folder := ReadRecentShortcutFolder(link)
        nextCache[link] := {stamp: stamp, folder: folder}
        if (folder = "")
            continue
        key := RecentFolderKey(folder)
        if seen.HasKey(key)
            continue
        seen[key] := true
        result.Push(folder)
    }
    linkCache := nextCache
    ; Validate only folders that could actually be displayed, not every target.
    return ValidSpecificRecentFolders(result, NumberOfRecents)
}
RecentFolderKey(path) {
    path := RTrim(StrReplace(path, "/", "\"), "\")
    StringLower, path, path
    return path
}


; Remove ancestors before applying the count, preserving newest-first order.
MostSpecificRecentFolders(candidates, limit) {
    ancestors := {}, filtered := []
    for index, folder in candidates {
        parent := RecentFolderKey(folder)
        while (separator := InStr(parent, "\", false, 0)) {
            parent := SubStr(parent, 1, separator - 1)
            if (parent = "")
                break
            ancestors[parent] := true
        }
    }
    if (limit <= 0)
        return filtered
    for index, folder in candidates {
        if ancestors.HasKey(RecentFolderKey(folder))
            continue
        filtered.Push(folder)
        if (filtered.Length() >= limit)
            break
    }
    return filtered
}

ReadRecentShortcutFolder(link) {
    target := ""
    FileGetShortcut, %link%, target
    if (ErrorLevel || target = "")
        return ""
    ; MS-SHLLINK: FileAttributes at offset 0x18 describe the link target.
    ; Reading local metadata avoids probing every old/network target on disk.
    file := FileOpen(link, "r")
    if !IsObject(file)
        return ""
    if (file.Length < 76 || file.ReadUInt() != 0x4C) {
        file.Close()
        return ""
    }
    file.Pos := 24
    attributes := file.ReadUInt()
    file.Close()
    if (attributes & 0x10)
        return target
    if !attributes {
        ; Older or unusual links without cached attributes need a live check.
        attributes := FileExist(target)
        if !attributes
            return ""
        if InStr(attributes, "D")
            return target
    }
    SplitPath, target,, folder
    return folder
}

ValidSpecificRecentFolders(candidates, limit) {
    valid := {}, output := []
    for index, folder in candidates {
        key := RecentFolderKey(folder)
        if !valid.HasKey(key)
            valid[key] := InStr(FileExist(folder), "D") != 0
        if !valid[key]
            continue
        hasChild := false
        prefix := key . "\"
        for childIndex, child in candidates {
            childKey := RecentFolderKey(child)
            if (SubStr(childKey, 1, StrLen(prefix)) != prefix)
                continue
            if !valid.HasKey(childKey)
                valid[childKey] := InStr(FileExist(child), "D") != 0
            if valid[childKey] {
                hasChild := true
                break
            }
        }
        if hasChild
            continue
        output.Push(folder)
        if (output.Length() >= limit)
            break
    }
    return output
}

; Prime shortcut metadata before the dialog loop and refresh it every 2 seconds.
; Exclusions are still applied against current pinned/favorite/manager lists.
InitRecentFolderCache() {
    RefreshRecentFolderCache()
    SetTimer, RefreshRecentFolderCache, 2000
}
RefreshRecentFolderCache() {
    global ShowRecents, NumberOfRecents
    static busy := false
    if (busy || !ShowRecents || NumberOfRecents <= 0)
        return
    busy := true
    try {
        GetRecentFilePaths([])
    } finally {
        busy := false
    }
}
