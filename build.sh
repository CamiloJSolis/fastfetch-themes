#!/usr/bin/env bash
# build.sh - make one themed fastfetch config: a layout + a palette + your logo.
#
#   bash build.sh                       interactive: asks layout, palette, logo (and offers to make another)
#   bash build.sh --layout tree  --palette danganronpa --ascii ~/art/monokuma.txt
#   bash build.sh --layout boxed --palette beyond      --ascii ~/art/bat.txt --name bat-boxed
#   bash build.sh --layout tree  --colors '#ff4096,#c81e41,#ff69b4,#ffd6e8' --save pinky --ascii ~/art/x.txt
#
# Every run writes ONE file, generated/<name>.jsonc, with its own logo. Other files are never touched.
#
#   --layout NAME          template to use (see --list)
#   --palette NAME         built-in or saved palette (see --list)
#   --colors L,A,B[,V]     your own palette as hex: logo, structure, accent (icons + labels), values
#   --save NAME            keep the --colors palette in palettes.conf so --palette NAME works later
#   --ascii FILE           your own ASCII art, colored by the palette   (recommended)
#   --convert IMAGE        convert an image to ASCII once (needs chafa + ImageMagick), see --size WxH
#   --image IMAGE          use an image untouched (kitty only)
#   --values default|contrast   value text: terminal default, or the palette's value color
#   --name NAME            output name (default: <layout>-<palette>)
#   --list                 show layouts, palettes and the configs you already made
#
# Layouts are any *.jsonc under this folder (up to 3 levels deep) that contains the logo
# placeholder; finished configs without it are skipped, so folder names don't matter.
# Logo size and padding are set in the layout, not here.
# Palettes you save live in ~/.config/fastfetch/palettes.conf, one per line:  name|L|A|B|V

set -euo pipefail
shopt -u patsub_replacement 2>/dev/null || true

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FF="${FASTFETCH_DIR:-$HOME/.config/fastfetch}"
OUT="$FF/generated"
PAL_FILE="$FF/palettes.conf"
SIZE="34x16"

# name | logo (L) | structure (A) | accent: icons + type labels (B) | values (V, optional)
# colors: hex like #ff4096, or an ANSI code like 34 (those follow your terminal theme)
BUILTIN=(
  "system|34|34|33|97"
  "beyond|#e01b24|#e01b24|#00d4ff|#e2e6ec"
  "arkham|#3fa9f5|#3fa9f5|#e63946|#cfd8e3"
  "psychopass|#a8e2df|#168aa4|#49b8af|#d8f4e2"
  "cyberpunk|#ff2a6d|#fcee0a|#00f0ff|#e6e0ff"
  "danganronpa|#ff4096|#bebecc|#ff4096|#ffd6e8"
  "danganronpa-red|#ff4096|#c81e41|#ff69b4|#ffd6e8"
)

die() { echo "error: $*" >&2; exit 1; }
abspath() { local p="$1"; p="${p%\"}"; p="${p#\"}"; p="${p%\'}"; p="${p#\'}"; p="${p/#\~/$HOME}"; readlink -f -- "$p"; }
json_escape() { local s="$1"; s="${s//\\/\\\\}"; printf '%s' "${s//\"/\\\"}"; }
valid_name() { [[ $1 =~ ^[A-Za-z0-9_-]+$ ]]; }

to_sgr() {   # "#rrggbb" / "rrggbb" -> 38;2;R;G;B   |   "34" or "1;34" -> unchanged
  local c="${1#\#}"
  if   [[ $c =~ ^[0-9a-fA-F]{6}$ ]]; then printf '38;2;%d;%d;%d' "0x${c:0:2}" "0x${c:2:2}" "0x${c:4:2}"
  elif [[ $c =~ ^[0-9]{1,3}(;[0-9]{1,3})*$ ]]; then printf '%s' "$c"
  else die "bad color '$1' (use hex like #ff4096, or an ANSI code like 34)"; fi
}
swatch() { local c; for c in "$@"; do [[ -n $c ]] && printf '\e[%sm██\e[0m ' "$(to_sgr "$c")"; done; return 0; }

palette_table() {   # built-in + saved
  { printf '%s\n' "${BUILTIN[@]}"; [[ -f $PAL_FILE ]] && grep -vE '^[[:space:]]*(#|$)' "$PAL_FILE"; true; } |
    awk -F'|' '{l[$1]=$0; if(!($1 in s)){s[$1]=++n; o[n]=$1}} END{for(i=1;i<=n;i++) print l[o[i]]}'
}
get_palette() { palette_table | awk -F'|' -v n="$1" '$1==n{print; exit}'; }

# ---- layouts ---------------------------------------------------------------
shopt -s nullglob
declare -A TPL; LAYOUTS=()
while IFS= read -r f; do
  grep -q '@LOGO_SOURCE@' "$f" || continue
  n="$(basename "$f" .jsonc)"
  [[ -n ${TPL[$n]:-} ]] && continue
  TPL[$n]="$f"; LAYOUTS+=("$n")
done < <(find "$HERE" -maxdepth 3 -name '*.jsonc' -not -path '*/.git/*' | sort)

colorable() {   # src dest -> add the $1 color tag to every line, unless the art already has $1/$2 tags
  local txt; txt="$(tr -d '\r' < "$1")"
  if grep -qE '\$[1-9]' <<<"$txt"; then printf '%s\n' "$txt" > "$2"
  else sed 's/^/$1/' <<<"$txt" > "$2"; fi
}

# ---- build one config ---------------------------------------------------------
generate() {   # layout pname L A B V mode src values name   (colors already converted with to_sgr)
  local layout="$1" pname="$2" L="$3" A="$4" B="$5" V="$6" mode="$7" src="$8" values="$9" name="${10}"
  local tpl="${TPL[$layout]:-}"
  [[ -n $tpl ]] || die "unknown layout: $layout (try --list)"
  valid_name "$name" || die "bad name '$name' (letters, digits, - and _ only)"
  src="$(abspath "$src")"; [[ -f $src ]] || die "file not found: $src"
  mkdir -p "$OUT"

  local ltype lsource
  case "$mode" in
    ascii)
      if grep -q $'\x1b' "$src"; then
        ltype="file-raw"; lsource="$src"
        echo "note: $src has its own ANSI colors, so the palette can't recolor it"
      else colorable "$src" "$OUT/$name.txt"; ltype="file"; lsource="$OUT/$name.txt"; fi ;;
    convert)
      command -v chafa  >/dev/null || die "chafa missing: sudo dnf install chafa"
      command -v magick >/dev/null || die "ImageMagick missing: sudo dnf install ImageMagick"
      # chafa draws by brightness: fill the silhouette white first (alpha kept) so a dark logo isn't blank
      magick "$src" -channel RGB -fill white -colorize 100 +channel "$OUT/.$name.mask.png"
      chafa -f symbols --symbols ascii --colors none -s "$SIZE" "$OUT/.$name.mask.png" \
        | sed 's/[[:space:]]*$//' \
        | awk 'NF{p=1} p{b[++n]=$0} END{while(n>0 && b[n]=="") n--; for(i=1;i<=n;i++) print b[i]}' > "$OUT/$name.converted.txt"
      rm -f "$OUT/.$name.mask.png"
      [[ -s $OUT/$name.converted.txt ]] || die "conversion gave an empty logo"
      colorable "$OUT/$name.converted.txt" "$OUT/$name.txt"; ltype="file"; lsource="$OUT/$name.txt"
      echo "plain ASCII kept at $OUT/$name.converted.txt (edit it, then: build.sh --ascii that-file --name $name)" ;;
    image) ltype="kitty-direct"; lsource="$src" ;;
    *) die "bad logo mode: $mode" ;;
  esac

  if [[ $values == contrast && -z $V ]]; then echo "note: palette '$pname' has no value color, using the terminal default"; values=default; fi
  [[ $values == contrast ]] || V=""

  local dest="$OUT/$name.jsonc" verb="created"; [[ -f $dest ]] && verb="updated"
  local out; out="$(<"$tpl")"
  out=${out//@LOGO_TYPE@/$(json_escape "$ltype")}
  out=${out//@LOGO_SOURCE@/$(json_escape "$lsource")}
  out=${out//@L@/$L}; out=${out//@A@/$A}; out=${out//@B@/$B}; out=${out//@V@/$V}
  printf '// build.sh: layout=%s palette=%s logo=%s:%s values=%s\n%s\n' "$layout" "$pname" "$mode" "$src" "$values" "$out" > "$dest"
  echo "$verb: $dest   ($layout + $pname + $mode logo)"
  echo "try:     fastfetch -c $dest"
}

list_all() {
  echo "Layouts:"; ((${#LAYOUTS[@]})) && printf '  %s\n' "${LAYOUTS[@]}" || echo "  (none found next to the script)"
  echo "Palettes:"; local n l a b v
  while IFS='|' read -r n l a b v; do printf '  %-16s ' "$n"; swatch "$l" "$a" "$b" "$v"; echo; done < <(palette_table)
  echo "Generated in $OUT:"; local f any=0
  for f in "$OUT"/*.jsonc; do any=1; printf '  %-28s %s\n' "$(basename "$f" .jsonc)" "$(head -1 "$f" | sed 's#^// build.sh: ##')"; done
  ((any)) || echo "  (nothing yet)"
}

# ---- options -----------------------------------------------------------------
LAYOUT=""; PALETTE=""; COLORS=""; SAVE=""; MODE=""; SRC=""; VALUES="default"; NAME=""
while (($#)); do
  case "$1" in
    --layout)  LAYOUT="${2:?--layout needs a name}"; shift 2 ;;
    --palette) PALETTE="${2:?--palette needs a name}"; shift 2 ;;
    --colors)  COLORS="${2:?--colors needs L,A,B[,V]}"; shift 2 ;;
    --save)    SAVE="${2:?--save needs a name}"; shift 2 ;;
    --ascii)   MODE=ascii;   SRC="${2:?--ascii needs a file}";     shift 2 ;;
    --convert) MODE=convert; SRC="${2:?--convert needs an image}"; shift 2 ;;
    --image)   MODE=image;   SRC="${2:?--image needs an image}";   shift 2 ;;
    --size)    SIZE="${2:?--size needs WxH}"; shift 2 ;;
    --values)  VALUES="${2:?--values needs default or contrast}"; shift 2 ;;
    --name)    NAME="${2:?--name needs a name}"; shift 2 ;;
    --list)    list_all; exit 0 ;;
    -h|--help) awk 'NR>1 && /^#/{sub(/^# ?/,""); print; next} NR>1{exit}' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
done
[[ $VALUES == default || $VALUES == contrast ]] || die "--values must be default or contrast"
((${#LAYOUTS[@]})) || die "no layouts found: put a template (it contains the logo placeholder) next to this script"

save_palette() {   # name L A B V   (as typed: hex or ANSI)
  valid_name "$1" || die "bad palette name '$1' (letters, digits, - and _ only)"
  mkdir -p "$FF"; printf '%s|%s|%s|%s|%s\n' "$1" "$2" "$3" "$4" "${5:-}" >> "$PAL_FILE"
  echo "saved palette '$1' in $PAL_FILE"
}
parse_colors() {   # "L,A,B[,V]" -> PL PA PB PV (sgr) and raw copies for saving
  local cl ca cb cv; IFS=',' read -r cl ca cb cv <<<"$1"
  [[ -n $cl && -n $ca && -n $cb ]] || die "--colors needs at least 3 colors: logo,structure,accent[,values]"
  RAW=("$cl" "$ca" "$cb" "${cv:-}")
  PL="$(to_sgr "$cl")"; PA="$(to_sgr "$ca")"; PB="$(to_sgr "$cb")"; PV=""; [[ -n ${cv:-} ]] && PV="$(to_sgr "$cv")"
  return 0
}
use_named_palette() {   # name -> PNAME PL PA PB PV
  local line; line="$(get_palette "$1")"; [[ -n $line ]] || die "unknown palette: $1 (try --list)"
  local n l a b v; IFS='|' read -r n l a b v <<<"$line"
  PNAME="$n"; PL="$(to_sgr "$l")"; PA="$(to_sgr "$a")"; PB="$(to_sgr "$b")"; PV=""; [[ -n ${v:-} ]] && PV="$(to_sgr "$v")"
  return 0
}

# ---- interactive ---------------------------------------------------------------
interactive() {
  local c i n line l a b v names
  while true; do
    if ((${#LAYOUTS[@]} == 1)); then LAYOUT="${LAYOUTS[0]}"; echo "Layout: $LAYOUT"
    else
      echo "Layouts:"; i=0; for n in "${LAYOUTS[@]}"; do i=$((i+1)); printf '  %d) %s\n' "$i" "$n"; done
      read -r -p "Layout [1]: " c; c="${c:-1}"
      if [[ $c =~ ^[0-9]+$ ]]; then LAYOUT="${LAYOUTS[$((c-1))]:-}"; else LAYOUT="$c"; fi
      [[ -n ${TPL[$LAYOUT]:-} ]] || die "unknown layout: $c"
    fi

    echo "Palettes:"; i=0; names=()
    while IFS='|' read -r n l a b v; do i=$((i+1)); names+=("$n"); printf '  %2d) %-16s ' "$i" "$n"; swatch "$l" "$a" "$b" "$v"; echo; done < <(palette_table)
    echo "   c) my own colors"
    read -r -p "Palette [1]: " c; c="${c:-1}"
    if [[ $c == c || $c == C ]]; then
      echo "Hex colors like #ff4096 (or ANSI codes like 34)."
      local cl ca cb cv
      read -r -p "  logo:                 " cl
      read -r -p "  structure (lines):    " ca
      read -r -p "  accent (labels/icons):" cb
      read -r -p "  values (optional):    " cv
      parse_colors "$cl,$ca,$cb,$cv"; PNAME="custom"
      read -r -p "Save it as a palette? name, or Enter to skip: " sv
      if [[ -n $sv ]]; then save_palette "$sv" "${RAW[@]}"; PNAME="$sv"; fi
    else
      if [[ $c =~ ^[0-9]+$ ]]; then c="${names[$((c-1))]:-$c}"; fi
      use_named_palette "$c"
    fi

    cat <<'MENU'
Logo:
  1) ASCII file     recommended: the palette colors it
  2) Image -> ASCII converts once with chafa (needs chafa + ImageMagick)
  3) Image as-is    drawn untouched, kitty only
MENU
    read -r -p "Choice [1]: " c
    case "${c:-1}" in 1) MODE=ascii ;; 2) MODE=convert ;; 3) MODE=image ;; *) die "choose 1, 2 or 3" ;; esac
    read -e -r -p "Path to the file: " SRC
    if [[ $MODE == convert ]]; then read -r -p "ASCII size WxH [$SIZE]: " c; SIZE="${c:-$SIZE}"; fi

    VALUES=default
    if [[ -n $PV ]]; then
      read -r -p "Value text color: 1) terminal default  2) palette's value color [1]: " c
      [[ ${c:-1} == 2 ]] && VALUES=contrast
    fi
    read -r -p "Name for this config [${LAYOUT}-${PNAME}]: " NAME; NAME="${NAME:-${LAYOUT}-${PNAME}}"

    generate "$LAYOUT" "$PNAME" "$PL" "$PA" "$PB" "$PV" "$MODE" "$SRC" "$VALUES" "$NAME"
    read -r -p "Make another one? [y/N] " c
    [[ ${c:-n} =~ ^[Yy] ]] || break
    echo
  done
}

if [[ -z $MODE ]]; then
  [[ -t 0 ]] || die "no logo given: pass --ascii / --convert / --image, or run it in a terminal"
  interactive; exit 0
fi

# ---- one run from flags --------------------------------------------------------
if [[ -z $LAYOUT ]]; then
  ((${#LAYOUTS[@]} == 1)) && LAYOUT="${LAYOUTS[0]}" || die "choose a layout with --layout (try --list)"
fi
if [[ -n $COLORS ]]; then
  [[ -z $PALETTE ]] || die "use either --palette or --colors, not both"
  parse_colors "$COLORS"; PNAME="${SAVE:-custom}"
  [[ -z $SAVE ]] || save_palette "$SAVE" "${RAW[@]}"
else
  [[ -z $SAVE ]] || die "--save needs --colors"
  use_named_palette "${PALETTE:-system}"
fi
NAME="${NAME:-${LAYOUT}-${PNAME}}"
generate "$LAYOUT" "$PNAME" "$PL" "$PA" "$PB" "$PV" "$MODE" "$SRC" "$VALUES" "$NAME"