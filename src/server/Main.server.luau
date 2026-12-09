local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GerenciadorMesas = require(script.Parent:WaitForChild("TableManager"))

local DataManager = require(script.Parent:WaitForChild("DataManager"))
local LiveConfigManager = require(script.Parent:WaitForChild("LiveConfigManager"))
local PolicyManager = require(script.Parent:WaitForChild("PolicyManager"))
local AnalyticsManager = require(script.Parent:WaitForChild("Analytics"):WaitForChild("AnalyticsManager"))
local ProgressionManager = require(script.Parent:WaitForChild("ProgressionManager"))
require(script.Parent:WaitForChild("ShopManager"))
require(script.Parent:WaitForChild("RobuxManager"))
require(script.Parent:WaitForChild("AdminManager"))
require(script.Parent:WaitForChild("LeaderboardManager"))
local LobbyNPCManager = require(script.Parent:WaitForChild("LobbyNPCManager"))

LiveConfigManager.Inicializar()
PolicyManager.Inicializar()
AnalyticsManager.Inicializar()
ProgressionManager.Inicializar()

local buildStamp = string.format("v%d-%s", game.PlaceVersion, os.date("!%Y%m%dT%H%MZ"))
workspace:SetAttribute("BuildStamp", buildStamp)

pcall(function()
    game.ServerRestartScheduled:Connect(function(restartTime, source, _attributes)
        warn(string.format("[TrucoServer] Reinício programado (%s) em %s", tostring(source), tostring(restartTime)))
        local Eventos = ReplicatedStorage:FindFirstChild("Events")
        local statusEv = Eventos and Eventos:FindFirstChild("GameStatusEvent")
        for _, j in ipairs(Players:GetPlayers()) do
            if statusEv and statusEv:IsA("RemoteEvent") then
                statusEv:FireClient(j, "Atualização do servidor em breve. Seu progresso está salvo.", 0)
            end
            task.spawn(DataManager.SalvarDadosSemDescarregar, j)
        end
    end)
end)

local pastaMesas = workspace:WaitForChild("MesasFolder") 
GerenciadorMesas.Inicializar(pastaMesas)
LobbyNPCManager.Inicializar()

print(string.format("[TrucoServer] Boot concluído | BuildStamp=%s | PlaceVersion=%d | JobId=%s", buildStamp, game.PlaceVersion, tostring(game.JobId)))