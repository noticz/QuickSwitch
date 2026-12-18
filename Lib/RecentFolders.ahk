RefreshRecentFolderCache() {
    global ShowRecents, NumberOfRecents, RecentCandidates
    static linkCache := {}
    if (!ShowRecents || NumberOfRecents <= 0)
        return
    entries := "", currentLinks := {}, result := []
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
            try folder := ReadRecentShortcutFolder(link)
            catch _ex
                continue
        nextCache[link] := {stamp: stamp, folder: folder}
        if (folder = "")
            continue
        result.Push(folder)
    }
    linkCache := nextCache
    RecentCandidates := result
    ; Keep the cache bounded to links still present in Windows Recent.
    RecentFolderExists("", result)
}

GetRecentFilePaths(existingPaths, limit) {
    global FavoritePaths, ManagersPaths, PinnedPaths, RecentCandidates
    seen := {}, result := []
    for _, source in [existingPaths, PinnedPaths, FavoritePaths, ManagersPaths]
        for _, entry in source
            seen[RecentFolderKey(entry[1])] := true
    for _, folder in RecentCandidates {
        key := RecentFolderKey(folder)
        if seen.HasKey(key)
            continue
        seen[key] := true
        result.Push(folder)
    }
    return ValidSpecificRecentFolders(result, limit)
}

RecentFolderKey(path) {
    path := RTrim(StrReplace(path, "/", "\"), "\")
    return path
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

RecentFolderExists(_path, _current := "") {
    static _cache := {}
    if IsObject(_current) {
        _keep := {}
        for _, _folder in _current {
            _key := RecentFolderKey(_folder)
            if _cache.HasKey(_key)
                _keep[_key] := _cache[_key]
        }
        _cache := _keep
        return
    }
    _key := RecentFolderKey(_path)
    _entry := _cache[_key]
    if (IsObject(_entry) && A_TickCount >= _entry.time && A_TickCount - _entry.time < 30000)
        return _entry.exists
    _exists := InStr(FileExist(_path), "D") != 0
    _cache[_key] := {time: A_TickCount, exists: _exists}
    return _exists
}

ValidSpecificRecentFolders(candidates, limit) {
    valid := {}, output := []
    for index, folder in candidates {
        key := RecentFolderKey(folder)
        if !valid.HasKey(key)
            valid[key] := RecentFolderExists(folder)
        if !valid[key]
            continue
        hasChild := false
        prefix := key . "\"
        for childIndex, child in candidates {
            childKey := RecentFolderKey(child)
            if (SubStr(childKey, 1, StrLen(prefix)) != prefix)
                continue
            if !valid.HasKey(childKey)
                valid[childKey] := RecentFolderExists(child)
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

