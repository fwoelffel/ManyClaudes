# Logo

Two profile avatars: the second peeks out behind the first, which carries an asterisk.

The asterisk is a plain six-armed typographic asterisk, a nod to what the app launches. It is deliberately not Claude's starburst, nor its colors: this app is not affiliated with Anthropic.

| File | Use |
| --- | --- |
| `symbol.svg` | One-color master, black on transparent |
| `symbol-small.svg` | One-color cut for 16–32 px: wider gap, longer arms |
| `app-icon.svg` | macOS app icon, 1024 px grid |
| `app-icon-small.svg` | App icon for the 16 and 32 px slots |
| `app-icon-256.png` | README image |

Colors: back avatar `#2A9F94`, front avatar `#7C83F7`, tile gradient `#33365A` → `#15162B`.

## Regenerate

`generate.py` writes every SVG from the geometry at its top:

```bash
python3 design/logo/generate.py
```

`Resources/AppIcon.icns` is built from PNG renders of the two app icons (any SVG renderer: `rsvg-convert`, Inkscape, a browser). Fill an `AppIcon.iconset` folder, using `app-icon-small.svg` for `icon_16x16`, `icon_16x16@2x` and `icon_32x32`, and `app-icon.svg` for the other sizes up to `icon_512x512@2x` (1024 px), then:

```bash
iconutil -c icns AppIcon.iconset -o Resources/AppIcon.icns
```
