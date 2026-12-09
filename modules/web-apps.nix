# The web apps that Chrome installs by policy (chrome.nix), with the short
# names shown on the desktop and in the menu (desktop.nix). The id is the
# one Chrome gives the app (see ~/.local/share/applications on a laptop:
# chrome-<id>-Default.desktop); it cannot be computed from the url here.
# "start" (optional): the page the app opens on, if not the site's own start
# page (it must be on the same site).
[
  { id = "hoiikmppipjhjfaalhmpnmhffgbgpcnf"; name = "SPIKE"; url = "https://spike.legoeducation.com/"; }
  { id = "mcmafngehdlkdbalhhjdclldacchajan"; name = "MakeCode"; url = "https://makecode.microbit.org/"; }
  { id = "acinfnmkbgebpkcmdajillkigindgodg"; name = "Scratch"; url = "https://scratch.mit.edu/projects/editor/"; }
  { id = "onhfehddncknibfjfiainpjlopimgabj"; name = "Delightex"; url = "https://edu.delightex.com/"; }
  { id = "opiniemdapoofafkdlicdfoeepffdncf"; name = "ViKiD"; url = "https://vikid.be/"; start = "https://vikid.be/play?classroom=2"; }
]
