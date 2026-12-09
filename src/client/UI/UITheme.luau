--[[
    UITheme.luau
    Sistema de design centralizado do Truco Paulista.
    Estilo handmade Roblox moderno (inspirado em Grow a Garden / Steal an Egg):
    - Bordas pontudas (0px de arredondamento, UIStroke com LineJoinMode.Miter)
    - Cores claras, solares e meio transparentes integradas à praça
    - Tipografia expressiva (FredokaOne + Cartoon) com alto contraste
    - Zero emojis nos textos
]]

local TweenService = game:GetService("TweenService")

local UITheme = {}

-- ==========================================
-- PALETA DE CORES CLARA & HANDMADE
-- ==========================================
UITheme.Colors = {
    -- Superfícies claras e papel/creme
    Paper        = Color3.fromRGB(252, 248, 238),
    PaperSoft    = Color3.fromRGB(244, 238, 224),
    Card         = Color3.fromRGB(255, 254, 249),
    CardAlt      = Color3.fromRGB(247, 242, 230),
    HudBg        = Color3.fromRGB(254, 250, 241),
    InputBg      = Color3.fromRGB(255, 254, 250),

    -- Tintas e contornos escuros quentes (estilo feito à mão)
    Ink          = Color3.fromRGB(40, 34, 28),
    InkMuted     = Color3.fromRGB(98, 88, 76),
    Border       = Color3.fromRGB(42, 36, 30),
    BorderSoft   = Color3.fromRGB(168, 155, 136),
    White        = Color3.fromRGB(255, 255, 255),
    Shadow       = Color3.fromRGB(28, 24, 20),

    -- Acentos solares vibrantes
    Green        = Color3.fromRGB(76, 204, 96),
    GreenHover   = Color3.fromRGB(98, 220, 118),
    GreenLip     = Color3.fromRGB(42, 144, 58),
    GreenSoft    = Color3.fromRGB(224, 248, 228),

    Gold         = Color3.fromRGB(255, 204, 54),
    GoldHover    = Color3.fromRGB(255, 218, 88),
    GoldLip      = Color3.fromRGB(196, 138, 18),
    GoldSoft     = Color3.fromRGB(255, 246, 206),

    Red          = Color3.fromRGB(238, 78, 72),
    RedHover     = Color3.fromRGB(250, 102, 96),
    RedLip       = Color3.fromRGB(174, 42, 38),
    RedSoft      = Color3.fromRGB(254, 228, 226),

    Blue         = Color3.fromRGB(76, 178, 246),
    BlueHover    = Color3.fromRGB(102, 196, 255),
    BlueLip      = Color3.fromRGB(40, 124, 186),
    BlueSoft     = Color3.fromRGB(224, 242, 255),

    Purple       = Color3.fromRGB(158, 108, 226),
    PurpleHover  = Color3.fromRGB(178, 132, 240),
    PurpleLip    = Color3.fromRGB(112, 68, 172),

    Teal         = Color3.fromRGB(54, 198, 174),
    TealHover    = Color3.fromRGB(78, 214, 192),
    TealLip      = Color3.fromRGB(32, 144, 124),

    Neutral      = Color3.fromRGB(246, 240, 228),
    NeutralHover = Color3.fromRGB(255, 252, 244),
    NeutralLip   = Color3.fromRGB(196, 184, 164),

    Disabled     = Color3.fromRGB(208, 202, 192),
    DisabledLip  = Color3.fromRGB(162, 156, 146),
    DisabledText = Color3.fromRGB(118, 112, 104),

    -- Pódio / Medalhas
    RankGoldBg   = Color3.fromRGB(255, 244, 198),
    RankSilverBg = Color3.fromRGB(236, 242, 250),
    RankBronzeBg = Color3.fromRGB(250, 236, 220),
    RankSilver   = Color3.fromRGB(178, 192, 212),
    RankBronze   = Color3.fromRGB(214, 142, 82),
}

UITheme.Fonts = {
    Title   = Enum.Font.FredokaOne,
    Body    = Enum.Font.Cartoon,
    Compact = Enum.Font.BuilderSansBold,
}

UITheme.Transparency = {
    Modal = 0.14,
    Hud   = 0.22,
    Card  = 0.12,
    Bar   = 0.16,
}

local BUTTON_PALETTES = {
    green = {
        bg = UITheme.Colors.Green,
        hover = UITheme.Colors.GreenHover,
        lip = UITheme.Colors.GreenLip,
        text = UITheme.Colors.White,
        outlinedText = true,
    },
    gold = {
        bg = UITheme.Colors.Gold,
        hover = UITheme.Colors.GoldHover,
        lip = UITheme.Colors.GoldLip,
        text = UITheme.Colors.Ink,
        outlinedText = false,
    },
    red = {
        bg = UITheme.Colors.Red,
        hover = UITheme.Colors.RedHover,
        lip = UITheme.Colors.RedLip,
        text = UITheme.Colors.White,
        outlinedText = true,
    },
    blue = {
        bg = UITheme.Colors.Blue,
        hover = UITheme.Colors.BlueHover,
        lip = UITheme.Colors.BlueLip,
        text = UITheme.Colors.White,
        outlinedText = true,
    },
    purple = {
        bg = UITheme.Colors.Purple,
        hover = UITheme.Colors.PurpleHover,
        lip = UITheme.Colors.PurpleLip,
        text = UITheme.Colors.White,
        outlinedText = true,
    },
    teal = {
        bg = UITheme.Colors.Teal,
        hover = UITheme.Colors.TealHover,
        lip = UITheme.Colors.TealLip,
        text = UITheme.Colors.White,
        outlinedText = true,
    },
    neutral = {
        bg = UITheme.Colors.Neutral,
        hover = UITheme.Colors.NeutralHover,
        lip = UITheme.Colors.NeutralLip,
        text = UITheme.Colors.Ink,
        outlinedText = false,
    },
    disabled = {
        bg = UITheme.Colors.Disabled,
        hover = UITheme.Colors.Disabled,
        lip = UITheme.Colors.DisabledLip,
        text = UITheme.Colors.DisabledText,
        outlinedText = false,
    },
}

local TWEEN_FAST = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local tweensBotaoAtivos: { [Instance]: { Tween } } = setmetatable({}, { __mode = "k" }) :: any

local function tocarTweenBotao(alvo: Instance, props: { [string]: any }, info: TweenInfo?)
    local ativos = tweensBotaoAtivos[alvo]
    if ativos then
        for _, tw in ipairs(ativos) do
            tw:Cancel()
        end
        table.clear(ativos)
    else
        ativos = {}
        tweensBotaoAtivos[alvo] = ativos
    end
    local tw = TweenService:Create(alvo, info or TWEEN_FAST, props)
    table.insert(ativos, tw)
    tw:Play()
end

-- Remove qualquer UICorner acidental para garantir bordas pontudas (0px)
function UITheme.EnsureSharp(guiObject: GuiObject)
    guiObject.BorderSizePixel = 0
    for _, child in ipairs(guiObject:GetChildren()) do
        if child:IsA("UICorner") then
            child:Destroy()
        end
    end
end

-- Adiciona ou atualiza UIStroke com cantos pontudos (LineJoinMode.Miter)
function UITheme.AddBorder(
    guiObject: Instance,
    thickness: number?,
    color: Color3?,
    transparency: number?
): UIStroke
    local stroke = guiObject:FindFirstChild("ThemeBorder") :: UIStroke?
    if not stroke then
        stroke = Instance.new("UIStroke")
        stroke.Name = "ThemeBorder"
        stroke.Parent = guiObject
    end
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.LineJoinMode = Enum.LineJoinMode.Miter
    stroke.Thickness = thickness or 2.5
    stroke.Color = color or UITheme.Colors.Border
    stroke.Transparency = transparency or 0
    return stroke
end

-- Aplica contorno nítido em textos flutuantes ou títulos em destaque
function UITheme.AddTextOutline(
    textObject: TextLabel | TextButton,
    thickness: number?,
    color: Color3?,
    transparency: number?
): UIStroke
    local stroke = textObject:FindFirstChild("ThemeTextStroke") :: UIStroke?
    if not stroke then
        stroke = Instance.new("UIStroke")
        stroke.Name = "ThemeTextStroke"
        stroke.Parent = textObject
    end
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
    stroke.LineJoinMode = Enum.LineJoinMode.Miter
    stroke.Thickness = thickness or 2
    stroke.Color = color or UITheme.Colors.Border
    stroke.Transparency = transparency or 0
    return stroke
end

-- Estiliza painel modal ou container principal (claro, meio transparente, borda pontuda)
-- Seguro para uso em frames com UIListLayout / AutomaticSize (não cria Frames filhos).
function UITheme.ApplyPanel(frame: GuiObject, opts: {
    bg: Color3?,
    transparency: number?,
    borderThickness: number?,
    borderColor: Color3?,
    borderTransparency: number?,
    noGradient: boolean?,
}?): UIStroke
    local cfg = opts or {}
    UITheme.EnsureSharp(frame)
    frame.BackgroundColor3 = cfg.bg or UITheme.Colors.Paper
    frame.BackgroundTransparency = if cfg.transparency ~= nil then cfg.transparency else UITheme.Transparency.Modal

    if not cfg.noGradient then
        local grad = frame:FindFirstChild("ThemePaperGrad") :: UIGradient?
        if not grad then
            grad = Instance.new("UIGradient")
            grad.Name = "ThemePaperGrad"
            grad.Parent = frame
        end
        grad.Rotation = 90
        grad.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(240, 236, 228)),
        })
    end

    return UITheme.AddBorder(
        frame,
        cfg.borderThickness or 3,
        cfg.borderColor or UITheme.Colors.Border,
        cfg.borderTransparency or 0
    )
end

-- Estiliza cartão interno / linha de lista / sub-painel claro
function UITheme.ApplyCard(frame: GuiObject, opts: {
    bg: Color3?,
    transparency: number?,
    borderThickness: number?,
    borderColor: Color3?,
    borderTransparency: number?,
}?): UIStroke
    local cfg = opts or {}
    UITheme.EnsureSharp(frame)
    frame.BackgroundColor3 = cfg.bg or UITheme.Colors.Card
    frame.BackgroundTransparency = if cfg.transparency ~= nil then cfg.transparency else UITheme.Transparency.Card
    return UITheme.AddBorder(
        frame,
        cfg.borderThickness or 2,
        cfg.borderColor or UITheme.Colors.Border,
        cfg.borderTransparency or 0.12
    )
end

-- Estiliza elemento de HUD flutuante (mais arejado e meio transparente)
function UITheme.ApplyHud(frame: GuiObject, opts: {
    bg: Color3?,
    transparency: number?,
    borderThickness: number?,
    borderColor: Color3?,
}?): UIStroke
    local cfg = opts or {}
    UITheme.EnsureSharp(frame)
    frame.BackgroundColor3 = cfg.bg or UITheme.Colors.HudBg
    frame.BackgroundTransparency = if cfg.transparency ~= nil then cfg.transparency else UITheme.Transparency.Hud
    return UITheme.AddBorder(
        frame,
        cfg.borderThickness or 2.5,
        cfg.borderColor or UITheme.Colors.Border,
        0
    )
end

-- Aplica textura sutil de chanfro handmade (luz superior + base escura) em botões sem UIListLayout
local function aplicarChanfroBotao(btn: GuiObject, lipColor: Color3, zIndex: number)
    local topBar = btn:FindFirstChild("ThemeTopHighlight") :: Frame?
    if not topBar then
        topBar = Instance.new("Frame")
        topBar.Name = "ThemeTopHighlight"
        topBar.Active = false
        topBar.BorderSizePixel = 0
        topBar.Parent = btn
    end
    topBar.Size = UDim2.new(1, 0, 0, 2)
    topBar.Position = UDim2.new(0, 0, 0, 0)
    topBar.BackgroundColor3 = Color3.new(1, 1, 1)
    topBar.BackgroundTransparency = 0.55
    topBar.ZIndex = zIndex

    local bottomLip = btn:FindFirstChild("ThemeBottomLip") :: Frame?
    if not bottomLip then
        bottomLip = Instance.new("Frame")
        bottomLip.Name = "ThemeBottomLip"
        bottomLip.Active = false
        bottomLip.BorderSizePixel = 0
        bottomLip.Parent = btn
    end
    bottomLip.Size = UDim2.new(1, 0, 0, 4)
    bottomLip.Position = UDim2.new(0, 0, 1, 0)
    bottomLip.AnchorPoint = Vector2.new(0, 1)
    bottomLip.BackgroundColor3 = lipColor
    bottomLip.BackgroundTransparency = 0.15
    bottomLip.ZIndex = zIndex
end

-- Conecta micro-feedback tátil (hover e clique estilo jogos top do Roblox)
function UITheme.BindButtonFeedback(btn: TextButton)
    if btn:GetAttribute("ThemeFeedbackBound") then return end
    btn:SetAttribute("ThemeFeedbackBound", true)

    local uiScale = btn:FindFirstChild("ThemeScale") :: UIScale?
    if not uiScale then
        uiScale = Instance.new("UIScale")
        uiScale.Name = "ThemeScale"
        uiScale.Scale = 1
        uiScale.Parent = btn
    end

    btn.MouseEnter:Connect(function()
        if not btn.Active then return end
        tocarTweenBotao(uiScale, { Scale = 1.03 })
        local hoverColor = btn:GetAttribute("ThemeHoverColor")
        if typeof(hoverColor) == "Color3" then
            tocarTweenBotao(btn, { BackgroundColor3 = hoverColor })
        end
    end)

    btn.MouseLeave:Connect(function()
        tocarTweenBotao(uiScale, { Scale = 1.0 })
        local baseColor = btn:GetAttribute("ThemeBaseColor")
        if typeof(baseColor) == "Color3" then
            tocarTweenBotao(btn, { BackgroundColor3 = baseColor })
        end
    end)

    btn.MouseButton1Down:Connect(function()
        if not btn.Active then return end
        tocarTweenBotao(uiScale, { Scale = 0.96 }, TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out))
    end)

    btn.MouseButton1Up:Connect(function()
        tocarTweenBotao(uiScale, { Scale = 1.02 })
    end)
end

-- Estiliza TextButton no estilo handmade pontudo com chanfro e borda grossa
function UITheme.StyleButton(btn: TextButton, variant: string?, opts: {
    transparency: number?,
    borderThickness: number?,
    borderColor: Color3?,
    textSize: number?,
    noBevel: boolean?,
    noFeedback: boolean?,
}?): UIStroke
    local cfg = opts or {}
    local pal = BUTTON_PALETTES[variant or "neutral"] or BUTTON_PALETTES.neutral

    UITheme.EnsureSharp(btn)
    btn.AutoButtonColor = false
    btn.BackgroundColor3 = pal.bg
    btn.BackgroundTransparency = if cfg.transparency ~= nil then cfg.transparency else 0.06
    btn.Font = UITheme.Fonts.Title
    btn.TextColor3 = pal.text
    if cfg.textSize then
        btn.TextSize = cfg.textSize
    end

    if pal.outlinedText then
        btn.TextStrokeColor3 = UITheme.Colors.Border
        btn.TextStrokeTransparency = 0.15
    else
        btn.TextStrokeTransparency = 1
    end

    btn:SetAttribute("ThemeBaseColor", pal.bg)
    btn:SetAttribute("ThemeHoverColor", pal.hover)

    if not cfg.noBevel then
        aplicarChanfroBotao(btn, pal.lip, btn.ZIndex)
    end

    local stroke = UITheme.AddBorder(
        btn,
        cfg.borderThickness or 2.5,
        cfg.borderColor or UITheme.Colors.Border,
        0
    )

    if not cfg.noFeedback then
        UITheme.BindButtonFeedback(btn)
    end

    return stroke
end

-- Atualiza a variante visual de um botão já criado (ex.: aba ativa/inativa ou estado bloqueado)
function UITheme.SetButtonVariant(btn: TextButton, variant: string, transparency: number?)
    local pal = BUTTON_PALETTES[variant] or BUTTON_PALETTES.neutral
    btn.BackgroundColor3 = pal.bg
    if transparency ~= nil then
        btn.BackgroundTransparency = transparency
    end
    btn.TextColor3 = pal.text
    btn.TextStrokeColor3 = UITheme.Colors.Border
    btn.TextStrokeTransparency = pal.outlinedText and 0.15 or 1
    btn:SetAttribute("ThemeBaseColor", pal.bg)
    btn:SetAttribute("ThemeHoverColor", pal.hover)

    local lip = btn:FindFirstChild("ThemeBottomLip")
    if lip and lip:IsA("Frame") then
        lip.BackgroundColor3 = pal.lip
    end
end

-- Botão lateral quadrado/retangular com faixa de cor lateral (sem emojis!)
function UITheme.CreateSidebarButton(
    parent: Instance,
    name: string,
    labelText: string,
    accentColor: Color3,
    layoutOrder: number,
    zIndex: number?
): TextButton
    local z = zIndex or 41
    local btn = Instance.new("TextButton")
    btn.Name = name
    btn.Size = UDim2.new(1, 0, 0, 38)
    btn.BackgroundColor3 = UITheme.Colors.HudBg
    btn.BackgroundTransparency = 0.20
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.Font = UITheme.Fonts.Title
    btn.Text = labelText
    btn.TextSize = 14
    btn.TextColor3 = UITheme.Colors.Ink
    btn.TextStrokeTransparency = 1
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.LayoutOrder = layoutOrder
    btn.ZIndex = z
    btn.Parent = parent

    btn:SetAttribute("ThemeBaseColor", UITheme.Colors.HudBg)
    btn:SetAttribute("ThemeHoverColor", UITheme.Colors.White)

    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 14)
    pad.PaddingRight = UDim.new(0, 8)
    pad.Parent = btn

    local accentBar = Instance.new("Frame")
    accentBar.Name = "AccentStripe"
    accentBar.Size = UDim2.new(0, 6, 1, 0)
    accentBar.Position = UDim2.new(0, -14, 0, 0)
    accentBar.BackgroundColor3 = accentColor
    accentBar.BorderSizePixel = 0
    accentBar.Active = false
    accentBar.ZIndex = z + 1
    accentBar.Parent = btn

    local bottomLip = Instance.new("Frame")
    bottomLip.Name = "ThemeBottomLip"
    bottomLip.Size = UDim2.new(1, 22, 0, 3)
    bottomLip.Position = UDim2.new(0, -14, 1, 0)
    bottomLip.AnchorPoint = Vector2.new(0, 1)
    bottomLip.BackgroundColor3 = UITheme.Colors.NeutralLip
    bottomLip.BackgroundTransparency = 0.25
    bottomLip.BorderSizePixel = 0
    bottomLip.Active = false
    bottomLip.ZIndex = z
    bottomLip.Parent = btn

    UITheme.AddBorder(btn, 2.5, UITheme.Colors.Border, 0)
    UITheme.BindButtonFeedback(btn)

    return btn
end

-- Botão fechar [X] quadrado vermelho estilo clássico/handmade
function UITheme.StyleCloseButton(btn: TextButton, sizePx: number?)
    local s = sizePx or 34
    btn.Size = UDim2.new(0, s, 0, s)
    btn.Text = "X"
    btn.TextSize = math.max(14, math.floor(s * 0.52))
    UITheme.StyleButton(btn, "red", {
        transparency = 0.04,
        borderThickness = 2.5,
    })
end

-- Cabeçalho colorido no topo de modais (faixa limpa com divisor escuro pontudo)
function UITheme.CreateHeaderBar(
    parent: Instance,
    titleText: string,
    accentColor: Color3?,
    heightPx: number?,
    zIndex: number?
): (Frame, TextLabel)
    local z = zIndex or (parent:IsA("GuiObject") and (parent.ZIndex + 1) or 51)
    local h = heightPx or 50
    local bg = accentColor or UITheme.Colors.Gold

    local header = Instance.new("Frame")
    header.Name = "HeaderBar"
    header.Size = UDim2.new(1, 0, 0, h)
    header.Position = UDim2.new(0, 0, 0, 0)
    header.BackgroundColor3 = bg
    header.BackgroundTransparency = 0.08
    header.BorderSizePixel = 0
    header.ZIndex = z
    header.Parent = parent

    local divider = Instance.new("Frame")
    divider.Name = "HeaderDivider"
    divider.Size = UDim2.new(1, 0, 0, 3)
    divider.Position = UDim2.new(0, 0, 1, 0)
    divider.AnchorPoint = Vector2.new(0, 1)
    divider.BackgroundColor3 = UITheme.Colors.Border
    divider.BorderSizePixel = 0
    divider.ZIndex = z + 1
    divider.Parent = header

    local title = Instance.new("TextLabel")
    title.Name = "HeaderTitle"
    title.Size = UDim2.new(1, -64, 1, -4)
    title.Position = UDim2.new(0, 16, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = titleText
    title.Font = UITheme.Fonts.Title
    title.TextSize = 21
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.ZIndex = z + 1
    title.Parent = header

    -- Contraste automático: dourado usa tinta escura, cores saturadas escuras usam branco com contorno
    local lum = (bg.R * 0.299) + (bg.G * 0.587) + (bg.B * 0.114)
    if lum > 0.65 then
        title.TextColor3 = UITheme.Colors.Ink
        title.TextStrokeTransparency = 1
    else
        title.TextColor3 = UITheme.Colors.White
        title.TextStrokeColor3 = UITheme.Colors.Border
        title.TextStrokeTransparency = 0.15
    end

    return header, title
end

-- Estiliza TextBox com papel claro e borda pontuda
function UITheme.StyleInput(box: TextBox, placeholder: string?, textSize: number?)
    UITheme.EnsureSharp(box)
    box.BackgroundColor3 = UITheme.Colors.InputBg
    box.BackgroundTransparency = 0.06
    box.TextColor3 = UITheme.Colors.Ink
    box.PlaceholderColor3 = UITheme.Colors.InkMuted
    box.Font = UITheme.Fonts.Body
    box.TextSize = textSize or 14
    if placeholder then
        box.PlaceholderText = placeholder
    end

    if not box:FindFirstChildOfClass("UIPadding") then
        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 10)
        pad.PaddingRight = UDim.new(0, 10)
        pad.Parent = box
    end

    UITheme.AddBorder(box, 2, UITheme.Colors.Border, 0.1)
end

-- Estiliza badge/etiqueta retangular pontuda
function UITheme.StyleBadge(label: TextLabel, bgColor: Color3, textColor: Color3?, borderThickness: number?)
    UITheme.EnsureSharp(label)
    label.BackgroundColor3 = bgColor
    label.BackgroundTransparency = 0.06
    label.Font = UITheme.Fonts.Title
    if textColor then
        label.TextColor3 = textColor
    else
        local lum = (bgColor.R * 0.299) + (bgColor.G * 0.587) + (bgColor.B * 0.114)
        label.TextColor3 = (lum > 0.65) and UITheme.Colors.Ink or UITheme.Colors.White
    end
    local isLightText = (label.TextColor3.R + label.TextColor3.G + label.TextColor3.B) > 2.2
    label.TextStrokeColor3 = UITheme.Colors.Border
    label.TextStrokeTransparency = isLightText and 0.2 or 1
    UITheme.AddBorder(label, borderThickness or 2, UITheme.Colors.Border, 0)
end

return UITheme
