local CardSettings = {
    Suits = {"Ouros", "Espadas", "Copas", "Paus"},
    Values = {"4", "5", "6", "7", "Q", "J", "K", "A", "2", "3"},
    ManilhaFixa = false,

    -- Linhas (Y) baseadas no Naipe (Começando do 0)
    Row = { 
        ["Ouros"] = 0, ["Espadas"] = 1, ["Copas"] = 2, ["Paus"] = 3 
    },
    
    -- Colunas (X) baseadas no Valor (Começando do 0)
    Column = { 
        ["4"] = 0, ["5"] = 1, ["6"] = 2, ["7"] = 3, ["Q"] = 4, 
        ["J"] = 5, ["K"] = 6, ["A"] = 7, ["2"] = 8, ["3"] = 9 
    },

    -- Metadados de Manilhas (RN-07: Paus/Zap > Copas > Espadas > Ouros)
    SuitSymbols = {
        ["Paus"]    = "de Paus",
        ["Copas"]   = "de Copas",
        ["Espadas"] = "de Espadas",
        ["Ouros"]   = "de Ouros",
    },

    ManilhaInfoPorNaipe = {
        ["Paus"]    = { Nome = "ZAP",     Selo = "ZAP",     Ordem = 4, CorTexto = Color3.fromRGB(40, 34, 28),  CorFundo = Color3.fromRGB(255, 204, 54) },
        ["Copas"]   = { Nome = "COPAS",   Selo = "COPAS",   Ordem = 3, CorTexto = Color3.fromRGB(255, 255, 255), CorFundo = Color3.fromRGB(238, 78, 72)  },
        ["Espadas"] = { Nome = "ESPADAS", Selo = "ESPADAS", Ordem = 2, CorTexto = Color3.fromRGB(255, 255, 255), CorFundo = Color3.fromRGB(76, 178, 246) },
        ["Ouros"]   = { Nome = "OUROS",   Selo = "OUROS",   Ordem = 1, CorTexto = Color3.fromRGB(40, 34, 28),  CorFundo = Color3.fromRGB(255, 176, 78) },
    },

    -- ========================================================
    -- REGISTRO DE SKINS (COLE SEUS IDs AQUI!)
    -- ========================================================
    Skins = {
        ["Padrao"] = {
            SpriteSheetId = "rbxassetid://71265377205830", 
            CardWidth = 93,
            CardHeight = 133,
        },
        ["Praca"] = {
            SpriteSheetId = "rbxassetid://71265377205830",
            CardWidth = 93,
            CardHeight = 133,
            TintColor = Color3.fromRGB(244, 228, 196),
        },
        ["Rosa"] = {
            SpriteSheetId = "rbxassetid://72215825993264",
            CardWidth = 93, 
            CardHeight = 133,
        },
        ["Nacional"] = {
            SpriteSheetId = "rbxassetid://120203539916545",
            CardWidth = 93, 
            CardHeight = 133,
        },
        ["Estrela"] = {
            SpriteSheetId = "rbxassetid://122080376953829",
            CardWidth = 93, 
            CardHeight = 133,
        }
    }
}

-- [MÉTODO] Aplica o recorte inteligente da carta usando 1 única imagem
function CardSettings.AplicarSkinCarta(elementoGUI, valor, naipe, escondida, nomeSkin)
    -- Se por acaso pedir uma skin que não existe, cai na Padrao
    nomeSkin = nomeSkin or "Padrao"
    local skin = CardSettings.Skins[nomeSkin] or CardSettings.Skins["Padrao"]
    
    if not skin then return end

    -- Aplica a imagem da Spritesheet
    elementoGUI.Image = skin.SpriteSheetId
    elementoGUI.ImageColor3 = skin.TintColor or Color3.new(1, 1, 1)
    
    if escondida then
        -- O Fundo da carta está na última coluna (Índice 10), Linha 0
        elementoGUI.ImageRectSize = Vector2.new(skin.CardWidth, skin.CardHeight)
        elementoGUI.ImageRectOffset = Vector2.new(10 * skin.CardWidth, 0)
    else
        -- Acha a coordenada exata da frente da carta
        local colunaX = CardSettings.Column[valor] or 0
        local linhaY = CardSettings.Row[naipe] or 0
        
        -- Recorta o retângulo exato
        elementoGUI.ImageRectSize = Vector2.new(skin.CardWidth, skin.CardHeight)
        elementoGUI.ImageRectOffset = Vector2.new(colunaX * skin.CardWidth, linhaY * skin.CardHeight)
    end
end

-- [MÉTODO] Calcula o valor da Manilha a partir do valor da Vira (RN-06: 3 gira para 4)
function CardSettings.ObterValorManilha(valorVira)
    if not valorVira then return nil end
    local valor = (type(valorVira) == "table") and (valorVira.Value or valorVira.valor) or valorVira
    local idx = table.find(CardSettings.Values, valor)
    if not idx then return nil end
    local function congelarTabela(t)
    for _, v in pairs(t) do
        if type(v) == "table" and not table.isfrozen(v) then
            congelarTabela(v)
        end
    end
    if not table.isfrozen(t) then
        table.freeze(t)
    end
end
congelarTabela(CardSettings.Suits)
congelarTabela(CardSettings.Values)
congelarTabela(CardSettings.Row)
congelarTabela(CardSettings.Column)
congelarTabela(CardSettings.SuitSymbols)
congelarTabela(CardSettings.ManilhaInfoPorNaipe)
congelarTabela(CardSettings.Skins)

return CardSettings.Values[(idx % #CardSettings.Values) + 1]
end

-- [MÉTODO] Verifica se uma carta é Manilha para a Vira informada
function CardSettings.EhManilha(valorCarta, valorVira)
    local valorManilha = CardSettings.ObterValorManilha(valorVira)
    return valorManilha ~= nil and valorCarta == valorManilha
end

-- [MÉTODO] Retorna metadados da Manilha (Selo, Nome, Ordem, CorTexto) se a carta for Manilha
function CardSettings.ObterInfoManilha(valorCarta, naipeCarta, valorVira)
    if not CardSettings.EhManilha(valorCarta, valorVira) then
        return nil
    end
    local function congelarTabela(t)
    for _, v in pairs(t) do
        if type(v) == "table" and not table.isfrozen(v) then
            congelarTabela(v)
        end
    end
    if not table.isfrozen(t) then
        table.freeze(t)
    end
end
congelarTabela(CardSettings.Suits)
congelarTabela(CardSettings.Values)
congelarTabela(CardSettings.Row)
congelarTabela(CardSettings.Column)
congelarTabela(CardSettings.SuitSymbols)
congelarTabela(CardSettings.ManilhaInfoPorNaipe)
congelarTabela(CardSettings.Skins)

return CardSettings.ManilhaInfoPorNaipe[naipeCarta]
end

local function congelarTabela(t)
    for _, v in pairs(t) do
        if type(v) == "table" and not table.isfrozen(v) then
            congelarTabela(v)
        end
    end
    if not table.isfrozen(t) then
        table.freeze(t)
    end
end
congelarTabela(CardSettings.Suits)
congelarTabela(CardSettings.Values)
congelarTabela(CardSettings.Row)
congelarTabela(CardSettings.Column)
congelarTabela(CardSettings.SuitSymbols)
congelarTabela(CardSettings.ManilhaInfoPorNaipe)
congelarTabela(CardSettings.Skins)

return CardSettings