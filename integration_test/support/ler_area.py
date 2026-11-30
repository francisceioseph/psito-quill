# ler_area.py <alvo>: lê a área de transferência do sistema como outro
# programa leria (a volta do M1, D-099), e escreve na saída padrão. <alvo> é
# "texto" (o texto em UTF-8) ou um mime (text/html). Só lê: não toca no
# mouse, no teclado nem na tela. Precisa do python3-gi com o GTK 3.
import sys

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, Gtk  # noqa: E402

area = Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD)
alvo = sys.argv[1]
if alvo == "texto":
    sys.stdout.write(area.wait_for_text() or "")
else:
    dados = area.wait_for_contents(Gdk.Atom.intern(alvo, False))
    sys.stdout.buffer.write(dados.get_data() if dados else b"")
