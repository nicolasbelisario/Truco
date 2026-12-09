local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataManager = require(script.Parent.DataManager)
local AnalyticsManager = require(script.Parent.Analytics:WaitForChild("AnalyticsManager"))
local EconomyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Configs"):WaitForChild("EconomyConfig"))

local RobuxManager = {}

local PRODUTOS_PONTOS = EconomyConfig.ProdutosPontosMap
local DOACOES         = EconomyConfig.DoacoesMap


MarketplaceService.ProcessReceipt = function(info)
    local jogador = Players:GetPlayerByUserId(info.PlayerId)
    if not jogador then return Enum.ProductPurchaseDecision.NotProcessedYet end
    if not DataManager.ObterDados(jogador) then
        return Enum.ProductPurchaseDecision.NotProcessedYet
    end

    local currencySpent = (typeof(info.CurrencySpent) == "number" and info.CurrencySpent > 0) and info.CurrencySpent or nil
    local precoFallback = EconomyConfig.ProdutosPrecoRobuxMap and EconomyConfig.ProdutosPrecoRobuxMap[info.ProductId] or 0
    local precoRobux = currencySpent or precoFallback

    local pts = PRODUTOS_PONTOS[info.ProductId]
    if pts then
        local ok, jaProcessado = DataManager.ProcessarReciboAtomico(jogador, info.PurchaseId, pts, precoRobux)
        if ok then
            if not jaProcessado then
                local dadosAtuais = DataManager.ObterDados(jogador)
                AnalyticsManager.RegistrarEconomia(
                    jogador,
                    Enum.AnalyticsEconomyFlowType.Source,
                    pts,
                    (dadosAtuais and dadosAtuais.Pontos) or pts,
                    "RobuxTopup",
                    "Product_" .. tostring(info.ProductId)
                )
                print("[RobuxManager] Compra concluída: " .. jogador.Name .. " recebeu +" .. tostring(pts) .. " Pontos.")
            end
            return Enum.ProductPurchaseDecision.PurchaseGranted
        end
        return Enum.ProductPurchaseDecision.NotProcessedYet
    end

    if DOACOES[info.ProductId] then
        local ok, jaProcessado = DataManager.ProcessarReciboAtomico(jogador, info.PurchaseId, 0, precoRobux)
        if ok then
            if not jaProcessado then
                AnalyticsManager.RegistrarEventoCustom(jogador, "RobuxDonation", precoRobux, { "Product_" .. tostring(info.ProductId) })
                print("[RobuxManager] Doação recebida de " .. jogador.Name .. " (" .. tostring(precoRobux) .. " Robux)")
            end
            return Enum.ProductPurchaseDecision.PurchaseGranted
        end
        return Enum.ProductPurchaseDecision.NotProcessedYet
    end

    return Enum.ProductPurchaseDecision.NotProcessedYet
end

return RobuxManager -- OBRIGATÓRIO: Retornando o módulo no final!