# fastfetch-themes

Fastfetch layouts and palettes, plus a script that builds a config from your own logo.

## Screenshots

| | |
|---|---|
| ![cyberpunkv1](screenshots/cyberpunkv1.png)<br>`cyberpunkv1` | ![cyberpunkv2](screenshots/cyberpunkv2.png)<br>`cyberpunkv2` |
| ![boxed with danganronpa-red](screenshots/boxed-danganronpa-red.png)<br>`boxed` + `danganronpa-red` | ![tree with psychopass](screenshots/tree-psychopass.png)<br>`tree` + `psychopass` |

## What's inside

| File | What it is | License |
|---|---|---|
| `configs/cyberpunkv1.jsonc`, `configs/cyberpunkv2.jsonc` | Ready-to-use configs with a fixed neon palette and their own layout | MIT |
| `layouts/tree.jsonc` | Layout template: tree-style sections, filled in by `build.sh` | MIT |
| `layouts/gpl/boxed.jsonc` | Layout template: boxed sections, filled in by `build.sh` | GPL-3.0 |
| `build.sh` | Combines a layout, a palette and your logo into one ready-to-use config | MIT |

`tree` and `boxed` are skeletons: they only come alive after `build.sh` fills in the logo and the colors.

## Requirements

- [fastfetch](https://github.com/fastfetch-cli/fastfetch), a recent version (developed on 2.71)
- A [Nerd Font](https://www.nerdfonts.com/) in your terminal, for the icons
- A terminal about 100 columns wide, because the layouts have fixed widths
- `bash` 4 or newer to run `build.sh`
- Optional: `chafa` and `ImageMagick` for `--convert`, and kitty for image logos (`--image`)

## Using a config

Run it directly:

```bash
fastfetch -c /absolute/path/to/the/file.jsonc
```

To show it every time you open a terminal, add that line to the end of your `~/.bashrc` or `~/.zshrc`.

To make it your default, copy it to `~/.config/fastfetch/config.jsonc` and run plain `fastfetch`.

The cyberpunk configs use fastfetch's default logo. To use your own, edit the `logo` block at the top of the file.

## Building your own: `build.sh`

Every run writes **one** file, `generated/<name>.jsonc`, with its own copy of your logo. Other files are never touched, so you can keep several (for example Monokuma in the tree layout and a bat in the boxed one).

```bash
chmod +x build.sh     # once, only if your copy lost the executable bit
./build.sh            # interactive: asks layout, palette, logo, and offers to make another
```

Or pass everything as options:

```bash
./build.sh --layout tree  --palette danganronpa --ascii ~/art/monokuma.txt
./build.sh --layout boxed --palette beyond      --ascii ~/art/bat.txt --name bat-boxed
```

Then use the result:

```bash
fastfetch -c ~/.config/fastfetch/generated/bat-boxed.jsonc
```

### Options

| Option | What it does |
|---|---|
| `--layout NAME` | Layout to use (`tree`, `boxed`, or any template you add) |
| `--palette NAME` | A built-in or saved palette |
| `--colors L,A,B[,V]` | Your own palette as hex: logo, structure, accent (icons and labels), values |
| `--save NAME` | Keep the `--colors` palette so `--palette NAME` works later |
| `--ascii FILE` | Your own ASCII art, colored by the palette (recommended) |
| `--convert IMAGE` | Convert an image to ASCII once (needs `chafa` and `ImageMagick`); set the size with `--size WxH` |
| `--image IMAGE` | Use an image untouched (kitty only) |
| `--values default\|contrast` | Value text in the terminal's color, or in the palette's value color |
| `--name NAME` | Name of the output (default: `<layout>-<palette>`) |
| `--list` | Show layouts, palettes and the configs you already made |

### Your own logo

- **ASCII file (recommended).** Any plain-text art. The script colors it with the palette. If your art already has `$1` and `$2` color tags they are kept, and if it has raw ANSI colors it is printed as it is.
- **Convert an image.** `--convert` makes the ASCII once and keeps a plain copy next to the output so you can edit it by hand.
- **Image as-is.** `--image` draws the picture untouched (kitty only). The image doesn't reflow when the terminal is resized, so ASCII is the more stable choice.

The logo size and padding live in the layout file (`width`, `height`, `padding` in the `logo` block), so edit them there.

### Your own palette

```bash
./build.sh --layout tree --colors '#ff4096,#c81e41,#ff69b4,#ffd6e8' --save pinky --ascii art.txt
```

Palettes you save go in `~/.config/fastfetch/palettes.conf`, one per line:

```
name|logo|structure|accent|values
```

Colors are hex (`#ff4096`) or ANSI codes (`34`), and the values color is optional. A saved palette with the same name as a built-in one replaces it. Run `./build.sh --list` to see what's available.

## Notes

- Generated files are written to `~/.config/fastfetch/generated/`. Set `FASTFETCH_DIR` to use another location.

- The screenshots show fastfetch's built-in Fedora logo. Fedora and the Fedora logo
are trademarks of Red Hat, Inc. This project is not affiliated with or endorsed by
Fedora, Red Hat, or the games and series its palettes refer to (Cyberpunk 2077,
Batman, Psycho-Pass, Danganronpa). Palette names are fan references to colors from
those works, and no logos or artwork from them are included.

## Licenses and credits

- `configs/cyberpunkv1.jsonc`, `configs/cyberpunkv2.jsonc`, `layouts/tree.jsonc` and `build.sh` are MIT (see [LICENSE](LICENSE)).
- `layouts/gpl/boxed.jsonc` is GPL-3.0 (see [layouts/gpl/LICENSE](layouts/gpl/LICENSE)). It is a modified
  version of `config/fastfetch/kooldots-fedora.jsonc` from KooL's Hyprland-Dots
  (https://github.com/LinuxBeginnings/Hyprland-Dots, GPL-3.0). Modified 2026 by
  Camilo Solis: new layout, palette placeholders, and separators.