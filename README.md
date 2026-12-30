# Nabory

<p align="center">
  <img src="docs/nabory-layers.png" width="128" alt="Nabory icon">
</p>

[Español](README.es.md)

**Fix text typed in the wrong keyboard layout on your Mac.** If you meant `hello` and typed `руддщ`, Nabory can fix the word and switch the input source so you can keep typing.

| You typed | You meant |
| --- | --- |
| `руддщ` | `hello` |
| `рщдф` | `hola` |
| `ghbdtn` | `привет` |

For people who switch between **ABC, Russian, and Spanish**. The app interface is available in English, Spanish, and Russian. Corrections run locally, without a typing history or the clipboard.

[Build from source](#build-from-source) · [Keyboard shortcuts](#how-to-use-it) · [Privacy](#privacy) · [Report a problem](https://github.com/aleksanishin/Nabory/issues)

## What it does

- Corrects a word as soon as the wrong layout is obvious.
- Right after an automatic layout correction, the layout key restores the word. A second press remembers it. Backspace only deletes.
- A remembered word is left alone next time. You can also add, export, and import your own exceptions.
- Double Shift replaces the last word or the selected text, even if the dictionary does not know it.
- A single Control tap switches the layout in both automatic and manual mode. The layout key can be changed in Settings.
- Left Shift and Right Shift together pause or resume automatic correction.
- Enable Russian ё in **Settings → Corrections**. After a short pause, Nabory can change `все в порядке` to `всё в порядке` while leaving `все люди` alone. This optional rule checks up to 32 characters for a small set of phrases at the end of a supported field.
- Fixes a stuck Shift: `ПРивет` becomes `Привет`.
- Skips secure text fields. Also filters likely passwords, URLs, email addresses, file paths, and code-like words such as `camelCase`.
- Nabory is enabled by default in apps with compatible text fields, including messengers, terminals and code editors. Password managers and secure fields stay excluded.
- Can fix ordinary typos. This stays off until you turn it on in Settings.
- Has three correction levels: Careful, Normal, and Bold.
- Choose **Mute sound** in the menu to silence the double click when the layout changes. Choose **Enable sound** to turn it back on.

## Build from source

Nabory needs macOS 13 or later and the Command Line Tools:

```bash
xcode-select --install
```

After the Command Line Tools finish installing, clone the repository, build, and open the app:

```bash
git clone https://github.com/aleksanishin/Nabory.git
cd Nabory
./build.sh
open dist/Nabory.app
```

On first launch, allow Nabory in **System Settings → Privacy & Security → Accessibility**. This lets it read and replace text in supported editable fields. It is not a request for Full Disk Access.

If access is already granted and you see `!` next to the Nabory icon in the menu bar, quit Nabory from its menu and open it again.

## How to use it

| Action | How |
| --- | --- |
| Undo an automatic correction | Right after the change, tap Control |
| Remember the undone word | Tap Control once more |
| Replace a word or the selection | Double Shift |
| Switch the layout | Tap Control once |
| Pause or resume | Left Shift + Right Shift |
| Change the interface language or try typing | Settings → General |
| Choose layouts, correction sensitivity and spelling options | Settings → Corrections |
| Change the layout key | Settings → Keys |
| Manage exception words | Settings → Exceptions |
| Keep shortcuts but skip automatic edits in an app | Nabory menu → Manual Only in Apps |
| Disable or re-enable an app | Nabory menu → Disable in Apps → check or uncheck the app |
| Pause | Nabory menu → Pause |

In **Disable in Apps**, checked apps are excluded until you uncheck them. Choosing **Manual Only in Apps** for the same app replaces that exclusion. Uncheck the app to restore the global setting. Use **Choose Apps…** to add installed apps that are not running.

**Layout switching only** means the editor did not expose a usable field, caret or text range, or the initial check took too long. Tap Control to change the layout for subsequent typing. Automatic corrections and Double Shift conversion are unavailable in that field. Clicking another field, pressing Tab or switching apps lets Nabory check again. Secure input and app exclusions still take priority.

Shortcuts above are defaults. Automatic correction depends on what Nabory recognizes; use Double Shift to request a manual conversion in a supported field.

## Privacy

Nabory does not save a typing history or send the text you type. Nabory stores up to 500 learned word pairs, word exceptions, app rules and settings locally. The menu shows when secure input is active or a recent correction could not access the text field. The local decision log is off by default. If you turn it on, it records only the kind of decision and the word length, never the typed text.

## Tests

```bash
./test.sh
./test.sh --mac
```

The first command checks the correction rules. The second also checks the system dictionary and text replacement in an ordinary field.

When reporting a problem, include your macOS version, enabled input sources, the app where it happened, and a **made-up** example that reproduces it. Do not include passwords or private text.
