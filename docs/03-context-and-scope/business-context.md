# Business context

Who and what Snaply interacts with, from the user's point of view.

```mermaid
flowchart LR
    user([User])
    snaply[Snaply<br/>menu bar agent]
    apps[Other apps' windows]
    cfg[(config.json)]
    brew[Homebrew]
    gh[GitHub Releases]

    user -- "drags windows, presses shortcuts,<br/>edits zones, changes settings" --> snaply
    snaply -- "shows zones, menu, settings" --> user
    snaply -- "moves and resizes" --> apps
    snaply <-- "reads and writes" --> cfg
    user -- "may edit by hand" --> cfg
    brew -- "installs and updates" --> snaply
    gh -- "release zip" --> brew
```

| Partner | Input to Snaply | Output from Snaply |
|---|---|---|
| **User** | Mouse drags with the trigger key, global shortcuts, menu choices, zone editing | Zone overlay, snapped windows, menu bar status |
| **Other apps** | Their window positions and sizes | New position and size for the one window being snapped |
| **config.json** | Layouts, display assignments, settings | The same, after every change made in the UI |
| **Homebrew** | Installs `Snaply.app` into `/Applications` | — |

Snaply has no server side and never contacts the network at run time.
