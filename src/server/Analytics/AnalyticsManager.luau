--!strict
--[[
    AnalyticsManager.luau
    Instrumentação centralizada via AnalyticsService no servidor.
    Respeita limites de cardinalidade, ordem de funis e ignora fluxos administrativos.
]]

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local AnalyticsManager = {}

local MOEDA_PONTOS = "Pontos"
local ONBOARDING_FUNNEL = "Onboarding"

local ultimoPassoOnboarding: { [number]: number } = {}
local passosFunilPorSessao: { [string]: number } = {}
local sessoesPorJogador: { [number]: { string } } = {}

local function ehPlayerReal(jogador: any): boolean
    return typeof(jogador) == "Instance" and jogador:IsA("Player") and jogador.Parent == Players
end

local function montarCustomFields(campos: { string }?): { [Enum.AnalyticsCustomFieldKeys]: string }?
    if type(campos) ~= "table" then
        return nil
    end
    local chaves = {
        Enum.AnalyticsCustomFieldKeys.CustomField01,
        Enum.AnalyticsCustomFieldKeys.CustomField02,
        Enum.AnalyticsCustomFieldKeys.CustomField03,
    }
    local mapa: { [Enum.AnalyticsCustomFieldKeys]: string } = {}
    local temAlgum = false
    for i = 1, 3 do
        local v = campos[i]
        if type(v) == "string" and #v > 0 and #v <= 40 then
            mapa[chaves[i]] = v
            temAlgum = true
        end
    end
    return temAlgum and mapa or nil
end

function AnalyticsManager.RegistrarEconomia(
    jogador: any,
    flowType: Enum.AnalyticsEconomyFlowType,
    quantidade: number,
    saldoFinal: number,
    tipoTransacao: string,
    itemSku: string?,
    camposCustom: { string }?
)
    if not ehPlayerReal(jogador) then return end
    if type(quantidade) ~= "number" or quantidade <= 0 then return end
    if type(saldoFinal) ~= "number" then return end

    local saldoSeguro = math.max(0, math.floor(saldoFinal))
    local qtdSegura = math.max(1, math.floor(quantidade))
    local customMap = montarCustomFields(camposCustom)

    pcall(function()
        AnalyticsService:LogEconomyEvent(
            jogador,
            flowType,
            MOEDA_PONTOS,
            qtdSegura,
            saldoSeguro,
            tipoTransacao,
            itemSku,
            customMap
        )
    end)
end

function AnalyticsManager.RegistrarPassoOnboarding(jogador: any, passo: number, nomePasso: string, camposCustom: { string }?)
    if not ehPlayerReal(jogador) then return end
    if passo < 1 or passo > 100 then return end

    local userId = jogador.UserId
    local ultimo = ultimoPassoOnboarding[userId] or 0
    if passo <= ultimo then
        return
    end
    ultimoPassoOnboarding[userId] = passo

    local customMap = montarCustomFields(camposCustom)
    pcall(function()
        AnalyticsService:LogOnboardingFunnelStepEvent(jogador, passo, nomePasso, customMap)
    end)
end

function AnalyticsManager.IniciarSessaoFunil(jogador: any, _nomeFunil: string?): string
    local guid = HttpService:GenerateGUID(false)
    if ehPlayerReal(jogador) then
        local lista = sessoesPorJogador[jogador.UserId]
        if not lista then
            lista = {}
            sessoesPorJogador[jogador.UserId] = lista
        end
        table.insert(lista, guid)
        passosFunilPorSessao[guid] = 0
        if #lista > 16 then
            local antiga = table.remove(lista, 1)
            if antiga then
                passosFunilPorSessao[antiga] = nil
            end
        end
    end
    return guid
end

function AnalyticsManager.RegistrarPassoFunil(
    jogador: any,
    nomeFunil: string,
    sessionId: string?,
    passo: number,
    nomePasso: string,
    camposCustom: { string }?
)
    if not ehPlayerReal(jogador) then return end
    if type(sessionId) ~= "string" or #sessionId == 0 then return end
    if passo < 1 or passo > 100 then return end

    local ultimo = passosFunilPorSessao[sessionId] or 0
    if passo <= ultimo then
        return
    end
    passosFunilPorSessao[sessionId] = passo

    local customMap = montarCustomFields(camposCustom)
    pcall(function()
        AnalyticsService:LogFunnelStepEvent(jogador, nomeFunil, sessionId, passo, nomePasso, customMap)
    end)
end

function AnalyticsManager.RegistrarEventoCustom(jogador: any, nomeEvento: string, valor: number?, camposCustom: { string }?)
    if not ehPlayerReal(jogador) then return end
    if type(nomeEvento) ~= "string" or #nomeEvento == 0 then return end

    local valNum = (type(valor) == "number") and valor or 1
    local customMap = montarCustomFields(camposCustom)
    pcall(function()
        AnalyticsService:LogCustomEvent(jogador, nomeEvento, valNum, customMap)
    end)
end

function AnalyticsManager.Inicializar()
    -- Módulo pronto; garante registro de limpeza na saída do jogador
end

Players.PlayerRemoving:Connect(function(jogador)
    local userId = jogador.UserId
    ultimoPassoOnboarding[userId] = nil
    local lista = sessoesPorJogador[userId]
    if lista then
        for _, sid in ipairs(lista) do
            passosFunilPorSessao[sid] = nil
        end
        sessoesPorJogador[userId] = nil
    end
end)

return AnalyticsManager
