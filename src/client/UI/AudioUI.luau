local UserInputService = game:GetService("UserInputService")
local GuiService       = game:GetService("GuiService")
local UITheme          = require(script.Parent:WaitForChild("UITheme"))

local AudioUI = {}

local C = UITheme.Colors
local F = UITheme.Fonts

local SoundManager
local btnMuteGlobal: TextButton? = nil
local painelAudio: Frame?        = nil
local btnMutePainel: TextButton? = nil
local conexoesSlider: { RBXScriptConnection } = {}

local atualizarSliderBGM: ((number) -> ())? = nil
local atualizarSliderSFX: ((number) -> ())? = nil

local function criarSliderVolume(
    pai: Instance,
    tituloTexto: string,
    corPreenchimento: Color3,
    valorInicial: number,
    layoutOrder: number,
    aoAlterar: (number) -> ()
): (number) -> ()
    local bloco = Instance.new("Frame")
    bloco.Name                   = "SliderBloco_" .. layoutOrder
    bloco.Size                   = UDim2.new(1, 0, 0, 48)
    bloco.BackgroundTransparency = 1
    bloco.LayoutOrder            = layoutOrder
    bloco.ZIndex                 = 71
    bloco.Parent                 = pai

    local cabecalho = Instance.new("Frame")
    cabecalho.Size                   = UDim2.new(1, 0, 0, 20)
    cabecalho.BackgroundTransparency = 1
    cabecalho.ZIndex                 = 71
    cabecalho.Parent                 = bloco

    local lblTitulo = Instance.new("TextLabel")
    lblTitulo.Size                   = UDim2.new(0.7, 0, 1, 0)
    lblTitulo.BackgroundTransparency = 1
    lblTitulo.Text                   = tituloTexto
    lblTitulo.TextColor3             = C.Ink
    lblTitulo.Font                   = F.Title
    lblTitulo.TextSize               = 14
    lblTitulo.TextXAlignment         = Enum.TextXAlignment.Left
    lblTitulo.ZIndex                 = 71
    lblTitulo.Parent                 = cabecalho

    local lblPorcentagem = Instance.new("TextLabel")
    lblPorcentagem.Size                   = UDim2.new(0.3, 0, 1, 0)
    lblPorcentagem.Position               = UDim2.new(0.7, 0, 0, 0)
    lblPorcentagem.BackgroundTransparency = 1
    lblPorcentagem.TextColor3             = C.InkMuted
    lblPorcentagem.Font                   = F.Title
    lblPorcentagem.TextSize               = 14
    lblPorcentagem.TextXAlignment         = Enum.TextXAlignment.Right
    lblPorcentagem.ZIndex                 = 71
    lblPorcentagem.Parent                 = cabecalho

    local areaInteracao = Instance.new("TextButton")
    areaInteracao.Name                   = "HitboxSlider"
    areaInteracao.Size                   = UDim2.new(1, 0, 0, 26)
    areaInteracao.Position               = UDim2.new(0, 0, 0, 20)
    areaInteracao.BackgroundTransparency = 1
    areaInteracao.Text                   = ""
    areaInteracao.AutoButtonColor        = false
    areaInteracao.ZIndex                 = 74
    areaInteracao.Parent                 = bloco

    local trilho = Instance.new("Frame")
    trilho.Name             = "Trilho"
    trilho.Size             = UDim2.new(1, 0, 0, 10)
    trilho.Position         = UDim2.new(0, 0, 0.5, 0)
    trilho.AnchorPoint      = Vector2.new(0, 0.5)
    trilho.BackgroundColor3 = C.PaperSoft
    trilho.BorderSizePixel  = 0
    trilho.ZIndex           = 71
    trilho.Parent           = areaInteracao
    UITheme.AddBorder(trilho, 2, C.Border, 0)

    local preenchimento = Instance.new("Frame")
    preenchimento.Name             = "Preenchimento"
    preenchimento.BackgroundColor3 = corPreenchimento
    preenchimento.BorderSizePixel  = 0
    preenchimento.ZIndex           = 72
    preenchimento.Parent           = trilho

    local marcador = Instance.new("Frame")
    marcador.Name             = "Marcador"
    marcador.Size             = UDim2.new(0, 16, 0, 18)
    marcador.AnchorPoint      = Vector2.new(0.5, 0.5)
    marcador.BackgroundColor3 = C.White
    marcador.BorderSizePixel  = 0
    marcador.ZIndex           = 73
    marcador.Parent           = trilho
    UITheme.AddBorder(marcador, 2.5, C.Border, 0)

    local function atualizarVisual(alpha: number)
        local v = math.clamp(alpha, 0, 1)
        preenchimento.Size = UDim2.new(v, 0, 1, 0)
        marcador.Position  = UDim2.new(v, 0, 0.5, 0)
        lblPorcentagem.Text = tostring(math.round(v * 100)) .. "%"
    end

    local function atualizarPorPosicaoX(posX: number)
        local largura = math.max(trilho.AbsoluteSize.X, 1)
        local alpha = math.clamp((posX - trilho.AbsolutePosition.X) / largura, 0, 1)
        atualizarVisual(alpha)
        aoAlterar(alpha)
    end

    local arrastando = false

    areaInteracao.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            arrastando = true
            atualizarPorPosicaoX(input.Position.X)
        end
    end)

    local connChanged = UserInputService.InputChanged:Connect(function(input)
        if not arrastando then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            atualizarPorPosicaoX(input.Position.X)
        end
    end)

    local connEnded = UserInputService.InputEnded:Connect(function(input)
        if not arrastando then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            arrastando = false
        end
    end)

    table.insert(conexoesSlider, connChanged)
    table.insert(conexoesSlider, connEnded)

    atualizarVisual(valorInicial)
    return atualizarVisual
end

local function sincronizarVisual()
    if not SoundManager then return end
    local mutado = SoundManager.EstaMutado()

    if btnMuteGlobal then
        btnMuteGlobal.Text = mutado and "SOM: OFF" or "SOM: ON"
        local corBase = mutado and C.RedSoft or C.HudBg
        btnMuteGlobal.BackgroundColor3 = corBase
        btnMuteGlobal:SetAttribute("ThemeBaseColor", corBase)
        btnMuteGlobal:SetAttribute("ThemeHoverColor", mutado and C.RedSoft or C.White)

        local stripe = btnMuteGlobal:FindFirstChild("AccentStripe")
        if stripe and stripe:IsA("Frame") then
            stripe.BackgroundColor3 = mutado and C.Red or C.Blue
        end
    end

    if btnMutePainel then
        btnMutePainel.Text = mutado and "ATIVAR ÁUDIO" or "MUTAR TUDO"
        UITheme.SetButtonVariant(btnMutePainel, mutado and "green" or "red", 0.04)
    end

    if atualizarSliderBGM then
        atualizarSliderBGM(SoundManager.ObterVolumeBGM())
    end
    if atualizarSliderSFX then
        atualizarSliderSFX(SoundManager.ObterVolumeSFX())
    end
end

function AudioUI.Inicializar(pai: Instance, containerMenu: Instance, soundManagerRef: any)
    SoundManager = soundManagerRef

    btnMuteGlobal = UITheme.CreateSidebarButton(containerMenu, "BtnMuteGlobal", "SOM: ON", C.Blue, 4, 41)

    -- Mini Painel de Áudio (abre na parte inferior esquerda ao lado de SOM: ON)
    painelAudio = Instance.new("Frame")
    painelAudio.Name        = "PainelAudio"
    painelAudio.Size        = UDim2.new(0.68, 0, 0, 224)
    painelAudio.AnchorPoint = Vector2.new(0, 1)
    painelAudio.Visible     = false
    painelAudio.ZIndex      = 70
    painelAudio.Parent      = pai

    local consAudio = Instance.new("UISizeConstraint", painelAudio)
    consAudio.MaxSize = Vector2.new(268, 228)
    consAudio.MinSize = Vector2.new(210, 200)

    UITheme.ApplyPanel(painelAudio, {
        transparency = 0.12,
        borderThickness = 3,
    })

    local function atualizarPosicaoPainel()
        if not painelAudio then return end
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local ehCompacto = (vp.X < 600 or vp.Y < 520)
        local offsetX = (vp.X < 600) and 104 or 126
        local largMax = math.max(210, vp.X - offsetX - 12)
        consAudio.MaxSize = Vector2.new(math.min(268, largMax), 228)
        painelAudio.Position = UDim2.new(0, offsetX, 1, ehCompacto and -12 or -16)
    end
    atualizarPosicaoPainel()
    GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(atualizarPosicaoPainel)
    if workspace.CurrentCamera then
        workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(atualizarPosicaoPainel)
    end

    -- Cabeçalho colorido
    local header = UITheme.CreateHeaderBar(painelAudio, "ÁUDIO", C.Blue, 40, 71)
    local hdrTitle = header:FindFirstChild("HeaderTitle")
    if hdrTitle and hdrTitle:IsA("TextLabel") then
        hdrTitle.TextSize = 18
    end

    local btnFechar = Instance.new("TextButton", header)
    btnFechar.Name        = "BtnFechar"
    btnFechar.Position    = UDim2.new(1, -6, 0.5, -1)
    btnFechar.AnchorPoint = Vector2.new(1, 0.5)
    btnFechar.ZIndex      = 73
    UITheme.StyleCloseButton(btnFechar, 28)

    btnFechar.Activated:Connect(function()
        if painelAudio then painelAudio.Visible = false end
    end)

    -- Corpo interno com layout vertical
    local corpo = Instance.new("Frame")
    corpo.Name = "CorpoAudio"
    corpo.Size = UDim2.new(1, 0, 1, -40)
    corpo.Position = UDim2.new(0, 0, 0, 40)
    corpo.BackgroundTransparency = 1
    corpo.ZIndex = 71
    corpo.Parent = painelAudio

    local pad = Instance.new("UIPadding", corpo)
    pad.PaddingTop    = UDim.new(0, 10)
    pad.PaddingBottom = UDim.new(0, 12)
    pad.PaddingLeft   = UDim.new(0, 14)
    pad.PaddingRight  = UDim.new(0, 14)

    local layout = Instance.new("UIListLayout", corpo)
    layout.SortOrder           = Enum.SortOrder.LayoutOrder
    layout.Padding             = UDim.new(0, 10)
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center

    -- Sliders independentes de BGM e SFX (sem emojis)
    atualizarSliderBGM = criarSliderVolume(
        corpo,
        "MÚSICA (BGM)",
        C.Gold,
        SoundManager.ObterVolumeBGM(),
        1,
        function(v)
            SoundManager.DefinirVolumeBGM(v)
        end
    )

    atualizarSliderSFX = criarSliderVolume(
        corpo,
        "EFEITOS (SFX)",
        C.Blue,
        SoundManager.ObterVolumeSFX(),
        2,
        function(v)
            SoundManager.DefinirVolumeSFX(v)
        end
    )

    -- Botão de Mute Global dentro do painel
    btnMutePainel = Instance.new("TextButton")
    btnMutePainel.Name        = "BtnMutePainel"
    btnMutePainel.Size        = UDim2.new(1, 0, 0, 36)
    btnMutePainel.TextSize    = 14
    btnMutePainel.LayoutOrder = 3
    btnMutePainel.ZIndex      = 72
    btnMutePainel.Parent      = corpo
    UITheme.StyleButton(btnMutePainel, "red", { transparency = 0.04, borderThickness = 2 })

    btnMutePainel.Activated:Connect(function()
        SoundManager.AlternarMute()
        sincronizarVisual()
    end)

    btnMuteGlobal.Activated:Connect(function()
        if not painelAudio then return end
        painelAudio.Visible = not painelAudio.Visible
        if painelAudio.Visible then
            sincronizarVisual()
        end
    end)

    SoundManager.AoMudarEstadoAudio(sincronizarVisual)
    sincronizarVisual()
end

function AudioUI.Fechar()
    if painelAudio then
        painelAudio.Visible = false
    end
end

return AudioUI
