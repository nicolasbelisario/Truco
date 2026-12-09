local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Eventos = ReplicatedStorage:WaitForChild("Events")
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local TokenBucket = require(script.Parent.Utils:WaitForChild("TokenBucket"))

local AdminManager = {}

local ADMIN_USER_ID = 164867918
local bucketAdmin = TokenBucket.novo(3, 0.5)

Eventos:WaitForChild("AdminActionEvent").OnServerEvent:Connect(function(jogadorLogado, acao, alvoNome, quantidadeStr)
    if not bucketAdmin:Consumir(jogadorLogado) then return end

    if jogadorLogado.UserId ~= ADMIN_USER_ID then 
        warn("Tentativa de uso de Admin bloqueada pelo usuário: " .. jogadorLogado.Name)
        return 
    end

    if typeof(acao) ~= "string" or typeof(alvoNome) ~= "string" then return end
    if acao ~= "Adicionar" and acao ~= "Remover" then return end

    local jogadorAlvo = Players:FindFirstChild(alvoNome)
    if not jogadorAlvo then 
        warn("ADMIN: Jogador '" .. alvoNome .. "' não encontrado no servidor.")
        return 
    end

    local quantidade = tonumber(quantidadeStr)
    if not quantidade or quantidade ~= quantidade or math.abs(quantidade) == math.huge then
        return
    end
    quantidade = math.floor(quantidade)
    if quantidade < 1 or quantidade > 100000 then
        return
    end

    if acao == "Adicionar" then
        DataManager.AdicionarPontos(jogadorAlvo, quantidade, { IgnorarODS = true, IgnorarAnalytics = true })
        print("[TrucoServer][ADMIN] Concedeu " .. quantidade .. " pontos para " .. alvoNome)
    elseif acao == "Remover" then
        DataManager.AdicionarPontos(jogadorAlvo, -quantidade, { IgnorarODS = true, IgnorarAnalytics = true })
        print("[TrucoServer][ADMIN] Removeu " .. quantidade .. " pontos de " .. alvoNome)
    end
end)

return AdminManager