"""Вставка у вікно kitty.  Ctrl+V — з буфера kitty;  меню (menuctl) передає файл із текстом."""
import os

from kittens.tui.handler import result_handler


def main(args):
    pass


@result_handler(no_ui=True)
def handle_result(args, answer, target_window_id, boss):
    w = boss.window_id_map.get(target_window_id)
    if w is None:
        return
    text = None
    if len(args) > 1:
        try:
            with open(args[1], "rb") as f:
                text = f.read()
            os.unlink(args[1])
        except OSError:
            return
    else:
        try:
            from kitty.clipboard import get_clipboard_string
            text = get_clipboard_string()
        except Exception:
            pass
    if not text:
        boss.paste_from_clipboard()
        return
    if isinstance(text, bytes):
        text = text.decode("utf-8", "replace")
    w.paste_with_actions(text)
