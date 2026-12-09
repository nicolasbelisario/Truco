local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Eventos = ReplicatedStorage:WaitForChild("Events")
local UITheme = require(script.Parent:WaitForChild("UITheme"))

local TrucoUI = {}
local CameraManager -- injetado

local C = UITheme.Colors
local F = UITheme.Fonts

local painelDesafio, barraTempoDesafio
local interceptadorResposta = nil -- function(resposta) usada apenas durante partida tutorial
local filtroRespostaPermitida = nil -- string opcional ("Aceitar" | "Correr" | "Aumentar")
local tweenBarraDesafio = nil
local tweenEntrada = nil
local botoesPorResposta = {}

-- (D) Inversão de dependência: CameraManager é injetado, não instanciado aqui
function TrucoUI.Inicializar(painelTela, camManager)
    CameraManager = camManager
    TrucoUI._CriarPainel(painelTela)
end

function TrucoUI._CriarPainel(pai)
    painelDesafio = Instance.new("Frame")
    painelDesafio.Name          = "TrucoChallengeFrame"
    -- Posicionado no topo para deixar o personagem em destaque no centro
    painelDesafio.Size          = UDim2.new(0.85, 0, 0, 0)
    painelDesafio.AutomaticSize = Enum.AutomaticSize.Y
    painelDesafio.Position      = UDim2.new(0.5, 0, 0, 56)
    painelDesafio.AnchorPoint   = Vector2.new(0.5, 0)
    painelDesafio.Visible       = false
    painelDesafio.ZIndex        = 150
    painelDesafio.Parent        = pai

    UITheme.ApplyPanel(painelDesafio, {
        transparency = 0.10,
        borderThickness = 3,
        borderColor = C.Border,
    })

    -- Tamanho máximo para telas grandes
    local sizeCons = Instance.new("UISizeConstraint", painelDesafio)
    sizeCons.MaxSize = Vector2.new(420, 260)

    -- Layout vertical para organizar cabeçalho + conteúdo
    local listaRaiz = Instance.new("UIListLayout", painelDesafio)
    listaRaiz.SortOrder = Enum.SortOrder.LayoutOrder
    listaRaiz.Padding = UDim.new(0, 0)
    listaRaiz.HorizontalAlignment = Enum.HorizontalAlignment.Center

    -- Faixa superior vermelha/dourada pontuda
    local faixa = Instance.new("Frame")
    faixa.Name = "FaixaDesafio"
    faixa.Size = UDim2.new(1, 0, 0, 44)
    faixa.BackgroundColor3 = C.Red
    faixa.BackgroundTransparency = 0.06
    faixa.BorderSizePixel = 0
    faixa.LayoutOrder = 1
    faixa.ZIndex = 151
    faixa.Parent = painelDesafio

    local divFaixa = Instance.new("Frame")
    divFaixa.Size = UDim2.new(1, 0, 0, 3)
    divFaixa.Position = UDim2.new(0, 0, 1, 0)
    divFaixa.AnchorPoint = Vector2.new(0, 1)
    divFaixa.BackgroundColor3 = C.Border
    divFaixa.BorderSizePixel = 0
    divFaixa.ZIndex = 152
    divFaixa.Parent = faixa

    local titulo = Instance.new("TextLabel")
    titulo.Name                   = "Title"
    titulo.Size                   = UDim2.new(1, -16, 1, -4)
    titulo.Position               = UDim2.new(0, 8, 0, 0)
    titulo.TextScaled             = true
    titulo.TextColor3             = C.White
    titulo.TextStrokeColor3       = C.Border
    titulo.TextStrokeTransparency = 0.15
    titulo.BackgroundTransparency = 1
    titulo.Font                   = F.Title
    titulo.ZIndex                 = 152
    titulo.Parent                 = faixa
    Instance.new("UITextSizeConstraint", titulo).MaxTextSize = 22

    -- Corpo interno com padding
    local corpo = Instance.new("Frame")
    corpo.Name = "CorpoDesafio"
    corpo.Size = UDim2.new(1, 0, 0, 0)
    corpo.AutomaticSize = Enum.AutomaticSize.Y
    corpo.BackgroundTransparency = 1
    corpo.LayoutOrder = 2
    corpo.ZIndex = 151
    corpo.Parent = painelDesafio

    local pad = Instance.new("UIPadding", corpo)
    pad.PaddingTop    = UDim.new(0, 10)
    pad.PaddingBottom = UDim.new(0, 12)
    pad.PaddingLeft   = UDim.new(0, 12)
    pad.PaddingRight  = UDim.new(0, 12)

    local listaInterna = Instance.new("UIListLayout", corpo)
    listaInterna.SortOrder           = Enum.SortOrder.LayoutOrder
    listaInterna.Padding             = UDim.new(0, 10)
    listaInterna.HorizontalAlignment = Enum.HorizontalAlignment.Center

    -- Status
    local status = Instance.new("TextLabel")
    status.Name                   = "Status"
    status.Text                   = ""
    status.Size                   = UDim2.new(1, 0, 0, 20)
    status.TextColor3             = C.InkMuted
    status.BackgroundTransparency = 1
    status.Font                   = F.Body
    status.TextScaled             = false
    status.TextSize               = 15
    status.LayoutOrder            = 1
    status.ZIndex                 = 151
    status.Parent                 = corpo

    -- Container dos botões (horizontal)
    local containerBotoes = Instance.new("Frame")
    containerBotoes.Size                   = UDim2.new(1, 0, 0, 46)
    containerBotoes.BackgroundTransparency = 1
    containerBotoes.LayoutOrder            = 2
    containerBotoes.ZIndex                 = 151
    containerBotoes.Parent                 = corpo

    local layoutH = Instance.new("UIListLayout", containerBotoes)
    layoutH.FillDirection       = Enum.FillDirection.Horizontal
    layoutH.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layoutH.Padding             = UDim.new(0, 8)

    -- Barra de tempo pontuda (trilho)
    local trilho = Instance.new("Frame")
    trilho.Size             = UDim2.new(1, 0, 0, 10)
    trilho.BackgroundColor3 = C.PaperSoft
    trilho.BorderSizePixel  = 0
    trilho.LayoutOrder      = 3
    trilho.ZIndex           = 151
    trilho.Parent           = corpo
    UITheme.AddBorder(trilho, 2, C.Border, 0)

    barraTempoDesafio = Instance.new("Frame")
    barraTempoDesafio.Size             = UDim2.new(1, 0, 1, 0)
    barraTempoDesafio.BackgroundColor3 = C.Red
    barraTempoDesafio.BorderSizePixel  = 0
    barraTempoDesafio.ZIndex           = 152
    barraTempoDesafio.Parent           = trilho

    -- Botões DESCER / FUGIR / AUMENTAR
    local function criarBotao(texto, variante, resposta, nome)
        local btn = Instance.new("TextButton")
        btn.Name       = nome
        btn.Text       = texto
        btn.Size       = UDim2.new(0.31, 0, 1, 0)
        btn.TextScaled = false
        btn.TextSize   = 16
        btn.ZIndex     = 152
        btn.Parent     = containerBotoes

        UITheme.StyleButton(btn, variante, {
            transparency = 0.04,
            borderThickness = 2.5,
        })

        local tsConstraint = Instance.new("UITextSizeConstraint", btn)
        tsConstraint.MaxTextSize = 18

        btn.Activated:Connect(function()
            if filtroRespostaPermitida and resposta ~= filtroRespostaPermitida then
                return
            end
            if interceptadorResposta then
                interceptadorResposta(resposta)
                return
            end
            status.Text = "Aguardando Parceiro..."
            UITheme.SetButtonVariant(btn, "neutral", 0.1)
            Eventos.TrucoEvent:FireServer("Response", resposta)
        end)

        botoesPorResposta[resposta] = btn
    end

    criarBotao("DESCER",   "green", "Aceitar",  "AceitarBtn")
    criarBotao("FUGIR",    "red",   "Correr",   "CorrerBtn")
    criarBotao("AUMENTAR", "gold",  "Aumentar", "AumentarBtn")
end

function TrucoUI.DefinirInterceptador(callback, respostaPermitida)
    interceptadorResposta = callback
    filtroRespostaPermitida = respostaPermitida
    for resp, btn in pairs(botoesPorResposta) do
        if btn and btn.Parent then
            local bloqueado = (respostaPermitida ~= nil and resp ~= respostaPermitida)
            btn.BackgroundTransparency = bloqueado and 0.6 or 0.04
            btn.TextTransparency = bloqueado and 0.45 or 0
        end
    end
end

function TrucoUI.ObterBotao(nome)
    if not painelDesafio then return nil end
    return painelDesafio:FindFirstChild(nome, true)
end

function TrucoUI.ObterPainel()
    return painelDesafio
end

function TrucoUI.Mostrar(valor, quemPediu, tempoLimite, semCameraTensao)
    local titulo   = painelDesafio:FindFirstChild("Title", true)
    local status   = painelDesafio:FindFirstChild("Status", true)
    local btnAceit = painelDesafio:FindFirstChild("AceitarBtn", true)
    local btnCorr  = painelDesafio:FindFirstChild("CorrerBtn", true)
    local btnAum   = painelDesafio:FindFirstChild("AumentarBtn", true)

    if titulo   then titulo.Text  = quemPediu .. " PEDIU " .. valor .. "!" end
    local faixa = painelDesafio:FindFirstChild("FaixaDesafio")
    if faixa and faixa:IsA("Frame") then
        if valor >= 12 then
            faixa.BackgroundColor3 = C.Purple
            if titulo then titulo.TextColor3 = C.White end
        elseif valor >= 9 then
            faixa.BackgroundColor3 = C.Red
            if titulo then titulo.TextColor3 = C.White end
        elseif valor >= 6 then
            faixa.BackgroundColor3 = Color3.fromRGB(238, 128, 42)
            if titulo then titulo.TextColor3 = C.White end
        else
            faixa.BackgroundColor3 = C.Gold
            if titulo then titulo.TextColor3 = C.Ink end
        end
    end
    if status   then status.Text  = "Decidam juntos!" end
    if btnAceit then UITheme.SetButtonVariant(btnAceit, "green", 0.04) end
    if btnCorr  then UITheme.SetButtonVariant(btnCorr, "red", 0.04) end
    if btnAum   then
        UITheme.SetButtonVariant(btnAum, "gold", 0.04)
        local prox = (valor < 12) and (valor + 3) or 12
        btnAum.Text    = prox .. "!"
        btnAum.Visible = (valor < 12)
    end

    -- Reaplica estado visual caso filtroRespostaPermitida esteja ativo
    TrucoUI.DefinirInterceptador(interceptadorResposta, filtroRespostaPermitida)

    local uiScale = painelDesafio:FindFirstChild("TrucoEntryScale")
    if not uiScale then
        uiScale = Instance.new("UIScale")
        uiScale.Name = "TrucoEntryScale"
        uiScale.Parent = painelDesafio
    end
    if tweenEntrada then
        tweenEntrada:Cancel()
        tweenEntrada = nil
    end
    uiScale.Scale = 0.86
    painelDesafio.Visible = true
    tweenEntrada = TweenService:Create(uiScale, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
    tweenEntrada:Play()

    if UserInputService.GamepadEnabled and btnAceit and btnAceit:IsA("GuiObject") then
        GuiService.SelectedObject = btnAceit
    end
    if not semCameraTensao then
        CameraManager.AplicarTensao(quemPediu)
    end

    if tweenBarraDesafio then
        tweenBarraDesafio:Cancel()
        tweenBarraDesafio = nil
    end

    if barraTempoDesafio then
        barraTempoDesafio.Size = UDim2.new(1, 0, 1, 0)
        if tempoLimite and tempoLimite > 0 then
            tweenBarraDesafio = TweenService:Create(barraTempoDesafio, TweenInfo.new(tempoLimite, Enum.EasingStyle.Linear),
                {Size = UDim2.new(0, 0, 1, 0)})
            tweenBarraDesafio:Play()
        end
    end
end

function TrucoUI.Ocultar(semResetCamera)
    if tweenBarraDesafio then
        tweenBarraDesafio:Cancel()
        tweenBarraDesafio = nil
    end
    if tweenEntrada then
        tweenEntrada:Cancel()
        tweenEntrada = nil
    end
    if painelDesafio then
        if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(painelDesafio) then
            GuiService.SelectedObject = nil
        end
        painelDesafio.Visible = false
    end
    if not semResetCamera then
        CameraManager.Resetar()
    end
end

function TrucoUI.AtualizarStatus(msg)
    if painelDesafio and painelDesafio.Visible then
        local s = painelDesafio:FindFirstChild("Status", true)
        if s then s.Text = msg end
    end
end

return TrucoUI
