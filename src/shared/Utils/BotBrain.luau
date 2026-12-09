--!strict
--[[
    BotBrain.luau
    Módulo puro de tomada de decisão tática para Bots de Truco Paulista.
    Sem dependências de engine/serviços para permitir testes unitários determinísticos.
]]

local CardSettings = require(script.Parent.Parent:WaitForChild("CardSettings"))

local BotBrain = {}

local ORDEM_MANILHA_NAIPE = {
    Paus = 4,    -- Zap
    Copas = 3,
    Espadas = 2,
    Ouros = 1,   -- Pica-fumo
}

local function obterValorVira(vira: any): string?
    if type(vira) == "table" then
        return vira.Value or vira.valor
    elseif type(vira) == "string" then
        return vira
    end
    return nil
end

function BotBrain.CalcularForca(carta: any, valorManilha: string?): number
    if type(carta) ~= "table" then return 0 end
    if carta.IsHidden == true then return 0 end

    if type(carta.ManilhaStrength) == "number" and carta.ManilhaStrength > 0 then
        return 100 + carta.ManilhaStrength
    end

    if valorManilha and carta.Value == valorManilha then
        local mStr = ORDEM_MANILHA_NAIPE[carta.Suit] or 1
        return 100 + mStr
    end

    if type(carta.Strength) == "number" and carta.Strength > 0 then
        return carta.Strength
    end

    local col = CardSettings.Column[carta.Value]
    if col ~= nil then
        return col + 1
    end
    return 0
end

local function ordenarMaoPorForca(mao: { any }, valorManilha: string?): { { carta: any, forca: number } }
    local lista = {}
    for _, c in ipairs(mao) do
        table.insert(lista, {
            carta = c,
            forca = BotBrain.CalcularForca(c, valorManilha),
        })
    end
    table.sort(lista, function(a, b)
        return a.forca < b.forca
    end)
    return lista
end

local function analisarMesa(cartasNaMesa: { any }, equipeBot: string, valorManilha: string?)
    local maiorForca = 0
    local equipeVencendo: string? = nil
    local empatado = false

    for _, jogada in ipairs(cartasNaMesa or {}) do
        local f = BotBrain.CalcularForca(jogada, valorManilha)
        if f > maiorForca then
            maiorForca = f
            equipeVencendo = jogada.Team
            empatado = false
        elseif f == maiorForca and f > 0 then
            if not (jogada.Team ~= nil and equipeVencendo ~= nil and jogada.Team == equipeVencendo) then
                empatado = true
                equipeVencendo = nil
            end
        end
    end

    return maiorForca, equipeVencendo, empatado
end

local function avaliarPontuacaoMao(mao: { any }, valorManilha: string?): (number, number, number)
    local pontos = 0
    local qtdManilhas = 0
    local maiorManilha = 0

    for _, c in ipairs(mao or {}) do
        local f = BotBrain.CalcularForca(c, valorManilha)
        if f >= 100 then
            local m = f - 100
            qtdManilhas += 1
            if m > maiorManilha then maiorManilha = m end
            pontos += (m == 4 and 45) or (m == 3 and 36) or (m == 2 and 28) or 22
        elseif f >= 10 then -- 3
            pontos += 14
        elseif f >= 9 then -- 2
            pontos += 10
        elseif f >= 8 then -- A
            pontos += 7
        elseif f >= 6 then -- J / K
            pontos += 4
        else
            pontos += 1
        end
    end

    return pontos, qtdManilhas, maiorManilha
end

function BotBrain.EscolherJogada(ctx: any): (any, boolean)
    local mao = ctx.Mao or {}
    if #mao == 0 then return nil, false end

    local valorManilha = CardSettings.ObterValorManilha(obterValorVira(ctx.Vira))
    local ordenada = ordenarMaoPorForca(mao, valorManilha)
    local numRodada = ctx.NumRodada or 1
    local dificuldade = ctx.Dificuldade or "Normal"
    local rngVal = (type(ctx.Rng) == "function") and ctx.Rng() or math.random()

    -- Ruído controlado para dificuldade Fácil não jogar como máquina perfeita
    if dificuldade == "Facil" and #ordenada > 1 and rngVal < 0.35 then
        local idx = math.clamp(math.floor(rngVal * 10) % #ordenada + 1, 1, #ordenada)
        local esc = (numRodada > 1 and rngVal < (ctx.ChanceEsconder or 0.02))
        return ordenada[idx].carta, esc
    end

    if #ordenada == 1 then
        local esconderUnica = false
        if numRodada > 1 then
            local maiorMesa, eqVencendo = analisarMesa(ctx.CartasNaMesa, ctx.EquipeBot, valorManilha)
            if eqVencendo ~= ctx.EquipeBot and ordenada[1].forca < maiorMesa and rngVal < (ctx.ChanceEsconder or 0.15) then
                esconderUnica = true
            end
        end
        return ordenada[1].carta, esconderUnica
    end

    local cartasNaMesa = ctx.CartasNaMesa or {}
    local maiorMesa, eqVencendo, empatado = analisarMesa(cartasNaMesa, ctx.EquipeBot, valorManilha)
    local souUltimo = (#cartasNaMesa == 3)
    local chanceEsconder = ctx.ChanceEsconder or 0.05

    -- Caso 1: Parceiro já está ganhando a queda limpa
    if #cartasNaMesa > 0 and eqVencendo == ctx.EquipeBot and not empatado then
        -- Se sou o último ou o parceiro está muito alto (3 ou manilha), economiza jogando a mais fraca
        if souUltimo or maiorMesa >= 10 then
            local esconder = (numRodada > 1 and ordenada[1].forca < 8 and rngVal < chanceEsconder)
            return ordenada[1].carta, esconder
        end
    end

    -- Caso 2: Mesa vazia (mão ou vencedor anterior)
    if #cartasNaMesa == 0 then
        if numRodada == 1 then
            -- Na 1ª queda, tenta fazer a primeira com carta média-forte sem queimar Zap à toa
            if #ordenada >= 2 and ordenada[#ordenada].forca >= 104 and ordenada[#ordenada - 1].forca >= 9 then
                return ordenada[#ordenada - 1].carta, false
            end
            return ordenada[#ordenada].carta, false
        else
            -- Em quedas posteriores, joga a mais forte se já empatou ou se precisa vencer
            return ordenada[#ordenada].carta, false
        end
    end

    -- Caso 3: Tenta vencer com a MENOR carta possível que supere maiorMesa ("fazer por cima")
    for _, item in ipairs(ordenada) do
        if item.forca > maiorMesa then
            return item.carta, false
        end
    end

    -- Caso 4: Se já ganhou a 1ª queda (ou canga ajuda), aceita empatar com a menor carta que empata
    local historico = ctx.HistoricoQuedas or {}
    local ganhouPrimeira = (historico[1] == ctx.EquipeBot)
    if ganhouPrimeira then
        for _, item in ipairs(ordenada) do
            if item.forca == maiorMesa then
                return item.carta, false
            end
        end
    end

    -- Caso 5: Não dá para ganhar a queda -> descarta a carta mais fraca (pode cobrir a partir da 2ª queda)
    local esconder = (numRodada > 1 and rngVal < (chanceEsconder * 2))
    return ordenada[1].carta, esconder
end

function BotBrain.DecidirPedirTruco(ctx: any): boolean
    local mao = ctx.Mao or {}
    if #mao == 0 then return false end
    if ctx.PodePedirTruco == false then return false end

    local valorMao = ctx.ValorMao or 1
    if valorMao >= 12 then return false end

    local valorManilha = CardSettings.ObterValorManilha(obterValorVira(ctx.Vira))
    local pontos, qtdManilhas, maiorManilha = avaliarPontuacaoMao(mao, valorManilha)
    local historico = ctx.HistoricoQuedas or {}
    local ganhouPrimeira = (historico[1] == ctx.EquipeBot)

    local rngVal = (type(ctx.Rng) == "function") and ctx.Rng() or math.random()
    local chanceBase = ctx.ChanceTrucoMaoBase or 0.10

    -- Mão dominante (2+ manilhas ou Zap + carta alta) pede Truco/Seis com alta confiança
    if qtdManilhas >= 2 or (maiorManilha == 4 and pontos >= 55) then
        return valorMao < 9 and (rngVal < 0.80)
    end

    if valorMao == 1 then
        if pontos >= 34 or (ganhouPrimeira and pontos >= 24) then
            return rngVal < math.max(0.55, chanceBase * 3)
        end
        return rngVal < chanceBase
    elseif valorMao == 3 and (ctx.Dificuldade == "Normal" or ctx.Dificuldade == "Dificil") then
        if qtdManilhas >= 1 and ganhouPrimeira and pontos >= 35 then
            return rngVal < 0.45
        end
    end

    return false
end

function BotBrain.DecidirRespostaTruco(ctx: any): string
    local mao = ctx.Mao or {}
    local valorProposto = ctx.ValorProposto or 3
    local valorManilha = CardSettings.ObterValorManilha(obterValorVira(ctx.Vira))
    local pontos, qtdManilhas, maiorManilha = avaliarPontuacaoMao(mao, valorManilha)
    local historico = ctx.HistoricoQuedas or {}
    local ganhouPrimeira = (historico[1] == ctx.EquipeBot)

    local rngVal = (type(ctx.Rng) == "function") and ctx.Rng() or math.random()
    local chanceBase = ctx.ChanceAceitarTruco or 0.60

    -- Mão monstruosa aumenta se ainda estiver abaixo de 12
    if valorProposto < 12 then
        if qtdManilhas >= 2 or (maiorManilha == 4 and pontos >= 55 and ganhouPrimeira) then
            if rngVal < 0.72 then
                return "Aumentar"
            end
            return "Aceitar"
        end
    end

    -- Critério de aceitação por força real
    local limiarAceitar = (valorProposto <= 3 and 24) or (valorProposto <= 6 and 32) or 42
    if ganhouPrimeira then
        limiarAceitar -= 8
    end

    if pontos >= limiarAceitar then
        return "Aceitar"
    end

    -- Blefe/coragem residual calibrada pela dificuldade apenas em valores baixos
    if valorProposto <= 3 and pontos >= 14 and rngVal < (chanceBase * 0.45) then
        return "Aceitar"
    end

    return "Correr"
end

function BotBrain.DecidirMaoDeOnze(maoBot: { any }, maoParceiro: { any }, vira: any, dificuldadeCfg: any): string
    local valorManilha = CardSettings.ObterValorManilha(obterValorVira(vira))
    local minManilha = (type(dificuldadeCfg) == "table" and dificuldadeCfg.MinManilhaStrengthMaoDeOnze) or 3

    local combinada = {}
    for _, c in ipairs(maoBot or {}) do table.insert(combinada, c) end
    for _, c in ipairs(maoParceiro or {}) do table.insert(combinada, c) end

    local pontos, qtdManilhas, maiorManilha = avaliarPontuacaoMao(combinada, valorManilha)
    if maiorManilha >= minManilha or qtdManilhas >= 2 or pontos >= 48 then
        return "JOGAR"
    end
    return "CORRER"
end

return BotBrain
