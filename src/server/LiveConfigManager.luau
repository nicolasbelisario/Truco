--!strict
--[[
    LiveConfigManager.luau
    Wrapper seguro sobre ConfigService para parâmetros de balanceamento ao vivo sem republicar.
]]

local Players = game:GetService("Players")

local LiveConfigManager = {}

local DEFAULTS: { [string]: any } = {
    BonusPontosMultiplicador = 1.0,
    TutorialRecompensaPontos = 60,
    VipPassId = 0,
    NotificacoesHabilitadas = true,
}

local snapshotGlobal: any = nil
local cachePorJogador: { [number]: any } = {}
local configServiceRef: any = nil

local function obterConfigService(): any
    if configServiceRef ~= nil then
        return configServiceRef ~= false and configServiceRef or nil
    end
    local ok, svc = pcall(function()
        return game:GetService("ConfigService")
    end)
    if ok and svc then
        configServiceRef = svc
        return svc
    end
    configServiceRef = false
    return nil
end

local function lerSnapshotJogador(jogador: Player): any
    if cachePorJogador[jogador.UserId] ~= nil then
        return cachePorJogador[jogador.UserId] ~= false and cachePorJogador[jogador.UserId] or nil
    end
    local svc = obterConfigService()
    if not svc then
        return nil
    end
    local ok, snap = pcall(function()
        return svc:GetConfigForPlayerAsync(jogador)
    end)
    if ok and snap then
        cachePorJogador[jogador.UserId] = snap
        return snap
    end
    cachePorJogador[jogador.UserId] = false
    return nil
end

function LiveConfigManager.Inicializar()
    task.spawn(function()
        local svc = obterConfigService()
        if not svc then return end
        local ok, snap = pcall(function()
            return svc:GetConfigAsync()
        end)
        if ok and snap then
            snapshotGlobal = snap
        end
    end)
end

function LiveConfigManager.ObterValor(chave: string, jogador: Player?): any
    local padrao = DEFAULTS[chave]
    local snap = (jogador and jogador.Parent == Players) and lerSnapshotJogador(jogador) or snapshotGlobal
    if snap then
        local ok, val = pcall(function()
            return snap:GetValue(chave)
        end)
        if ok and val ~= nil then
            return val
        end
    end
    return padrao
end

function LiveConfigManager.ObterNumero(chave: string, jogador: Player?): number
    local v = LiveConfigManager.ObterValor(chave, jogador)
    if type(v) == "number" and v == v and math.abs(v) ~= math.huge then
        return v
    end
    return tonumber(DEFAULTS[chave]) or 0
end

function LiveConfigManager.ObterBooleano(chave: string, jogador: Player?): boolean
    local v = LiveConfigManager.ObterValor(chave, jogador)
    if type(v) == "boolean" then
        return v
    end
    return DEFAULTS[chave] == true
end

Players.PlayerRemoving:Connect(function(jogador)
    cachePorJogador[jogador.UserId] = nil
end)

return LiveConfigManager
