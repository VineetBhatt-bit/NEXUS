# Design

Copyright (c) 2026 Vineet Bhatt.

The studio and the answer panel share one calm, neutral design, introduced on 2026-12-09. It follows the visible design language the owner asked for (smog-ai.com): light surfaces, hairline borders, small capitals for labels, solid dark buttons for the main action and one accent colour. Only the look is borrowed. NEXUS AI uses its own name, mark and words, and nothing that hides it from screen sharing or recording (CLAUDE.md, no concealment).

The tokens and components are in `Sources/NexusDesktop/DesignSystem.swift`.

## Colours

| Token | Use |
|---|---|
| `canvas` | The page behind the cards. |
| `surface` | Cards and other raised surfaces: white in Light, graphite in Dark. |
| `well`, `wellStrong` | Text fields, transcripts, code, chips and secondary buttons; the stronger one for a pressed control or a disabled main button. |
| `hairline` | Borders and dividers. |
| `ink`, `onInk` | The main action: near-black with white text in Light, near-white with dark text in Dark. |
| `accent` | NEXUS green, for positive states, selection, the control tint and the audio level meter. It never says that capture is on. |
| `danger` | Red, for anything being captured (the "Capturing" indicator, the Live page's state pill, an active capture button) and for destructive buttons. |
| `warning` | Orange, for warnings, such as a missing model, failed requests or a question that will be sent differently from how it is shown. |
| blue | The dot for cloud processing switched on, in Workspace status. |

`well`, `wellStrong` and `hairline` get stronger when Increase Contrast is on. In Light, `accent`, `danger` and `warning` are darker than the system colours, so their text stays readable on white, on a well and on a pill tinted with the same colour; in Dark they are brighter. Dots and icons may use them too, but text never relies on colour alone.

The app mark (`Insignia`) uses the colours and shape of the owner's `assets/mark.svg`.

## Components

- `Card(title)`: a surface card with a 15-point semibold title, read as a heading.
- `SectionLabel`: small capitals for a hero's eyebrow, a metric's name and the answer panel's sections. Assistive apps get the words as written, because a word in capitals can be spelled out letter by letter. Field labels inside cards stay in sentence case.
- `PrimaryActionButtonStyle` (`primaryActionButton()`): the main action in a group, at most one per card. Disabled, it becomes a grey fill with grey text so its label stays readable.
- `SecondaryActionButtonStyle` (`secondaryActionButton()`): every other button. A destructive role turns its text red.
- `ChipButtonStyle`: suggestions and copy actions inside a card.
- `StatusPill`, `StatusRow`, `CaptureIndicator`: state with a coloured dot and words. Colour is never the only cue.
- `surfaceCard()`, `wellBackground()`, `pillBackground(tint:)`, `HairlineDivider`.

## Rules

- Words carry the meaning; colour repeats it.
- One main action per group.
- No decorative animation. The thinking dots and the streaming caret stop when Reduce Motion is on.
- Check every change in Light and Dark: `NEXUS_RENDER_STUDIO=1 NEXUS_RENDER_DIRECTORY=<folder> bash scripts/swift.sh test --filter StudioScreenshotTests` captures every page and the answer panel in both appearances. It needs Screen Recording permission for the test runner and captures only the test's own windows.
- Keep the accessibility tests passing: `AnswerPanelTests` reads the panel's accessibility tree.
