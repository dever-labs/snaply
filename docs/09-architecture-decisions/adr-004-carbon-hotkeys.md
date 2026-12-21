# ADR-004: Global shortcuts through Carbon hot keys

## Context

Shortcuts must work system-wide and consume the key so the focused app does not also receive it. Options:

- **Event tap** that inspects every key press: needs to sit in the input path (see ADR-002) and sees all typing.
- **`NSEvent` global monitor for key events**: cannot consume the key.
- **Carbon `RegisterEventHotKey`**: old but fully supported; the system matches the combination and notifies the app. No permission required.

## Decision

Use Carbon hot keys. Register ⟨modifiers⟩ + 1…9 and ⟨modifiers⟩ + ←/→ individually. Require at least one of Control, Option or Command.

## Consequences

- Snaply never observes ordinary keystrokes — a meaningful privacy property for an Accessibility-enabled app.
- Shortcuts work before the Accessibility permission is granted, which lets them double as a way to bring up the permission window.
- Conflicts are detected per combination at registration time and reported.
- Keys are physical key codes: "1" means the key in the 1 position on any keyboard layout.
- Only modifier + key combinations are possible (no sequences, no modifier-only triggers).
- Shortcuts are currently a shared modifier set plus fixed keys, not freely recordable per action. See [technical debt](../11-risks-and-technical-debt/technical-debt.md).
