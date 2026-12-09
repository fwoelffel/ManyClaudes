# dmgbuild settings for build/ManyClaudes.dmg, run by scripts/build-app.sh --dmg.
# Icon centres match the arrow drawn by design/dmg/generate.swift.
import os.path

app = defines["app"]  # noqa: F821 (provided by dmgbuild -D app=…)
app_name = os.path.basename(app)

format = "ULFO"
filesystem = "HFS+"
files = [app]
symlinks = {"Applications": "/Applications"}
icon = "Resources/AppIcon.icns"
background = "Resources/dmg/background.png"  # background@2x.png is picked up beside it

# Height includes the title bar: the content area matches the 560×340 background.
window_rect = ((200, 200), (560, 368))
default_view = "icon-view"
show_status_bar = show_tab_view = show_toolbar = show_pathbar = show_sidebar = False
arrange_by = None
icon_size = 128
text_size = 13
icon_locations = {
    app_name: (140, 150),
    "Applications": (420, 150),
    # Out of sight for people who show hidden files in Finder.
    ".background.tiff": (140, 700),
    ".VolumeIcon.icns": (420, 700),
}
