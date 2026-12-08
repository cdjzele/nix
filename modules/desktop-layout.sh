# Writes the pupil's desktop settings (pcmanfm-qt): the template settings
# file with @LEFT@/@TOP@/@BOTTOM@/@CELLX@ filled in, and the positions of the
# icons: some under the computer/network/home/trash column at the left, the
# apps in one row centred under the CoderDojo star.
#   desktop-layout.sh <template> <output dir> <column files> -- <row files>
# (run at every start by the cdj-ninja-lxqt service, see desktop.nix)
#
# pcmanfm-qt snaps icons to a grid that starts at the work area margins
# (WorkAreaMargins: left, top, right, bottom). Cells are 108px + 2 x DesktopCellMargins wide; the
# height is decided by pcmanfm-qt itself (see below). So the margins and
# the cell width are chosen here, from the screen size, such that:
#  - the computer/network/home/trash column sits near the left edge,
#  - the middle of the icon row is the middle of the screen,
#  - the row is halfway between the bottom of the star and the panel.
template=$1 out=$2
shift 2
column=()
while [ $# -gt 0 ] && [ "$1" != -- ]; do column+=("$1"); shift; done
shift
n=$#

size=${CDJ_SCREEN:-1920x1080}   # WxH, measured by the service
W=${size%x*} H=${size#*x}
H=${H%%[^0-9]*}
# Small screens (e.g. 1366x768): smaller panel and desktop icons (the same
# limit as in desktop.nix).
if [ "$H" -lt 900 ]; then panel=36 icon=48; else panel=44 icon=64; fi
# Height of a desktop cell as pcmanfm-qt starts from (136 for 64px icons:
# icon + 3 lines of text + margins), and of an icon with its name.
cellh=$(( icon + 72 )) itemh=$(( icon + 22 ))

# Horizontal. Icons in every second column if that fits next to the left
# column, otherwise in neighbouring columns (narrow screens). For icon
# columns c, c+step, ... the middle of the row must be W/2:
#   2*left = W - (2c + span + 1) * cell
best=99999 mx=3 left=12 cell=114 step=2 col=1
for m in $(seq 0 10); do
  cw=$(( 108 + 2 * m ))
  for st in 2 1; do
    span=$(( (n - 1) * st ))
    for c in $(seq 1 30); do
      l2=$(( W - (2 * c + span + 1) * cw ))
      [ $l2 -lt 20 ] && break
      l=$(( l2 / 2 ))
      [ $l -gt 40 ] && continue
      [ $(( l + (c + span + 1) * cw )) -le $(( W - 12 )) ] || continue
      dl=$(( l - 16 )); [ $dl -lt 0 ] && dl=$(( -dl ))
      score=$(( (st == 1 ? 1000 : 0) + (cw > 114 ? cw - 114 : 114 - cw) * 10 + dl ))
      if [ $score -lt $best ]; then
        best=$score mx=$m left=$l cell=$cw step=$st col=$c
      fi
    done
  done
done

# Vertical. The 1920x1080 wallpaper is zoomed to fill the screen (scale
# s/1000); its star ends at y=738. Wanted: the middle of the row (yc)
# halfway between the star and the panel.
s=$(( W * 1000 / 1920 > H * 1000 / 1080 ? W * 1000 / 1920 : H * 1000 / 1080 ))
star=$(( H / 2 + (738 - 540) * s / 1000 ))
yc=$(( (star + H - panel) / 2 ))
# Row height: pcmanfm-qt starts from $cellh; it shrinks the rows when that
# makes room for one more row, otherwise it spreads the space left at the
# bottom over the rows (DesktopWindow::updateItemDelegate; checked against
# 6 measurements on the Dell). So it depends on the top and bottom margins:
# try margins and take the one with a row whose icon+name (drawn at the top of its cell,
# $itemh high) has its middle closest to yc, with a small top margin.
# The left column (4 icons) must still fit in the height.
best=99999 top=12 bottom=12 rowtop=$yc rowh=$cellh
for t in $(seq 12 60); do
  for b in $(seq 12 2 160); do
    a=$(( H - panel - t - b )); k=$(( a / cellh )); g=$(( a % cellh ))
    sub=$(( (cellh - g + 2 * k + 1) / (2 * k + 2) ))
    if [ $sub -le 6 ]; then c=$(( cellh - 2 * sub )); else c=$(( cellh + 2 * (g / k / 2) )); fi
    [ $(( t + 4 * c )) -gt $(( H - panel - b )) ] && continue
    r=$(( t + (yc - itemh / 2 - t) / c * c ))
    for rt in $r $(( r + c )); do
      [ $(( rt + c + 2 )) -gt $(( H - panel - b )) ] && continue
      d=$(( rt + itemh / 2 - yc )); [ $d -lt 0 ] && d=$(( -d ))
      d=$(( d + (t - 12) / 2 ))   # and the left column not too low
      if [ $d -lt $best ]; then best=$d top=$t bottom=$b rowtop=$rt rowh=$c; fi
    done
  done
done

sed "s/@LEFT@/$left/; s/@TOP@/$top/; s/@BOTTOM@/$bottom/; s/@CELLX@/$mx/; s/@ICON@/$icon/" "$template" > "$out/settings.conf"
# Top left of the cells (+2): pcmanfm-qt only accepts a position when a
# whole cell fits from there, then moves it to the top left of its cell.
x=$(( left + col * cell + 2 ))
y=$(( rowtop + 2 ))
: > "$out/desktop-items-0.conf"
# The column: below the 4 icons pcmanfm-qt puts there itself (continues in
# the next column on low screens).
rows=$(( (H - panel - bottom - top) / rowh ))
i=4
for f in "${column[@]}"; do
  printf '[%s]\npos=@Point(%d %d)\n\n' "$f" $(( left + i / rows * cell + 2 )) $(( top + i % rows * rowh + 2 )) >> "$out/desktop-items-0.conf"
  i=$(( i + 1 ))
done
for f in "$@"; do
  printf '[%s]\npos=@Point(%d %d)\n\n' "$f" $x $y >> "$out/desktop-items-0.conf"
  x=$(( x + step * cell ))
done
echo "screen ${W}x$H: icons $icon, cell $cell, margins $left/$top/$bottom, row at $rowtop (+$rowh), every $step column(s)"
