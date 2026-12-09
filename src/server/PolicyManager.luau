--!strict
--[[
    PolicyManager.luau
    Verifica restrições regionais via PolicyService e posse de GamePasses (incluindo Free Trials).
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")

local LiveConfigManager = require(script.Parent:WaitForChild("LiveConfigManager"))

local PolicyManager = {}

local cachePoliticas: { [number]: { [string]: any } } = {}
local cacheVIP: { [number]: { ativo: boolean, comprado: boolean } } = {}

local POLITICA_PADRAO_RESTRITA = {
    ArePaidRandomItemsRestricted = true,
    IsPaidItemTradingAllowed = false,
}

local function consultarPolitica(jogador: Player): { [string]: any }
    local existente = cachePoliticas[jogador.UserId]
    if existente then
        return existente
    end
    local ok, info = pcall(function()
        return PolicyService:GetPolicyInfoForPlayerAsync(jogador)
    end)
    if ok and type(info) == "table" then
        cachePoliticas[jogador.UserId] = info
        return info
    end
    return POLITICA_PADRAO_RESTRITA
end

function PolicyManager.ObterPolitica(jogador: Player): { [string]: any }
    if typeof(jogador) ~= "Instance" or not jogador:IsA("Player") then
        return POLITICA_PADRAO_RESTRITA
    end
    return consultarPolitica(jogador)
end

function PolicyManager.PodeItensAleatoriosPagos(jogador: Player): boolean
    local pol = PolicyManager.ObterPolitica(jogador)
    return pol.ArePaidRandomItemsRestricted == false
end

function PolicyManager.AtualizarPasseVIP(jogador: Player): (boolean, boolean)
    if typeof(jogador) ~= "Instance" or not jogador:IsA("Player") or jogador.Parent ~= Players then
        return false, false
    end

    local vipPassId = math.floor(LiveConfigManager.ObterNumero("VipPassId", jogador))
    if vipPassId <= 0 then
        cacheVIP[jogador.UserId] = { ativo = false, comprado = false }
        jogador:SetAttribute("VIPAtivo", false)
        jogador:SetAttribute("VIPComprado", false)
        return false, false
    end

    local ativoAgora = false
    local compradoPermanente = false

    local okInfo, passInfo = pcall(function()
        return (MarketplaceService :: any):GetPassOwnershipAsync(jogador, vipPassId)
    end)
    if okInfo and type(passInfo) == "table" then
        ativoAgora = (passInfo.Active == true) or (passInfo.Owned == true)
        compradoPermanente = (passInfo.Owned == true)
    else
        local okLegado, owns = pcall(function()
            return MarketplaceService:UserOwnsGamePassAsync(jogador.UserId, vipPassId)
        end)
        if okLegado and owns == true then
            ativoAgora = true
            compradoPermanente = false -- conservador caso esteja em free trial
        end
    end

    cacheVIP[jogador.UserId] = { ativo = ativoAgora, comprado = compradoPermanente }
    jogador:SetAttribute("VIPAtivo", ativoAgora)
    jogador:SetAttribute("VIPComprado", compradoPermanente)
    return ativoAgora, compradoPermanente
end

function PolicyManager.TemPasseVIPAtivo(jogador: Player): (boolean, boolean)
    if typeof(jogador) ~= "Instance" or not jogador:IsA("Player") then
        return false, false
    end
    local cached = cacheVIP[jogador.UserId]
    if cached then
        return cached.ativo, cached.comprado
    end
    return PolicyManager.AtualizarPasseVIP(jogador)
end

function PolicyManager.Inicializar()
    Players.PlayerAdded:Connect(function(jogador)
        task.spawn(function()
            consultarPolitica(jogador)
            PolicyManager.AtualizarPasseVIP(jogador)
        end)
    end)

    for _, jogador in ipairs(Players:GetPlayers()) do
        task.spawn(function()
            consultarPolitica(jogador)
            PolicyManager.AtualizarPasseVIP(jogador)
        end)
    end

    MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(jogador, gamePassId, wasPurchased)
        if not wasPurchased then return end
        local vipPassId = math.floor(LiveConfigManager.ObterNumero("VipPassId", jogador))
        if vipPassId > 0 and gamePassId == vipPassId then
            cacheVIP[jogador.UserId] = nil
            task.spawn(function()
                PolicyManager.AtualizarPasseVIP(jogador)
            end)
        end
    end)

    Players.PlayerRemoving:Connect(function(jogador)
        cachePoliticas[jogador.UserId] = nil
        cacheVIP[jogador.UserId] = nil
    end)
end

return PolicyManager
