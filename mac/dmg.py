# Layout of the disk image window (read by dmgbuild).
app = defines["app"]
files = [app]
symlinks = {"Applications": "/Applications"}
icon = defines["icon"]
background = defines["background"]
window_rect = ((240, 200), (640, 400))
icon_size = 112
text_size = 13
icon_locations = {"Antardrashti.app": (170, 205), "Applications": (470, 205)}
format = "UDZO"
