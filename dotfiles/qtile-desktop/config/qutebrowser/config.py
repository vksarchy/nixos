# qutebrowser: minimal, keyboard-driven, ad-blocking.
# Structure/ideas from BreadOnPenguins' dots (github.com/BreadOnPenguins/dots).
# Colours follow the active qtile colourscheme (Alt+p c / dtos-colorscheme); reload
# with `cs` (dtos-colorscheme does that for you when qutebrowser is open).
# pylint: disable=C0111
c = c  # noqa: F821 pylint: disable=E0602,C0103
config = config  # noqa: F821 pylint: disable=E0602,C0103

import os
import re

config.load_autoconfig(False)   # config.py is the single source of truth (no :set leftovers)

# ---------------------------------------------------------------- colours
# Palette order in ~/.config/qtile/colors.py:
#   0 bg  1 fg  2 alt-bg  3 red  4 green  5 yellow  6 blue  7 purple  8 cyan  9 grey
_FALLBACK = ["#1d1f21", "#c5c8c6", "#373b41", "#cc6666", "#b5bd68", "#e6c547",
             "#81a2be", "#b294bb", "#70c0ba", "#7d7d7d"]


def _palette():
    try:
        qdir = os.path.expanduser("~/.config/qtile")
        with open(f"{qdir}/config.py") as f:
            name = re.search(r"^colors = colors\.(\w+)", f.read(), re.M).group(1)
        ns = {}
        with open(f"{qdir}/colors.py") as f:
            exec(f.read(), ns)
        return [p[0] for p in ns[name]]
    except Exception:
        return _FALLBACK


bg, fg, alt, red, green, yellow, blue, purple, cyan, grey = _palette()
_light = sum(int(bg[i:i + 2], 16) for i in (1, 3, 5)) > 3 * 128

c.colors.statusbar.normal.bg = bg
c.colors.statusbar.normal.fg = fg
c.colors.statusbar.insert.bg = green
c.colors.statusbar.insert.fg = bg
c.colors.statusbar.command.bg = bg
c.colors.statusbar.command.fg = fg
c.colors.statusbar.passthrough.bg = purple
c.colors.statusbar.passthrough.fg = bg
c.colors.statusbar.private.bg = alt
c.colors.statusbar.private.fg = fg
c.colors.statusbar.progress.bg = blue
c.colors.statusbar.url.fg = fg
c.colors.statusbar.url.success.http.fg = fg
c.colors.statusbar.url.success.https.fg = green
c.colors.statusbar.url.error.fg = red
c.colors.statusbar.url.warn.fg = yellow
c.colors.statusbar.url.hover.fg = cyan

c.colors.tabs.bar.bg = bg
c.colors.tabs.even.bg = bg
c.colors.tabs.odd.bg = bg
c.colors.tabs.even.fg = grey
c.colors.tabs.odd.fg = grey
c.colors.tabs.selected.even.bg = alt
c.colors.tabs.selected.odd.bg = alt
c.colors.tabs.selected.even.fg = fg
c.colors.tabs.selected.odd.fg = fg
c.colors.tabs.indicator.start = blue
c.colors.tabs.indicator.stop = green
c.colors.tabs.indicator.error = red

c.colors.completion.fg = fg
c.colors.completion.odd.bg = bg
c.colors.completion.even.bg = bg
c.colors.completion.category.bg = alt
c.colors.completion.category.fg = fg
c.colors.completion.category.border.top = bg
c.colors.completion.category.border.bottom = bg
c.colors.completion.item.selected.bg = alt
c.colors.completion.item.selected.fg = fg
c.colors.completion.item.selected.border.top = alt
c.colors.completion.item.selected.border.bottom = alt
c.colors.completion.match.fg = yellow
c.colors.completion.item.selected.match.fg = yellow
c.colors.completion.scrollbar.bg = bg
c.colors.completion.scrollbar.fg = grey

c.colors.hints.bg = yellow
c.colors.hints.fg = bg
c.colors.hints.match.fg = red
c.hints.border = f"1px solid {bg}"

c.colors.messages.info.bg = bg
c.colors.messages.info.fg = fg
c.colors.messages.warning.bg = bg
c.colors.messages.warning.fg = yellow
c.colors.messages.error.bg = bg
c.colors.messages.error.fg = red
c.colors.downloads.bar.bg = bg
c.colors.downloads.start.bg = blue
c.colors.downloads.start.fg = bg
c.colors.downloads.stop.bg = green
c.colors.downloads.stop.fg = bg
c.colors.downloads.error.bg = red
c.colors.downloads.error.fg = bg
c.colors.tooltip.bg = alt
c.colors.tooltip.fg = fg
c.colors.prompts.bg = bg
c.colors.prompts.fg = fg
c.colors.prompts.border = f"1px solid {alt}"
c.colors.prompts.selected.bg = alt
c.colors.keyhint.bg = bg
c.colors.keyhint.fg = fg
c.colors.keyhint.suffix.fg = yellow
c.colors.webpage.bg = bg           # no white flash while a page loads

# Web pages: dark mode on dark schemes (not for local files); tell sites we prefer dark
c.colors.webpage.darkmode.enabled = not _light
c.colors.webpage.darkmode.algorithm = "lightness-cielab"
c.colors.webpage.darkmode.policy.images = "smart"
config.set("colors.webpage.darkmode.enabled", False, "file://*")
c.colors.webpage.preferred_color_scheme = "light" if _light else "dark"

# ---------------------------------------------------------------- look: minimal
c.fonts.default_family = "Ubuntu Nerd Font"
c.fonts.default_size = "11pt"
c.tabs.show = "multiple"           # tab bar only when there is more than one tab
c.tabs.position = "top"
c.tabs.padding = {"top": 4, "bottom": 4, "left": 8, "right": 8}
c.tabs.indicator.width = 0
c.tabs.title.format = "{audio}{current_title}"
c.tabs.title.format_pinned = "{audio}{index}"
c.tabs.favicons.show = "never"
c.statusbar.padding = {"top": 3, "bottom": 3, "left": 6, "right": 6}
c.statusbar.widgets = ["keypress", "url", "scroll", "progress"]
c.scrolling.bar = "never"
c.window.title_format = "{perc}{current_title}"
c.url.start_pages = ["about:blank"]
c.url.default_page = "about:blank"

# ---------------------------------------------------------------- speed / behaviour
c.auto_save.session = True         # restore tabs after quit/crash
c.scrolling.smooth = False
c.content.prefers_reduced_motion = True
c.content.autoplay = False
c.content.notifications.enabled = False
c.content.geolocation = False
c.content.register_protocol_handler = False
c.content.pdfjs = True
c.tabs.background = True           # open links in a background tab
c.tabs.last_close = "close"
c.tabs.select_on_remove = "prev"
c.completion.height = "35%"
c.completion.shrink = True
c.completion.web_history.max_items = 3000
c.completion.open_categories = ["searchengines", "quickmarks", "bookmarks", "history"]
c.hints.chars = "asdfghjkl"
c.hints.uppercase = True
c.input.insert_mode.auto_load = True   # focus a text field -> insert mode
c.downloads.location.directory = "~/Downloads"
c.downloads.location.prompt = False
c.downloads.remove_finished = 8000
c.editor.command = ["kitty", "-e", "nvim", "-f", "{file}", "-c", "normal {line}G{column0}l"]

# ---------------------------------------------------------------- privacy + ad blocking
c.content.cookies.accept = "no-3rdparty"
c.content.headers.do_not_track = True
c.content.headers.referer = "same-domain"
c.content.webrtc_ip_handling_policy = "default-public-interface-only"
config.set("content.webgl", False, "*")
config.set("content.javascript.clipboard", "access", "*")

# Fedora has no python-adblock, so blocking is hosts-list based (still blocks ad/tracker
# domains). The adblock (EasyList-style) lists below take over automatically if the
# `adblock` Python module is ever installed.  Update lists with `:adblock-update` (`ba`).
c.content.blocking.enabled = True
c.content.blocking.method = "auto"
c.content.blocking.hosts.lists = [
    "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts",
    "https://adaway.org/hosts.txt",
    "https://pgl.yoyo.org/adservers/serverlist.php?hostformat=hosts&showintro=0&mimetype=plaintext",
]
c.content.blocking.adblock.lists = [
    "https://easylist.to/easylist/easylist.txt",
    "https://easylist.to/easylist/easyprivacy.txt",
    "https://github.com/uBlockOrigin/uAssets/raw/master/filters/filters.txt",
    "https://github.com/uBlockOrigin/uAssets/raw/master/filters/privacy.txt",
    "https://github.com/uBlockOrigin/uAssets/raw/master/filters/badware.txt",
    "https://github.com/uBlockOrigin/uAssets/raw/master/filters/annoyances-cookies.txt",
]
# YouTube ads: ~/.config/qutebrowser/greasemonkey/yt-ads.js skips them automatically.

# ---------------------------------------------------------------- search engines
c.url.searchengines = {
    "DEFAULT": "https://duckduckgo.com/?q={}",
    "!yt": "https://www.youtube.com/results?search_query={}",
    "!gh": "https://github.com/search?o=desc&q={}&s=stars",
    "!w": "https://en.wikipedia.org/w/index.php?search={}",
    "!aw": "https://wiki.archlinux.org/?search={}",
    "!nix": "https://search.nixos.org/packages?query={}",
    "!fp": "https://packages.fedoraproject.org/search?query={}",
}

# ---------------------------------------------------------------- keys
config.bind("=", "cmd-set-text -s :open")
config.bind("O", "cmd-set-text -s :open -t")
config.bind("cs", "config-source")
config.bind("T", "hint links tab")
config.bind("pp", "open -- {clipboard}")
config.bind("pP", "open -- {primary}")
config.bind("pt", "open -t -- {clipboard}")
config.bind("gJ", "tab-move +")
config.bind("gK", "tab-move -")
config.bind("J", "tab-prev")        # swap: J/K move between tabs like vim buffers
config.bind("K", "tab-next")
config.bind("xt", "config-cycle tabs.show multiple never")
config.bind("xb", "config-cycle statusbar.show always never")
config.bind("xd", "config-cycle colors.webpage.darkmode.enabled")
config.bind("xj", "config-cycle -p -t -u *://{url:host}/* content.javascript.enabled")
config.bind("ba", "adblock-update")
config.bind(",m", "spawn mpv --force-window=immediate {url}")           # page -> mpv (yt-dlp)
config.bind(";m", "hint links spawn mpv --force-window=immediate {hint-url}")
config.bind(",c", "spawn sh -c 'printf %s {url} | xclip -selection clipboard'")
