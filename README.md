# Nabory

<p align="center">
  <img src="docs/nabory-layers.png" width="128" alt="Nabory icon">
</p>

Nabory fixes text typed in the wrong keyboard layout. If you meant `hello` and got `руддщ`, it replaces the word and switches the layout. Everything stays on your Mac: no typing history and no clipboard.

It supports ABC, Russian, and Spanish layouts. The interface can be switched to English, Russian, or Spanish.

## What it does

- Corrects a word as soon as the wrong layout is obvious.
- Right after an automatic layout correction, the layout key restores the word. A second press remembers it. Backspace only deletes.
- A remembered word is left alone next time. You can also add, export, and import your own exceptions.
- Double Shift replaces the last word or the selected text, even if the dictionary does not know it.
- A single Control tap switches the layout in both automatic and manual mode. The layout key can be changed in Settings.
- Left Shift and Right Shift together pause or resume automatic correction.
- Can restore the Russian letter ё in unambiguous words. This stays off until you turn it on in Settings.
- Fixes a stuck Shift: `ПРивет` becomes `Привет`.
- Leaves passwords, password managers, URLs, email addresses, file paths, and names like `camelCase` alone.
- Terminals and code editors are excluded by default. You can allow a specific app from the menu.
- Can fix ordinary typos. This stays off until you turn it on in Settings.
- Has three correction levels: Careful, Normal, and Bold.
- The layout-switch sound can be turned off.

## Install

Nabory needs macOS 13 or later and the Command Line Tools:

```bash
xcode-select --install
```

Build and open:

```bash
./build.sh
open dist/Nabory.app
```

On first launch, macOS asks for Accessibility access in Privacy & Security. Without that access, Nabory cannot see the word you typed or replace it.

If access is already granted and you see `!` next to the Nabory icon in the menu bar, quit Nabory from its menu and open it again.

## How to use it

| Action | How |
| --- | --- |
| Undo an automatic correction | Right after the change, tap Control |
| Remember the undone word | Tap Control once more |
| Replace a word or the selection | Double Shift |
| Switch the layout | Tap Control once |
| Pause or resume | Left Shift + Right Shift |
| Change the layout key | Settings → Keys |
| Allow a terminal or editor | Nabory menu → Also allow in |
| Pause | Nabory menu → Pause |

Examples: `ghbdtn` becomes `привет`, `руддщ` becomes `hello`, `рщдф` becomes `hola`.

## Privacy

Typed text is not saved and is not sent anywhere. Exceptions, allowed apps, and settings stay on this Mac. The local decision log is off. If you turn it on, it records only the kind of decision and the word length, never the typed text.

## Tests

```bash
./test.sh
./test.sh --mac
```

The first command checks the correction rules. The second also checks the system dictionary and text replacement in an ordinary field.
