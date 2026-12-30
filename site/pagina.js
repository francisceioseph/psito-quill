// Sem este arquivo a página mostra tudo: os botões só aparecem com ele.
for (const group of document.querySelectorAll('.visuais, .distros')) {
  const buttons = [...group.querySelectorAll('button')];
  const show = (chosen) => {
    for (const b of buttons) {
      b.setAttribute('aria-pressed', String(b === chosen));
      document.getElementById(b.dataset.mostra).hidden = b !== chosen;
    }
  };
  for (const b of buttons) b.addEventListener('click', () => show(b));
  group.hidden = false;
  show(buttons[0]);
}

for (const button of document.querySelectorAll('.copiar')) {
  if (!navigator.clipboard) break;
  button.hidden = false;
  const label = button.textContent;
  button.addEventListener('click', async () => {
    const pre = button.parentElement.querySelector('pre');
    try {
      await navigator.clipboard.writeText(pre.textContent);
      button.textContent = 'Copiado';
    } catch {
      getSelection().selectAllChildren(pre);
      button.textContent = 'Selecionado: use Ctrl+C';
    }
    setTimeout(() => (button.textContent = label), 2500);
  });
}
