local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CardSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CardSettings"))
local UITheme = require(script.Parent:WaitForChild("UITheme"))
local SoundManager = require(script.Parent:WaitForChild("SoundManager"))

local HandUI = {}

local C = UITheme.Colors
local F = UITheme.Fonts

local painelMao
local eMinhaVez = false
local numeroQuedaAtual = 1
local trucoPendente = false
local dadosJogador = { SkinEquipada = "Padrao" }
local valorViraAtual = nil
local filtroClique = nil -- function(card) -> boolean (usado no tutorial interativo)

local cartasAtivas = {} -- lista ordenada de { wrapper, btn, card, baseZ, seloFrame, seloLbl, strokeManilha, tweenPulso }
local connViewport = nil
local cartaPendenteId = nil
local tokenEnvioPendente = 0

-- Callbacks injetados (D)
local onJogarCarta    -- function(cardId, escondida)
local onPedirOpcoes   -- function(btnImg, card, container, callbackJogar)
local onOcultarOpcoes -- function()

local TWEEN_LEQUE = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_PULSO_MANILHA = TweenInfo.new(0.85, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local COR_OURO_MANILHA = C.Gold

local function atualizarZIndexEntrada(item, zBase)
    if item.wrapper then item.wrapper.ZIndex = zBase end
    if item.btn then item.btn.ZIndex = zBase end
    if item.seloFrame then item.seloFrame.ZIndex = zBase + 2 end
    if item.seloLbl then item.seloLbl.ZIndex = zBase + 3 end
end

local function limparDestaqueManilha(item)
    if item.tweenPulso then
        item.tweenPulso:Cancel()
        item.tweenPulso = nil
    end
    if item.tweenHover then
        item.tweenHover:Cancel()
        item.tweenHover = nil
    end
    if item.strokeManilha then
        item.strokeManilha:Destroy()
        item.strokeManilha = nil
    end
    if item.seloFrame then
        item.seloFrame:Destroy()
        item.seloFrame = nil
        item.seloLbl = nil
    end
end

local function aplicarDestaqueManilha(item)
    limparDestaqueManilha(item)
    if not item.btn or not item.btn.Parent or not item.card then return end

    local infoManilha = nil
    if valorViraAtual then
        infoManilha = CardSettings.ObterInfoManilha(item.card.Value, item.card.Suit, valorViraAtual)
    elseif item.card.ManilhaStrength and item.card.ManilhaStrength > 0 then
        infoManilha = CardSettings.ManilhaInfoPorNaipe[item.card.Suit]
    end

    if not infoManilha then return end

    -- Borda dourada pontuda pulsante
    local stroke = Instance.new("UIStroke")
    stroke.Name = "BordaManilha"
    stroke.Color = COR_OURO_MANILHA
    stroke.Thickness = 3.2
    stroke.Transparency = 0
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.LineJoinMode = Enum.LineJoinMode.Miter
    stroke.Parent = item.btn

    local tweenPulso = TweenService:Create(stroke, TWEEN_PULSO_MANILHA, {
        Thickness = 4.6,
        Transparency = 0.2,
    })
    tweenPulso:Play()

    -- Selo retangular pontudo no topo-centro da carta (ZAP, COPAS, ESPADAS, OUROS — sem emojis)
    local selo = Instance.new("Frame")
    selo.Name = "SeloManilha"
    selo.AnchorPoint = Vector2.new(0.5, 0.5)
    selo.Position = UDim2.new(0.5, 0, 0, -4)
    selo.Size = UDim2.new(0.92, 0, 0.17, 0)
    selo.BackgroundColor3 = infoManilha.CorFundo or C.Gold
    selo.BackgroundTransparency = 0.04
    selo.BorderSizePixel = 0
    selo.ZIndex = (item.btn.ZIndex or 1) + 2
    selo.Parent = item.btn

    local seloSizeCons = Instance.new("UISizeConstraint", selo)
    seloSizeCons.MinSize = Vector2.new(54, 18)
    seloSizeCons.MaxSize = Vector2.new(172, 32)

    UITheme.AddBorder(selo, 2, C.Border, 0)

    local padSelo = Instance.new("UIPadding", selo)
    padSelo.PaddingLeft = UDim.new(0, 4)
    padSelo.PaddingRight = UDim.new(0, 4)
    padSelo.PaddingTop = UDim.new(0, 1)
    padSelo.PaddingBottom = UDim.new(0, 1)

    local lblSelo = Instance.new("TextLabel")
    lblSelo.Name = "TextoSelo"
    lblSelo.Size = UDim2.new(1, 0, 1, 0)
    lblSelo.BackgroundTransparency = 1
    lblSelo.Text = infoManilha.Selo
    lblSelo.TextColor3 = infoManilha.CorTexto
    lblSelo.Font = F.Title
    lblSelo.TextScaled = true
    lblSelo.ZIndex = (item.btn.ZIndex or 1) + 3
    lblSelo.Parent = selo

    local isLightText = (infoManilha.CorTexto.R + infoManilha.CorTexto.G + infoManilha.CorTexto.B) > 2.2
    lblSelo.TextStrokeColor3 = C.Border
    lblSelo.TextStrokeTransparency = isLightText and 0.2 or 1

    local limTexto = Instance.new("UITextSizeConstraint", lblSelo)
    limTexto.MaxTextSize = 16
    limTexto.MinTextSize = 8

    item.strokeManilha = stroke
    item.tweenPulso = tweenPulso
    item.seloFrame = selo
    item.seloLbl = lblSelo
end

local function calcularDimensoesCarta()
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local alturaAlvo = math.clamp(vp.Y * 0.23, 96, 260)
    local larguraMax = math.clamp((vp.X * 0.54) / 2.65, 62, 185)
    local largura = math.max(44, math.min(math.round(alturaAlvo * 0.699), math.round(larguraMax)))
    local altura = math.max(44, math.round(largura / 0.699))
    return largura, altura, vp
end

local function calcularParametrosLeque(total, largura)
    local stepX = largura * 0.88
    if total == 3 then
        return { -stepX, 0, stepX }, { 8, 0, 8 }, { -6, 0, 6 }
    elseif total == 2 then
        return { -stepX * 0.52, stepX * 0.52 }, { 2, 2 }, { -3.5, 3.5 }
    elseif total == 1 then
        return { 0 }, { 0 }, { 0 }
    end

    -- Fallback genérico caso haja quantidade diferente de cartas
    local xs, ys, rots = {}, {}, {}
    local centro = (total + 1) / 2
    for i = 1, total do
        local offset = i - centro
        xs[i] = offset * stepX
        ys[i] = math.abs(offset) * 5
        rots[i] = offset * 5
    end
    return xs, ys, rots
end

local function limparEntradasInvalidas()
    for i = #cartasAtivas, 1, -1 do
        local item = cartasAtivas[i]
        if not item.wrapper or not item.wrapper.Parent then
            table.remove(cartasAtivas, i)
        end
    end
end

local function reorganizarLeque(instantaneo)
    if not painelMao then return end
    limparEntradasInvalidas()

    local largura, altura = calcularDimensoesCarta()
    painelMao.Size = UDim2.new(0.75, 0, 0, altura + 24)

    local total = #cartasAtivas
    if total == 0 then return end

    local xs, ys, rots = calcularParametrosLeque(total, largura)
    for i, item in ipairs(cartasAtivas) do
        item.baseZ = i
        atualizarZIndexEntrada(item, i)

        local tamanhoAlvo = UDim2.new(0, largura, 0, altura)
        local posAlvo = UDim2.new(0.5, xs[i], 1, ys[i])
        local rotAlvo = rots[i]

        if instantaneo then
            item.wrapper.Size = tamanhoAlvo
            item.wrapper.Position = posAlvo
            item.wrapper.Rotation = rotAlvo
        else
            TweenService:Create(item.wrapper, TWEEN_LEQUE, {
                Size = tamanhoAlvo,
                Position = posAlvo,
                Rotation = rotAlvo,
            }):Play()
        end
    end
end

function HandUI.Inicializar(pai, callbacks)
    onJogarCarta    = callbacks.onJogarCarta
    onPedirOpcoes   = callbacks.onPedirOpcoes
    onOcultarOpcoes = callbacks.onOcultarOpcoes

    painelMao = Instance.new("Frame")
    painelMao.Name = "HandFrame"
    painelMao.Size = UDim2.new(0.75, 0, 0, 180)
    painelMao.Position = UDim2.new(0.5, 0, 0.985, 0)
    painelMao.AnchorPoint = Vector2.new(0.5, 1)
    painelMao.BackgroundTransparency = 1
    painelMao.ClipsDescendants = false
    painelMao.Parent = pai

    if not connViewport and workspace.CurrentCamera then
        connViewport = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
            reorganizarLeque(true)
        end)
    end
end

function HandUI.DefinirEstado(minhaVez, numQueda, truco, dados)
    if minhaVez ~= nil then eMinhaVez = minhaVez end
    if numQueda ~= nil then numeroQuedaAtual = numQueda end
    if truco ~= nil then trucoPendente = truco end
    if dados then
        dadosJogador = dados
        local skin = dadosJogador.SkinEquipada or "Padrao"
        for _, item in ipairs(cartasAtivas) do
            if item.btn and item.btn.Parent and item.card then
                local oculta = (item.card.Oculta == true)
                CardSettings.AplicarSkinCarta(item.btn, item.card.Value, item.card.Suit, oculta, skin)
            end
        end
    end
end

function HandUI.AdicionarCarta(card)
    if not painelMao then return end

    local largura, altura = calcularDimensoesCarta()
    local wrapper = Instance.new("Frame")
    wrapper.Name = "CardWrapper"
    wrapper.ClipsDescendants = false
    wrapper.AnchorPoint = Vector2.new(0.5, 1)
    wrapper.Size = UDim2.new(0, largura, 0, altura)
    wrapper.Position = UDim2.new(0.5, 0, 1, 20)
    wrapper.BackgroundTransparency = 1
    wrapper.Parent = painelMao

    local btn = Instance.new("ImageButton")
    btn.Name = card.idUnico
    btn.Size = UDim2.new(1, 0, 1, 0)
    btn.Position = UDim2.new(0, 0, 0.35, 0)
    btn.BackgroundTransparency = 1
    btn.BorderSizePixel = 0
    local ehOculta = (card.Oculta == true)
    CardSettings.AplicarSkinCarta(btn, card.Value, card.Suit, ehOculta, dadosJogador.SkinEquipada or "Padrao")
    btn.Parent = wrapper

    local entrada = {
        wrapper = wrapper,
        btn = btn,
        card = card,
        baseZ = #cartasAtivas + 1,
        seloFrame = nil,
        seloLbl = nil,
        strokeManilha = nil,
        tweenPulso = nil,
        tweenHover = nil,
    }
    table.insert(cartasAtivas, entrada)
    if not ehOculta then
        aplicarDestaqueManilha(entrada)
    end

    SoundManager.Tocar("Draw")
    entrada.tweenHover = TweenService:Create(btn, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Position = UDim2.new(0, 0, 0, 0),
    })
    entrada.tweenHover:Play()

    wrapper.AncestryChanged:Connect(function(_, novoPai)
        if not novoPai then
            limparDestaqueManilha(entrada)
            for idx, item in ipairs(cartasAtivas) do
                if item == entrada then
                    table.remove(cartasAtivas, idx)
                    break
                end
            end
            task.defer(function()
                reorganizarLeque(false)
            end)
        end
    end)

    btn.MouseEnter:Connect(function()
        atualizarZIndexEntrada(entrada, 20)
        if entrada.tweenHover then entrada.tweenHover:Cancel() end
        entrada.tweenHover = TweenService:Create(btn, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Position = UDim2.new(0, 0, -0.18, 0),
        })
        entrada.tweenHover:Play()
    end)
    btn.MouseLeave:Connect(function()
        atualizarZIndexEntrada(entrada, entrada.baseZ)
        if entrada.tweenHover then entrada.tweenHover:Cancel() end
        entrada.tweenHover = TweenService:Create(btn, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Position = UDim2.new(0, 0, 0, 0),
        })
        entrada.tweenHover:Play()
    end)

    btn.Activated:Connect(function()
        if not eMinhaVez then return end
        if trucoPendente then return end
        if cartaPendenteId ~= nil then return end
        if filtroClique and not filtroClique(card) then return end

        if numeroQuedaAtual >= 2 and card.Oculta ~= true then
            atualizarZIndexEntrada(entrada, 25)
            if onPedirOpcoes then onPedirOpcoes(btn, card, wrapper, onJogarCarta) end
        else
            eMinhaVez = false
            HandUI.MarcarCartaPendente(card.idUnico)
            if onJogarCarta then onJogarCarta(card.idUnico, false) end
            if onOcultarOpcoes then onOcultarOpcoes() end
        end
    end)

    reorganizarLeque(false)
end

function HandUI.MarcarCartaPendente(cardId)
    cartaPendenteId = cardId
    tokenEnvioPendente += 1
    local meuToken = tokenEnvioPendente

    for _, item in ipairs(cartasAtivas) do
        if item.card and item.card.idUnico == cardId and item.btn and item.btn.Parent then
            item.btn.Active = false
            item.btn.ImageTransparency = 0.35
            break
        end
    end

    task.delay(3, function()
        if tokenEnvioPendente == meuToken and cartaPendenteId == cardId then
            HandUI.RestaurarCartaPendente()
        end
    end)
end

function HandUI.ConfirmarCartaJogada(cardId)
    tokenEnvioPendente += 1
    local alvoId = cardId or cartaPendenteId
    cartaPendenteId = nil
    if not alvoId then return end
    for i = #cartasAtivas, 1, -1 do
        local item = cartasAtivas[i]
        if item.card and item.card.idUnico == alvoId and item.wrapper and item.wrapper.Parent then
            item.wrapper:Destroy()
            return
        end
    end
end

function HandUI.ConfirmarPrimeiraCartaPendente()
    if not cartaPendenteId then return end
    HandUI.ConfirmarCartaJogada(cartaPendenteId)
end

function HandUI.RestaurarCartaPendente()
    tokenEnvioPendente += 1
    if not cartaPendenteId then return end
    local alvoId = cartaPendenteId
    cartaPendenteId = nil
    for _, item in ipairs(cartasAtivas) do
        if item.card and item.card.idUnico == alvoId and item.btn and item.btn.Parent then
            item.btn.Active = true
            item.btn.ImageTransparency = 0
            break
        end
    end
end

function HandUI.DefinirVira(vira)
    if type(vira) == "table" then
        valorViraAtual = vira.Value or vira.valor
    else
        valorViraAtual = vira
    end
    for _, item in ipairs(cartasAtivas) do
        if item.card and item.card.Oculta ~= true then
            aplicarDestaqueManilha(item)
        end
        atualizarZIndexEntrada(item, item.baseZ)
    end
end

function HandUI.DefinirFiltroClique(fn)
    filtroClique = fn
end

function HandUI.ObterElementoCarta(cardId)
    for _, item in ipairs(cartasAtivas) do
        if item.card and item.card.idUnico == cardId and item.btn and item.btn.Parent then
            return item.btn, item.wrapper
        end
    end
    return nil, nil
end

function HandUI.Limpar()
    tokenEnvioPendente += 1
    cartaPendenteId = nil
    for _, item in ipairs(cartasAtivas) do
        limparDestaqueManilha(item)
    end
    table.clear(cartasAtivas)
    if not painelMao then return end
    painelMao:ClearAllChildren()
end

return HandUI
