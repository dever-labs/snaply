# Runtime: configuration changes and live reload

## One path for every change

```mermaid
flowchart LR
    settings[Settings window] -- "onChange(config)" --> apply
    menu[Menu: Enabled, layout choice, delete] --> apply
    editor[Zone editor: Save] --> apply
    file[config.json edited by hand] -- "folder watcher, 250 ms debounce" --> reload[reloadFromDisk] --> apply

    apply["AppDelegate.apply(config, persist)"]
    apply --> sanitize[config.sanitized]
    sanitize --> engine[SnapEngine.config]
    sanitize --> drag[DragSnapController.config]
    sanitize --> hot[HotkeyManager: re-register only if modifiers or enabled changed]
    sanitize --> model[SettingsModel.config]
    sanitize -- "if persist" --> save[ConfigStore.save]
```

## Hand edits

1. A `DispatchSource` watches the **folder** `~/Library/Application Support/Snaply` (editors replace files instead of writing in place, so watching the file itself would lose track of it).
2. Any write schedules a reload 250 ms later; further writes within that time restart the timer.
3. `ConfigStore.load()`:
   - **valid and different** from the current config → applied, not written back;
   - **valid and identical** (this is what Snaply's own save looks like) → ignored, so there is no feedback loop;
   - **invalid** → current config stays active; the menu shows "⚠︎ Problem with config.json…" and Settings shows the parser message with the path of the offending value. The file is left exactly as the user wrote it.
4. Changing any setting in the UI while the file is invalid overwrites it with the current good config.

## Display changes

`NSApplication.didChangeScreenParametersNotification` (display plugged or unplugged, resolution or arrangement changed, Dock moved) cancels any gesture in flight and closes the editor. Nothing else needs updating: zone frames are computed from `NSScreen` at the moment they are needed.
