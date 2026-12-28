-- Um plugin de exemplo: conta os parágrafos do documento aberto. Não vem ligado
-- nem aparece no Quill; para vê-lo, use "Instalar de uma pasta…" nas
-- Preferências › Plugins e escolha esta pasta.
psito.log("olá do Lua (" .. _VERSION .. ")")

psito.comando("contar", function()
  local total, maior = 0, 0
  for p in psito.doc.paragrafos() do
    total = total + 1
    maior = math.max(maior, utf8.len(p.texto) or #p.texto)
  end
  psito.ui.mensagem("O documento tem " .. total .. " parágrafos. O maior tem "
    .. maior .. " letras.")
end)
