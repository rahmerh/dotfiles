"""kitty draws a custom tab bar only from a tab_bar.py in its config dir; the look is the theme's.

the-sky's theme-picker generates the current theme's tab_bar.py into its state (~/projects/the-sky,
docs/desktop.md → "The prompt"); this hands drawing to it, loading it again when the theme changes.
A theme that sets tab_bar_style custom always ships one; without it, kitty's own separator style draws.
"""

import importlib.util
import os
from types import ModuleType

from kitty.tab_bar import draw_tab_with_separator

STATE = os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state")
CURRENT = os.path.join(STATE, "theme-picker", "current", "tab_bar.py")
_loaded: tuple[str, ModuleType | None] = ("", None)


def _theme() -> ModuleType | None:
    global _loaded
    real = os.path.realpath(CURRENT)
    if real != _loaded[0]:
        module = None
        if os.path.isfile(real):
            spec = importlib.util.spec_from_file_location("theme_tab_bar", real)
            if spec and spec.loader:
                module = importlib.util.module_from_spec(spec)
                spec.loader.exec_module(module)
        _loaded = (real, module)
    return _loaded[1]


def draw_tab(*args):  # noqa: ANN002, ANN201 - kitty's draw_tab signature, passed through
    theme = _theme()
    return (theme.draw_tab if theme else draw_tab_with_separator)(*args)
