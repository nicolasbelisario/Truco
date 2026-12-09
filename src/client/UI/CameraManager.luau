local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local CameraManager = {}
local Camera = workspace.CurrentCamera

local pastaMesaAtual = nil
local nomeAssentoAtual = nil
local modoMesaAtivo = false
local modoCameraLivre = false
local modoEspectador = false
local mesaEspectador = nil
local emTensao = false
local tweenAtual = nil
local connViewport = nil
local connCameraChanged = nil
local connCharacterAdded = nil
local connHumanoidDied = nil
local cadeiraOcultaAtual = nil
local efeitosAvatarOcultos = {}
local listenersModo = {}
local shakeToken = 0

local function obterCamera()
    Camera = workspace.CurrentCamera or Camera
    return Camera
end

local function notificarListeners()
    for _, cb in ipairs(listenersModo) do
        task.spawn(cb, modoCameraLivre, modoMesaAtivo)
    end
end

local function cancelarTween()
    if tweenAtual then
        tweenAtual:Cancel()
        tweenAtual = nil
    end
end

-- Oculta o avatar local, efeitos de acessórios e o encosto da cadeira ocupada durante a visão tabletop,
-- evitando bloqueio do tampo da mesa no mobile/desktop e restaurando ao sair ou usar câmera livre.
local function definirVisibilidadeAvatarLocal(ocultar)
    local plr = Players.LocalPlayer
    local char = plr and plr.Character
    local valor = ocultar and 1 or 0

    if char then
        for _, desc in ipairs(char:GetDescendants()) do
            if desc:IsA("BasePart") or desc:IsA("Decal") then
                desc.LocalTransparencyModifier = valor
            elseif desc:IsA("ParticleEmitter") or desc:IsA("Trail") or desc:IsA("Beam") then
                if ocultar then
                    if efeitosAvatarOcultos[desc] == nil then
                        efeitosAvatarOcultos[desc] = desc.Enabled
                    end
                    desc.Enabled = false
                elseif efeitosAvatarOcultos[desc] ~= nil then
                    desc.Enabled = efeitosAvatarOcultos[desc]
                    efeitosAvatarOcultos[desc] = nil
                end
            end
        end
    end

    if not ocultar then
        for fx, estadoOrig in pairs(efeitosAvatarOcultos) do
            if fx and fx.Parent then
                fx.Enabled = estadoOrig
            end
        end
        table.clear(efeitosAvatarOcultos)
    end

    -- Oculta/restaura localmente o modelo da cadeira ocupada para não cortar a borda inferior da tela
    if cadeiraOcultaAtual and cadeiraOcultaAtual.Parent then
        for _, desc in ipairs(cadeiraOcultaAtual:GetDescendants()) do
            if desc:IsA("BasePart") or desc:IsA("Decal") then
                desc.LocalTransparencyModifier = 0
            end
        end
    end
    cadeiraOcultaAtual = nil

    if ocultar and pastaMesaAtual and nomeAssentoAtual then
        local pastaCadeiras = pastaMesaAtual:FindFirstChild("Cadeiras")
        local caixaCadeira = pastaCadeiras and pastaCadeiras:FindFirstChild(nomeAssentoAtual)
        if caixaCadeira then
            cadeiraOcultaAtual = caixaCadeira
            for _, desc in ipairs(caixaCadeira:GetDescendants()) do
                if desc:IsA("BasePart") or desc:IsA("Decal") then
                    desc.LocalTransparencyModifier = 1
                end
            end
        end
    end
end

local function obterPersonagemAlvo(nomeAlvo)
    if not nomeAlvo then return nil end

    local jogador = Players:FindFirstChild(nomeAlvo)
    if jogador and jogador.Character then
        return jogador.Character
    end

    if pastaMesaAtual then
        local pastaCadeiras = pastaMesaAtual:FindFirstChild("Cadeiras")
        if pastaCadeiras then
            for _, caixaAssento in ipairs(pastaCadeiras:GetChildren()) do
                local botModel = caixaAssento:FindFirstChild(nomeAlvo)
                if botModel then
                    return botModel
                end
            end
        end
    end

    return nil
end

local function obterDirecaoAssento(tampoMesa)
    if pastaMesaAtual and nomeAssentoAtual then
        local pastaCadeiras = pastaMesaAtual:FindFirstChild("Cadeiras")
        local caixa = pastaCadeiras and pastaCadeiras:FindFirstChild(nomeAssentoAtual)
        local assento = caixa and (caixa:FindFirstChildWhichIsA("Seat") or caixa:FindFirstChildWhichIsA("BasePart"))
        if assento then
            local delta = Vector3.new(
                assento.Position.X - tampoMesa.Position.X,
                0,
                assento.Position.Z - tampoMesa.Position.Z
            )
            if delta.Magnitude > 0.05 then
                return delta.Unit
            end
            local lookFlat = Vector3.new(-assento.CFrame.LookVector.X, 0, -assento.CFrame.LookVector.Z)
            if lookFlat.Magnitude > 0.05 then
                return lookFlat.Unit
            end
        end
    end
    return Vector3.new(1, 0, 0)
end

local function obterTopoSuperficieY(tampoMesa)
    if tampoMesa:IsA("Part") and tampoMesa.Shape == Enum.PartType.Cylinder and math.abs(tampoMesa.CFrame.RightVector.Y) > 0.9 then
        return tampoMesa.Position.Y + (tampoMesa.Size.X * 0.5)
    end
    return tampoMesa.Position.Y + (tampoMesa.Size.Y * 0.5)
end

local function aplicarAntiOclusao(origemFoco, posDesejada, alvoExtraIgnorar)
    local delta = posDesejada - origemFoco
    local dist = delta.Magnitude
    if dist <= 0.5 then return posDesejada end

    local ignorar = {}
    local plr = Players.LocalPlayer
    if plr and plr.Character then table.insert(ignorar, plr.Character) end
    if cadeiraOcultaAtual then table.insert(ignorar, cadeiraOcultaAtual) end
    if pastaMesaAtual then
        local cartas = pastaMesaAtual:FindFirstChild("CartasNaMesa")
        if cartas then table.insert(ignorar, cartas) end
        local cadeiras = pastaMesaAtual:FindFirstChild("Cadeiras")
        if cadeiras and nomeAssentoAtual then
            local c = cadeiras:FindFirstChild(nomeAssentoAtual)
            if c then table.insert(ignorar, c) end
        end
    end
    if alvoExtraIgnorar then table.insert(ignorar, alvoExtraIgnorar) end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignorar
    params.IgnoreWater = true

    local hit = workspace:Spherecast(origemFoco, 0.42, delta, params)
    if hit and hit.Distance > 0.8 then
        local recuoSeguro = math.max(hit.Distance - 0.35, 0.8)
        return origemFoco + (delta.Unit * recuoSeguro)
    end
    return posDesejada
end

local function calcularCFrameMesa()
    if not pastaMesaAtual then return nil end
    local modeloMesa = pastaMesaAtual:FindFirstChild("Mesa")
    local tampoMesa = modeloMesa and modeloMesa:FindFirstChild("Topo")
    if not tampoMesa then return nil end

    local cam = obterCamera()
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local aspect = (vp.X > 10 and vp.Y > 10) and (vp.X / vp.Y) or 1.77
    -- Afasta suavemente em telas estreitas/verticais (mobile portrait) para manter os 3 oponentes visíveis
    local escalaAspecto = math.clamp(1.42 / math.max(aspect, 0.52), 1.0, 1.68)

    local dirParaCadeira = obterDirecaoAssento(tampoMesa)
    local topoSuperficieY = obterTopoSuperficieY(tampoMesa)
    local centroTopo = Vector3.new(tampoMesa.Position.X, topoSuperficieY, tampoMesa.Position.Z)

    local distHorizontal = 5.45 * escalaAspecto
    local altura = 3.95 * (1 + (escalaAspecto - 1) * 0.45)

    local camPosDesejada = centroTopo + (dirParaCadeira * distHorizontal) + Vector3.new(0, altura, 0)
    local lookTarget = centroTopo - (dirParaCadeira * 0.65) + Vector3.new(0, -0.25, 0)
    local camPosSegura = aplicarAntiOclusao(centroTopo + Vector3.new(0, 0.6, 0), camPosDesejada)

    return CFrame.lookAt(camPosSegura, lookTarget)
end

local function aplicarCFrameMesa(duracao)
    local cam = obterCamera()
    if not cam then return end
    local cframeAlvo = calcularCFrameMesa()
    if not cframeAlvo then return end

    cancelarTween()
    cam.CameraType = Enum.CameraType.Scriptable
    definirVisibilidadeAvatarLocal(true)

    if duracao and duracao > 0 then
        tweenAtual = TweenService:Create(
            cam,
            TweenInfo.new(duracao, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
            { CFrame = cframeAlvo }
        )
        tweenAtual:Play()
    else
        cam.CFrame = cframeAlvo
    end
end

local function restaurarCameraCustom(cam)
    if not cam then return end
    local plr = Players.LocalPlayer
    local char = plr and plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    cam.CameraType = Enum.CameraType.Custom
    if hum then
        cam.CameraSubject = hum
    end
end

local function vincularViewportNaCameraAtual()
    if connViewport then
        connViewport:Disconnect()
        connViewport = nil
    end
    local cam = obterCamera()
    if not cam then return end

    connViewport = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
        if modoMesaAtivo and not modoCameraLivre and not emTensao then
            aplicarCFrameMesa(0)
        end
    end)
end

local function garantirListenerViewport()
    if not connViewport then
        vincularViewportNaCameraAtual()
    end
    if not connCameraChanged then
        connCameraChanged = workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
            vincularViewportNaCameraAtual()
            if modoMesaAtivo and not modoCameraLivre and not emTensao then
                aplicarCFrameMesa(0)
            end
        end)
    end
    if not connCharacterAdded then
        local plr = Players.LocalPlayer
        if plr then
            local function ligarMorte(char)
                if connHumanoidDied then
                    connHumanoidDied:Disconnect()
                    connHumanoidDied = nil
                end
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if hum then
                    connHumanoidDied = hum.Died:Connect(function()
                        if modoMesaAtivo or emTensao then
                            CameraManager.DesativarModoMesa()
                        end
                    end)
                end
            end
            if plr.Character then ligarMorte(plr.Character) end
            connCharacterAdded = plr.CharacterAdded:Connect(function(novoChar)
                definirVisibilidadeAvatarLocal(false)
                ligarMorte(novoChar)
                if not modoMesaAtivo then
                    restaurarCameraCustom(obterCamera())
                end
            end)
        end
    end
end

--[[
    Registra a mesa atual para enquadramento e efeitos de tensão.
]]
function CameraManager.DefinirMesaAtual(modeloMesa, nomeAssento)
    pastaMesaAtual = modeloMesa
    if nomeAssento ~= nil then
        nomeAssentoAtual = nomeAssento
    end
    if not modeloMesa then
        CameraManager.DesativarModoMesa()
    end
end

function CameraManager.DefinirMeuAssento(nomeAssento)
    nomeAssentoAtual = nomeAssento
    if modoMesaAtivo and not modoCameraLivre and not emTensao then
        aplicarCFrameMesa(0.6)
    end
end

--[[
    Ativa a câmera tabletop elevada olhando para Mesa.Topo e os 3 oponentes.
]]
function CameraManager.AtivarModoMesa(modeloMesa, nomeAssento)
    if modeloMesa then pastaMesaAtual = modeloMesa end
    if nomeAssento then nomeAssentoAtual = nomeAssento end
    if not pastaMesaAtual or not nomeAssentoAtual then return end

    modoEspectador = false
    mesaEspectador = nil
    modoMesaAtivo = true
    modoCameraLivre = false
    emTensao = false
    garantirListenerViewport()
    aplicarCFrameMesa(0.75)
    notificarListeners()
end

function CameraManager.AtivarModoEspectador(modeloMesa)
    if not modeloMesa or modoMesaAtivo then return false end
    local mesaSub = modeloMesa:FindFirstChild("Mesa")
    local tampo = mesaSub and mesaSub:FindFirstChild("Topo")
    if not tampo or not tampo:IsA("BasePart") then return false end

    local cam = obterCamera()
    if not cam then return false end

    modoEspectador = true
    mesaEspectador = modeloMesa
    emTensao = false
    garantirListenerViewport()
    cancelarTween()
    definirVisibilidadeAvatarLocal(false)

    local topoY = obterTopoSuperficieY(tampo)
    local centroTopo = Vector3.new(tampo.Position.X, topoY, tampo.Position.Z)
    local camPosDesejada = centroTopo + Vector3.new(6.8, 6.4, 6.8)
    local camPosSegura = aplicarAntiOclusao(centroTopo + Vector3.new(0, 0.8, 0), camPosDesejada)

    cam.CameraType = Enum.CameraType.Scriptable
    tweenAtual = TweenService:Create(cam, TweenInfo.new(0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
        CFrame = CFrame.lookAt(camPosSegura, centroTopo),
    })
    tweenAtual:Play()
    notificarListeners()
    return true
end

function CameraManager.DesativarModoEspectador()
    if not modoEspectador then return end
    modoEspectador = false
    mesaEspectador = nil
    if not modoMesaAtivo then
        cancelarTween()
        definirVisibilidadeAvatarLocal(false)
        restaurarCameraCustom(obterCamera())
    end
    notificarListeners()
end

function CameraManager.EstaEspectando()
    return modoEspectador
end

function CameraManager.FocarMesaSeAtivo()
    if modoMesaAtivo and not modoCameraLivre and not emTensao then
        aplicarCFrameMesa(0.55)
    end
end

function CameraManager.DesativarModoMesa()
    modoMesaAtivo = false
    modoCameraLivre = false
    emTensao = false
    nomeAssentoAtual = nil
    shakeToken += 1
    cancelarTween()
    definirVisibilidadeAvatarLocal(false)

    restaurarCameraCustom(obterCamera())
    notificarListeners()
end

--[[
    Alterna entre câmera focada na mesa e câmera livre (Custom) enquanto sentado.
]]
function CameraManager.AlternarCameraLivre()
    if not modoMesaAtivo then return false end
    modoCameraLivre = not modoCameraLivre

    if modoCameraLivre then
        cancelarTween()
        definirVisibilidadeAvatarLocal(false)
        restaurarCameraCustom(obterCamera())
    else
        if not emTensao then
            aplicarCFrameMesa(0.6)
        end
    end

    notificarListeners()
    return modoCameraLivre
end

function CameraManager.EstaCameraLivre()
    return modoCameraLivre
end

function CameraManager.AoMudarModoCamera(callback)
    table.insert(listenersModo, callback)
end

function CameraManager.AplicarTensao(nomeAlvo)
    local personagem = obterPersonagemAlvo(nomeAlvo)
    if not personagem then return end

    local head = personagem:FindFirstChild("Head")
    if not head then return end

    local cam = obterCamera()
    if not cam then return end

    emTensao = true
    definirVisibilidadeAvatarLocal(false)
    cancelarTween()
    cam.CameraType = Enum.CameraType.Scriptable
    local posDesejada = head.Position + (head.CFrame.LookVector * 5) + Vector3.new(0, 1, 0)
    local posSegura = aplicarAntiOclusao(head.Position, posDesejada, personagem)

    tweenAtual = TweenService:Create(cam, TweenInfo.new(1, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
        CFrame = CFrame.lookAt(posSegura, head.Position)
    })
    tweenAtual:Play()
end

function CameraManager.Tremer(intensidade, duracao)
    if modoCameraLivre or emTensao then return end
    local cam = obterCamera()
    if not cam or cam.CameraType ~= Enum.CameraType.Scriptable then return end

    shakeToken += 1
    local meuToken = shakeToken
    local cfBase = calcularCFrameMesa() or cam.CFrame
    local amp = math.clamp(tonumber(intensidade) or 0.14, 0.02, 0.35)
    local dur = math.clamp(tonumber(duracao) or 0.2, 0.05, 0.6)

    task.spawn(function()
        local inicio = os.clock()
        while shakeToken == meuToken and modoMesaAtivo and not modoCameraLivre and not emTensao do
            local elapsed = os.clock() - inicio
            if elapsed >= dur then break end
            local fator = 1 - (elapsed / dur)
            local ox = (math.random() * 2 - 1) * amp * fator
            local oy = (math.random() * 2 - 1) * amp * fator
            cam.CFrame = cfBase * CFrame.new(ox, oy, 0)
            task.wait()
        end
        if shakeToken == meuToken and modoMesaAtivo and not modoCameraLivre and not emTensao then
            cam.CFrame = calcularCFrameMesa() or cfBase
        end
    end)
end

function CameraManager.Resetar()
    emTensao = false
    shakeToken += 1
    if modoMesaAtivo and not modoCameraLivre then
        aplicarCFrameMesa(0.65)
    else
        cancelarTween()
        definirVisibilidadeAvatarLocal(false)
        restaurarCameraCustom(obterCamera())
    end
end

return CameraManager
