--[[
    GuideAvatar.luau
    Renderiza a personagem guia da barraca do tutorial (Workspace.Tutorial.copinhodecocacola)
    em um ViewportFrame 3D estilizado (com fallback de thumbnail caso o modelo ainda não tenha feito streaming).
    Estilo pontudo, claro e handmade (sem UICorner).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UITheme = require(script.Parent:WaitForChild("UITheme"))

local GuideAvatar = {}

local C = UITheme.Colors
local F = UITheme.Fonts

local thumbnailFallbackCache = nil
local buscandoThumbnail = false

local function obterThumbnailFallbackAsync()
    if thumbnailFallbackCache then
        return thumbnailFallbackCache
    end
    if buscandoThumbnail then
        local inicio = os.clock()
        while buscandoThumbnail and (os.clock() - inicio) < 4 do
            task.wait(0.1)
        end
        return thumbnailFallbackCache
    end

    buscandoThumbnail = true
    local ok, thumb = pcall(function()
        local userId = Players:GetUserIdFromNameAsync("copinhodecocacola")
        local url, ready = Players:GetUserThumbnailAsync(
            userId,
            Enum.ThumbnailType.AvatarBust,
            Enum.ThumbnailSize.Size180x180
        )
        if ready and url and url ~= "" then
            return url
        end
        return nil
    end)
    buscandoThumbnail = false

    if ok and thumb then
        thumbnailFallbackCache = thumb
    end
    return thumbnailFallbackCache
end

local function localizarModeloGuiaPronto()
    local pastaTutorial = workspace:FindFirstChild("Tutorial") or workspace:WaitForChild("Tutorial", 12)
    if not pastaTutorial then return nil end

    local modelo = pastaTutorial:FindFirstChild("copinhodecocacola")
        or pastaTutorial:WaitForChild("copinhodecocacola", 12)
    if not modelo then return nil end

    -- Aguarda as partes essenciais replicarem (StreamingEnabled / carregamento inicial)
    local head = modelo:FindFirstChild("Head") or modelo:WaitForChild("Head", 12)
    if not head then return nil end
    local _ = modelo:FindFirstChild("UpperTorso") or modelo:WaitForChild("UpperTorso", 6)

    -- Pequena folga para acessórios (chapéu, cabelo, Zzz) e roupas terminarem de replicar
    task.wait(0.3)
    if not modelo.Parent then return nil end
    return modelo
end

local function clonarModeloComSeguranca(modeloOriginal)
    local restaurar = {}
    if not modeloOriginal.Archivable then
        restaurar[modeloOriginal] = false
        modeloOriginal.Archivable = true
    end
    for _, desc in ipairs(modeloOriginal:GetDescendants()) do
        if not desc.Archivable then
            restaurar[desc] = false
            desc.Archivable = true
        end
    end

    local ok, clone = pcall(function()
        return modeloOriginal:Clone()
    end)

    for inst, valorOriginal in pairs(restaurar) do
        if inst and inst.Parent then
            inst.Archivable = valorOriginal
        end
    end

    if ok then
        return clone
    end
    return nil
end

local function limparCloneParaViewport(modeloClone)
    for _, desc in ipairs(modeloClone:GetDescendants()) do
        if desc:IsA("ProximityPrompt")
            or desc:IsA("BaseScript")
            or desc:IsA("Sound")
            or desc:IsA("BillboardGui")
            or desc:IsA("SurfaceGui") then
            desc:Destroy()
        elseif desc:IsA("BasePart") then
            desc.CanCollide = false
            desc.CanTouch = false
            desc.CanQuery = false
            desc.CastShadow = false
        end
    end

    local hum = modeloClone:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
        hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
    end

    local hrp = modeloClone:FindFirstChild("HumanoidRootPart")
    if hrp and hrp:IsA("BasePart") then
        hrp.Anchored = true
    end
end

--[[
    Cria um retrato 3D pontudo e claro da guia copinhodecocacola dentro de `pai`.
    @param pai Instance: GuiObject pai.
    @param opcoes table?: { Name, Size, Position, AnchorPoint, ZIndex, MostrarTag }
    @return table: controlador { Container, Viewport, PulsarFala(), Destruir() }
]]
function GuideAvatar.CriarRetrato(pai, opcoes)
    local cfg = opcoes or {}
    local zBase = cfg.ZIndex or 90

    local container = Instance.new("Frame")
    container.Name = cfg.Name or "RetratoGuiaTutorial"
    container.Size = cfg.Size or UDim2.new(0, 96, 0, 108)
    container.Position = cfg.Position or UDim2.new(0, 0, 0, 0)
    container.AnchorPoint = cfg.AnchorPoint or Vector2.new(0, 0)
    container.BackgroundColor3 = C.BlueSoft
    container.BackgroundTransparency = 0.08
    container.BorderSizePixel = 0
    container.ClipsDescendants = true
    container.ZIndex = zBase
    container.Parent = pai

    local gradFundo = Instance.new("UIGradient", container)
    gradFundo.Rotation = 90
    gradFundo.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(192, 230, 255)),
        ColorSequenceKeypoint.new(0.65, Color3.fromRGB(238, 246, 252)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(252, 244, 218)),
    })

    UITheme.AddBorder(container, 2.5, C.Border, 0)

    -- Imagem de fallback (exibida apenas enquanto/se o modelo 3D não estiver pronto)
    local fallbackImg = Instance.new("ImageLabel")
    fallbackImg.Name = "FallbackThumb"
    fallbackImg.Size = UDim2.new(1, 0, 1, 0)
    fallbackImg.BackgroundTransparency = 1
    fallbackImg.ScaleType = Enum.ScaleType.Crop
    fallbackImg.ImageTransparency = 0
    fallbackImg.Visible = false
    fallbackImg.ZIndex = zBase + 1
    fallbackImg.Parent = container

    -- ViewportFrame 3D com WorldModel (obrigatório para Shirt/Pants/Accessories R15)
    local viewport = Instance.new("ViewportFrame")
    viewport.Name = "ViewportGuia"
    viewport.Size = UDim2.new(1, 0, 1, 0)
    viewport.Position = UDim2.new(0, 0, 0, 0)
    viewport.BackgroundTransparency = 1
    viewport.Ambient = Color3.fromRGB(235, 235, 240)
    viewport.LightColor = Color3.fromRGB(255, 252, 242)
    viewport.LightDirection = Vector3.new(-0.8, -1, -1.2)
    viewport.ZIndex = zBase + 2
    viewport.Parent = container

    local worldModel = Instance.new("WorldModel")
    worldModel.Parent = viewport

    local camera = Instance.new("Camera")
    camera.FieldOfView = cfg.FieldOfView or 36
    camera.Parent = viewport
    viewport.CurrentCamera = camera

    if cfg.MostrarTag then
        local tag = Instance.new("TextLabel")
        tag.Name = "TagGuia"
        tag.Size = UDim2.new(1, 0, 0, 20)
        tag.Position = UDim2.new(0, 0, 1, 0)
        tag.AnchorPoint = Vector2.new(0, 1)
        tag.BackgroundColor3 = C.Gold
        tag.BackgroundTransparency = 0.04
        tag.BorderSizePixel = 0
        tag.Text = "GUIA"
        tag.TextColor3 = C.Ink
        tag.Font = F.Title
        tag.TextSize = 11
        tag.ZIndex = zBase + 4
        tag.Parent = container

        local divTag = Instance.new("Frame")
        divTag.Size = UDim2.new(1, 0, 0, 2)
        divTag.Position = UDim2.new(0, 0, 0, 0)
        divTag.BackgroundColor3 = C.Border
        divTag.BorderSizePixel = 0
        divTag.ZIndex = zBase + 5
        divTag.Parent = tag
    end

    local destruido = false
    local ativo = false
    local modelo3DCarregado = false
    local tentandoCarregar = false
    local connRender = nil
    local connVisivel = nil
    local baseHeadPos = nil
    local baseLookVec = nil
    local baseRightVec = nil
    local pulsoFalaAte = 0
    local tempoAcumulado = 0
    local atualizarCameraFn = nil

    local function pausarLoopRender()
        if connRender then
            connRender:Disconnect()
            connRender = nil
        end
    end

    local function iniciarLoopRender()
        if destruido or not ativo or not modelo3DCarregado or not atualizarCameraFn then return end
        if connRender then return end
        connRender = RunService.PreRender:Connect(function(dt)
            if destruido or not viewport.Parent then
                pausarLoopRender()
                return
            end
            if not ativo or not viewport.Visible or not container.Visible then
                pausarLoopRender()
                return
            end
            tempoAcumulado += dt
            atualizarCameraFn(tempoAcumulado)
        end)
    end

    local function desconectar()
        destruido = true
        ativo = false
        pausarLoopRender()
        if connVisivel then
            connVisivel:Disconnect()
            connVisivel = nil
        end
    end

    container.AncestryChanged:Connect(function(_, novoPai)
        if not novoPai then
            desconectar()
        end
    end)

    local function tentarCarregarModelo3D()
        if destruido or modelo3DCarregado or tentandoCarregar then return end
        tentandoCarregar = true

        task.spawn(function()
            local modeloOriginal = localizarModeloGuiaPronto()
            if destruido or not modeloOriginal or not worldModel.Parent then
                tentandoCarregar = false
                return
            end

            local clone = clonarModeloComSeguranca(modeloOriginal)
            if destruido or not clone then
                tentandoCarregar = false
                return
            end

            limparCloneParaViewport(clone)
            worldModel:ClearAllChildren()
            clone.Parent = worldModel

            local head = clone:FindFirstChild("Head") or clone.PrimaryPart or clone:FindFirstChildWhichIsA("BasePart")
            if not head then
                clone:Destroy()
                tentandoCarregar = false
                return
            end

            modelo3DCarregado = true
            tentandoCarregar = false
            baseHeadPos = head.Position
            baseLookVec = head.CFrame.LookVector
            baseRightVec = head.CFrame.RightVector
            fallbackImg.Visible = false

            local dist = cfg.DistanciaCamera or 3.85
            local offsetY = cfg.OffsetAltura or 0.18
            local lookOffsetY = cfg.LookOffsetY or 0.04

            local function atualizarCamera(t)
                local falando = (os.clock() < pulsoFalaAte)
                local amp = falando and 0.08 or 0.03
                local freq = falando and 9.5 or 1.8
                local bobY = math.sin(t * freq) * amp
                local swayX = math.cos(t * 1.1) * 0.08

                local camPos = baseHeadPos
                    + (baseLookVec * dist)
                    + (baseRightVec * (0.18 + swayX))
                    + Vector3.new(0, offsetY + bobY, 0)
                local targetPos = baseHeadPos + Vector3.new(0, lookOffsetY + (bobY * 0.35), 0)
                camera.CFrame = CFrame.lookAt(camPos, targetPos)
            end

            atualizarCameraFn = atualizarCamera
            atualizarCamera(0)
            iniciarLoopRender()
        end)
    end

    -- Carrega fallback rápido apenas enquanto o modelo 3D da barraca ainda não replicou
    task.spawn(function()
        local thumb = obterThumbnailFallbackAsync()
        if not destruido and thumb and not modelo3DCarregado and fallbackImg.Parent then
            fallbackImg.Image = thumb
            fallbackImg.Visible = true
        end
    end)

    -- Carrega o modelo 3D apenas quando ativado ou visível (evita 4 loops RenderStepped em 60 FPS no boot)
    connVisivel = container:GetPropertyChangedSignal("Visible"):Connect(function()
        if container.Visible and ativo then
            if not modelo3DCarregado then
                tentarCarregarModelo3D()
            else
                iniciarLoopRender()
            end
        elseif not container.Visible then
            pausarLoopRender()
        end
    end)

    local controlador = {
        Container = container,
        Viewport = viewport,
    }

    function controlador:DefinirAtivo(novoAtivo)
        if destruido then return end
        ativo = (novoAtivo == true)
        if ativo then
            if not modelo3DCarregado then
                tentarCarregarModelo3D()
            else
                iniciarLoopRender()
            end
        else
            pausarLoopRender()
        end
    end

    function controlador:PulsarFala()
        if destruido or not container.Parent then return end
        controlador:DefinirAtivo(true)
        pulsoFalaAte = os.clock() + 0.65
        local scale = container:FindFirstChildOfClass("UIScale")
        if not scale then
            scale = Instance.new("UIScale")
            scale.Parent = container
        end
        scale.Scale = 1.06
        TweenService:Create(scale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Scale = 1.0,
        }):Play()
    end

    function controlador:Destruir()
        desconectar()
        if container and container.Parent then
            container:Destroy()
        end
    end

    return controlador
end

return GuideAvatar
