# Makes assets/wallpaper.png (1920x1080) from assets/coderdojo-belgium.jpg:
# the star logo in the upper part on the logo's own blue, leaving room for a
# row of app icons below it (positions: see modules/desktop.nix).
# Run with Docker (from the repository folder):
#   docker run --rm -v cdjnix:/nix -v $PWD:/src -w /src nixos/nix nix \
#     --extra-experimental-features "nix-command flakes" shell \
#     nixpkgs#python3Packages.pillow nixpkgs#python3 -c sh -c \
#     'PYTHONPATH=$(echo /nix/store/*-pillow-*/lib/python3*/site-packages | cut -d" " -f1) python3 scripts/make-wallpaper.py'
from PIL import Image

W, H = 1920, 1080
BLUE = (0, 105, 255)          # the logo's background, #0069ff
STAR_TOP = 40                 # star top edge on the wallpaper
SCALE = 0.5                   # 2000x2000 logo -> 1000x1000
SRC_STAR_TOP = 310            # star bounding box in the logo image
SRC_CENTER_X = 1000

logo = Image.open("assets/coderdojo-belgium.jpg").convert("RGB")
logo = logo.resize((round(logo.width * SCALE), round(logo.height * SCALE)), Image.LANCZOS)
img = Image.new("RGB", (W, H), BLUE)
img.paste(logo, (round(W / 2 - SRC_CENTER_X * SCALE), round(STAR_TOP - SRC_STAR_TOP * SCALE)))
img.save("assets/wallpaper.png", optimize=True)
