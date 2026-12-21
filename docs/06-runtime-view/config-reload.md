# Runtime: configuration changes and live reload

## One path for every change

```mermaid
flowchart LR
    settings[Settings window] -- "onChange(config)" --> apply
    menu[Menu: Enabled, layout choice, delete] --> apply
    editor[Zone editor: Save] --> apply
    file[config.json edited by hand] -- "ConfigWatcher, 250 ms debounce" --> reload[reloadFromDisk] --> apply

    apply["AppDelegate.apply(config, persist)"]
    apply --> sanitize[config.sanitized]
    sanitize --> engine[SnapEngine.config]
    sanitize --> drag[DragSnapController.config]
    sanitize --> hot[HotkeyManager: re-register only if modifiers or enabled changed]
    sanitize --> model[SettingsModel.config]
    sanitize -- "if persist" --> save[ConfigStore.save]
```

## Hand edits

1. `ConfigWatcher` watches **both the folder and the file**. Editors save in two ways: some replace the file (seen as a change to the folder, not to the old file), others write into the existing file (seen on the file, not on the folder). The file watch is renewed after every change, because a replaced file is a new file.
2. Any write schedules a reload 250 ms later; further writes within that time restart the timer.
3. `ConfigStore.load()`:
   - **valid and different** from the current config → applied, not written back;
   - **valid and identical** (this is what Snaply's own save looks like) → ignored, so there is no feedback loop;
   - **invalid** → current config stays active; the menu shows "⚠︎ Problem with config.json…" and Settings shows the parser message with the path of the offending value. The file is left exactly as the user wrote it.
4. Changing any setting in the UI while the file is invalid replaces it with the current good config — after copying the unreadable file to `config.invalid-<timestamp>.json` in the same folder, so layouts written by hand are never lost. If that copy cannot be made, nothing is overwritten.

## Display changes

`NSApplication.didChangeScreenParametersNotification` (display plugged or unplugged, resolution or arrangement changed, Dock moved) cancels any gesture in flight, drops the cached overlay windows, and reopens an open editor on its display with the work in progress (or offers to save it if that display is gone). Nothing else needs updating: zone frames are computed from `NSScreen` at the moment they are needed.
