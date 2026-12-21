# Snaply architecture documentation

Structured after [arc42](https://arc42.org). Each folder is one arc42 section; each file covers one topic.

| # | Section | Read this to learn |
|---|---|---|
| 01 | [Introduction and goals](01-introduction-and-goals/) | What Snaply does, for whom, and which qualities matter most |
| 02 | [Constraints](02-constraints/) | What macOS and the project setup force on the design |
| 03 | [Context and scope](03-context-and-scope/) | What Snaply talks to: the user, macOS services, GitHub, Homebrew |
| 04 | [Solution strategy](04-solution-strategy/) | The handful of ideas the whole design rests on |
| 05 | [Building block view](05-building-block-view/) | Modules, source files and their responsibilities |
| 06 | [Runtime view](06-runtime-view/) | Step-by-step flows: startup, drag to snap, shortcuts, editing, reload |
| 07 | [Deployment view](07-deployment-view/) | The app bundle, release pipeline, Homebrew cask, local builds |
| 08 | [Crosscutting concepts](08-crosscutting-concepts/) | Coordinates, displays and switching monitors, configuration, security and privacy, robustness, testing |
| 09 | [Architecture decisions](09-architecture-decisions/) | Why things are the way they are (ADRs) |
| 10 | [Quality requirements](10-quality-requirements/) | Quality tree and concrete scenarios |
| 11 | [Risks and technical debt](11-risks-and-technical-debt/) | Known weak spots and what is not done yet |
| 12 | [Glossary](12-glossary/) | Terms, shortcuts and file locations |

Suggested reading order for a first pass: 01 → 04 → 05 → 06/drag-to-snap → 08/security-and-privacy → 07.
