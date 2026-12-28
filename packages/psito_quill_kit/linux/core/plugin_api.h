// A API psito.* que um plugin vê (D-122), em Lua, por cima de uma função só: a
// `pedir(funcao, args)`, que manda o pedido ao Quill e espera. Quem confere a
// permissão e os tamanhos é o Quill (o PluginBroker): um plugin que ache um
// jeito de chamar a `pedir` direto não ganha nada com isso.
#pragma once

namespace pqk {

// Recebe `pedir` e devolve a tabela psito e a função que roda um comando.
constexpr char kPluginApi[] = R"lua(
local pedir = ...
local error, type, tostring, pairs = error, type, tostring, pairs

-- O erro sai com a linha do plugin: o nível 3 é quem chamou a função da API.
local function pede(funcao, args)
  local r = pedir(funcao, args or {})
  if r.erro then error(r.erro, 3) end
  return r.valor
end

-- Os parágrafos chegam em blocos, e o plugin os vê um a um.
local function paragrafos(funcao, args)
  local bloco, i, proximo = {}, 0, 1
  return function()
    i = i + 1
    while bloco[i] == nil do
      if not proximo then return nil end
      args.de = proximo
      local r = pede(funcao, args)
      bloco, proximo, i = r.itens, r.proximo, 1
    end
    return bloco[i]
  end
end

local comandos = {}
local psito = { doc = {}, livro = {}, ui = {} }

function psito.comando(id, funcao)
  if type(id) ~= "string" or type(funcao) ~= "function" then
    error("psito.comando pede o id do comando e uma função", 2)
  end
  comandos[id] = funcao
end

function psito.doc.selecao()
  local v = pede("doc.selecao")
  return v
end
function psito.doc.paragrafos(filtro)
  local args = {}
  for k, v in pairs(filtro or {}) do args[k] = v end
  return paragrafos("doc.paragrafos", args)
end

function psito.livro.capitulos()
  local v = pede("livro.capitulos")
  return v
end
function psito.livro.paragrafos(capitulo)
  return paragrafos("livro.paragrafos", { capitulo = capitulo })
end

function psito.ui.mensagem(texto)
  pede("ui.mensagem", { texto = tostring(texto) })
end
function psito.ui.perguntar(pergunta)
  local v = pede("ui.perguntar", pergunta)
  return v
end

function psito.guardar(valor)
  pede("guardar", { valor = valor })
end
function psito.ler()
  local v = pede("ler")
  return v
end
function psito.exportar(arquivo)
  local v = pede("exportar", arquivo)
  return v
end

return psito, function(id)
  local f = comandos[id]
  if not f then error("o plugin.lua não liga o comando \"" .. id .. "\" com psito.comando", 0) end
  f()
end
)lua";

}  // namespace pqk
