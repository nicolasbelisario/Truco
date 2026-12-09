local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Eventos = ReplicatedStorage:WaitForChild("Events")
local DataManager = require(script.Parent.DataManager)
local TokenBucket = require(script.Parent.Utils:WaitForChild("TokenBucket"))
local AnalyticsManager = require(script.Parent.Analytics:WaitForChild("AnalyticsManager"))
local EconomyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Configs"):WaitForChild("EconomyConfig"))

local ShopManager = {}
local PRECOS = EconomyConfig.PrecosSkins
local bucketShop = TokenBucket.novo(4, 2)

Eventos.ShopActionEvent.OnServerEvent:Connect(function(jogador, acao, idSkin)
    if not bucketShop:Consumir(jogador) then return end
    if typeof(acao) ~= "string" or typeof(idSkin) ~= "string" then return end
    if #idSkin == 0 or #idSkin > 32 then return end

    local dados = DataManager.ObterDados(jogador)
    if not dados then return end

    if acao == "Comprar" then
        local preco = PRECOS[idSkin]
        if preco and dados.Pontos >= preco and not table.find(dados.SkinsCompradas, idSkin) then
            local sid = AnalyticsManager.IniciarSessaoFunil(jogador, "ShopCheckout")
            AnalyticsManager.RegistrarPassoOnboarding(jogador, 8, "ShopOpened")
            AnalyticsManager.RegistrarPassoFunil(jogador, "ShopCheckout", sid, 1, "AttemptSkinPurchase", { idSkin })

            table.insert(dados.SkinsCompradas, idSkin)
            DataManager.AdicionarPontos(jogador, -preco, { IgnorarAnalytics = true })
            if preco > 0 then
                AnalyticsManager.RegistrarEconomia(
                    jogador,
                    Enum.AnalyticsEconomyFlowType.Sink,
                    preco,
                    dados.Pontos,
                    "SkinPurchase",
                    idSkin
                )
            end
            AnalyticsManager.RegistrarPassoFunil(jogador, "ShopCheckout", sid, 2, "SkinPurchased", { idSkin })
            task.spawn(DataManager.SalvarDadosSemDescarregar, jogador)
        end

    elseif acao == "Equipar" then
        if table.find(dados.SkinsCompradas, idSkin) then
            dados.SkinEquipada = idSkin
            DataManager.Sincronizar(jogador)
        end
    end
end)

return ShopManager