local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local CardSettings = require(Shared:WaitForChild("CardSettings"))
local UITheme = require(script.Parent:WaitForChild("UITheme"))

local ScoreUI = {}

local C = UITheme.Colors
local F = UITheme.Fonts

local COR_NOS      = C.Green
local COR_ELES     = C.Red
local COR_CANGA    = C.Gold
local COR_PENDENTE = C.PaperSoft

-- Referências internas (injetadas pelo UIManager)
local textoCronometro, textoPlacarJogo, textoValorRodada, textoEstatisticas
local painelEstatisticas, painelVira, containerInfoScore
local marcadoresQuedas = {}
local viraAtual = nil
local imgViraAtual = nil
local tweensPunch = {}

local function aplicarPunchScale(alvo, escalaPico)
    if not alvo then return end
    local uiScale = alvo:FindFirstChild("ScorePunchScale")
    if not uiScale then
        uiScale = Instance.new("UIScale")
        uiScale.Name = "ScorePunchScale"
        uiScale.Scale = 1
        uiScale.Parent = alvo
    end
    if tweensPunch[alvo] then
        tweensPunch[alvo]:Cancel()
        tweensPunch[alvo] = nil
    end
    uiScale.Scale = escalaPico or 1.16
    local tw = TweenService:Create(uiScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
    tweensPunch[alvo] = tw
    tw:Play()
end

local function corParaResultado(resultado)
    if resultado == "NOS" then
        return COR_NOS, C.Border, 0
    elseif resultado == "ELES" then
        return COR_ELES, C.Border, 0
    elseif resultado == "CANGA" then
        return COR_CANGA, C.Border, 0
    end
    return COR_PENDENTE, C.BorderSoft, 0.1
end

local function atualizarMarcadoresQuedas(nossasQuedas, quedasInimigo, historicoQuedas)
    if #marcadoresQuedas == 0 then return end

    local lista = {}
    if type(historicoQuedas) == "table" then
        for i = 1, 3 do
            lista[i] = historicoQuedas[i]
        end
    else
        local idx = 1
        for _ = 1, (nossasQuedas or 0) do
            if idx <= 3 then
                lista[idx] = "NOS"
                idx += 1
            end
        end
        for _ = 1, (quedasInimigo or 0) do
            if idx <= 3 then
                lista[idx] = "ELES"
                idx += 1
            end
        end
    end

    for i, marcador in ipairs(marcadoresQuedas) do
        local corFundo, corBorda, transBorda = corParaResultado(lista[i])
        marcador.BackgroundColor3 = corFundo
        local borda = marcador:FindFirstChildOfClass("UIStroke")
        if borda then
            borda.Color = corBorda
            borda.Transparency = transBorda
        end
    end
end

-- (O) Aberto para extensão: novos métodos de exibição sem modificar os existentes
function ScoreUI.Inicializar(refs)
    textoCronometro    = refs.textoCronometro
    textoPlacarJogo    = refs.textoPlacarJogo
    textoValorRodada   = refs.textoValorRodada
    textoEstatisticas  = refs.textoEstatisticas
    painelEstatisticas = refs.painelEstatisticas
    painelVira         = refs.painelVira
    containerInfoScore = refs.containerInfoScore
    marcadoresQuedas   = refs.marcadoresQuedas or {}
    atualizarMarcadoresQuedas(0, 0, nil)
end

function ScoreUI.DefinirVira(val, naipe, nomeSkin, estaSentado)
    if not painelVira then return end
    for _, filho in ipairs(painelVira:GetChildren()) do
        if not filho:IsA("UIStroke") and not filho:IsA("UIGradient") then
            filho:Destroy()
        end
    end

    local skin = nomeSkin or "Padrao"
    local valorManilha = CardSettings.ObterValorManilha(val)
    local simboloNaipe = CardSettings.SuitSymbols[naipe] or naipe

    viraAtual = { valor = val, naipe = naipe, manilha = valorManilha }
    if estaSentado ~= nil then
        painelVira.Visible = estaSentado
    end

    -- Faixa de cabeçalho pontuda no topo do card da Vira
    local faixaTopo = Instance.new("Frame")
    faixaTopo.Name = "FaixaVira"
    faixaTopo.Size = UDim2.new(1, 0, 0.16, 0)
    faixaTopo.Position = UDim2.new(0, 0, 0, 0)
    faixaTopo.BackgroundColor3 = C.Gold
    faixaTopo.BackgroundTransparency = 0.06
    faixaTopo.BorderSizePixel = 0
    faixaTopo.Parent = painelVira

    local divTopo = Instance.new("Frame")
    divTopo.Size = UDim2.new(1, 0, 0, 2)
    divTopo.Position = UDim2.new(0, 0, 1, 0)
    divTopo.AnchorPoint = Vector2.new(0, 1)
    divTopo.BackgroundColor3 = C.Border
    divTopo.BorderSizePixel = 0
    divTopo.Parent = faixaTopo

    local tituloLbl = Instance.new("TextLabel")
    tituloLbl.Name = "TituloVira"
    tituloLbl.Text = "VIRA"
    tituloLbl.Size = UDim2.new(1, 0, 1, -2)
    tituloLbl.Position = UDim2.new(0, 0, 0, 0)
    tituloLbl.BackgroundTransparency = 1
    tituloLbl.TextColor3 = C.Ink
    tituloLbl.Font = F.Title
    tituloLbl.TextScaled = true
    tituloLbl.Parent = faixaTopo
    local limTitulo = Instance.new("UITextSizeConstraint", tituloLbl)
    limTitulo.MaxTextSize = 15

    local imgVira = Instance.new("ImageLabel")
    imgVira.Name = "ImgVira"
    imgVira.Size = UDim2.new(0.68, 0, 0.46, 0)
    imgVira.Position = UDim2.new(0.5, 0, 0.43, 0)
    imgVira.AnchorPoint = Vector2.new(0.5, 0.5)
    imgVira.BackgroundTransparency = 1
    imgVira.BorderSizePixel = 0
    imgVira.Parent = painelVira
    local ratio = Instance.new("UIAspectRatioConstraint", imgVira)
    ratio.AspectRatio = 93 / 133
    UITheme.AddBorder(imgVira, 1.5, C.Border, 0.15)
    imgViraAtual = imgVira

    CardSettings.AplicarSkinCarta(imgVira, val, naipe, false, skin)

    local textoCarta = Instance.new("TextLabel")
    textoCarta.Name = "TextoCartaVira"
    textoCarta.Text = tostring(val) .. " " .. tostring(simboloNaipe)
    textoCarta.Size = UDim2.new(1, -8, 0.11, 0)
    textoCarta.Position = UDim2.new(0.5, 0, 0.73, 0)
    textoCarta.AnchorPoint = Vector2.new(0.5, 0.5)
    textoCarta.BackgroundTransparency = 1
    textoCarta.TextColor3 = C.Ink
    textoCarta.Font = F.Compact
    textoCarta.TextScaled = true
    textoCarta.Parent = painelVira
    local constraintCarta = Instance.new("UITextSizeConstraint", textoCarta)
    constraintCarta.MaxTextSize = 12

    -- Indicador claro da Manilha da Mão logo abaixo da Vira (bordas pontudas)
    local badgeManilha = Instance.new("Frame")
    badgeManilha.Name = "BadgeManilha"
    badgeManilha.Size = UDim2.new(1, -10, 0.18, 0)
    badgeManilha.Position = UDim2.new(0.5, 0, 0.89, 0)
    badgeManilha.AnchorPoint = Vector2.new(0.5, 0.5)
    badgeManilha.BackgroundColor3 = C.Gold
    badgeManilha.BackgroundTransparency = 0.06
    badgeManilha.BorderSizePixel = 0
    badgeManilha.Parent = painelVira
    UITheme.AddBorder(badgeManilha, 2, C.Border, 0)

    local padBadge = Instance.new("UIPadding", badgeManilha)
    padBadge.PaddingLeft = UDim.new(0, 4)
    padBadge.PaddingRight = UDim.new(0, 4)
    padBadge.PaddingTop = UDim.new(0, 2)
    padBadge.PaddingBottom = UDim.new(0, 2)

    local lblManilha = Instance.new("TextLabel")
    lblManilha.Name = "TextoManilha"
    lblManilha.Size = UDim2.new(1, 0, 1, 0)
    lblManilha.BackgroundTransparency = 1
    lblManilha.Text = "MANILHA: " .. tostring(valorManilha or "?")
    lblManilha.TextColor3 = C.Ink
    lblManilha.Font = F.Title
    lblManilha.TextScaled = true
    lblManilha.Parent = badgeManilha
    local limManilha = Instance.new("UITextSizeConstraint", lblManilha)
    limManilha.MaxTextSize = 13
    limManilha.MinTextSize = 8
end

function ScoreUI.AtualizarSkinVira(nomeSkin)
    if imgViraAtual and imgViraAtual.Parent and viraAtual then
        CardSettings.AplicarSkinCarta(imgViraAtual, viraAtual.valor, viraAtual.naipe, false, nomeSkin or "Padrao")
    end
end

function ScoreUI.LimparVira()
    viraAtual = nil
    imgViraAtual = nil
    if painelVira then
        painelVira.Visible = false
        for _, filho in ipairs(painelVira:GetChildren()) do
            if not filho:IsA("UIStroke") and not filho:IsA("UIGradient") then
                filho:Destroy()
            end
        end
    end
end

function ScoreUI.ObterPainelVira()
    return painelVira
end

function ScoreUI.ObterContainerInfo()
    return containerInfoScore
end

function ScoreUI.ObterPainelEstatisticas()
    return painelEstatisticas
end

function ScoreUI.AtualizarStatus(msg, val)
    if not textoCronometro then return end
    local nome = GameConfig.StateDisplayNames[msg] or msg
    local num = tonumber(val)
    textoCronometro.Text = (num and num > 0) and (nome .. " " .. num) or nome
    textoCronometro.Visible = true
end

function ScoreUI.AtualizarPlacar(meu, inimigo)
    if textoPlacarJogo then
        local novoTexto = "JOGO: " .. meu .. " x " .. inimigo
        local mudou = (textoPlacarJogo.Text ~= novoTexto)
        textoPlacarJogo.Text = novoTexto
        if mudou and meu + inimigo > 0 then
            aplicarPunchScale(textoPlacarJogo, 1.15)
        end
    end
end

function ScoreUI.AtualizarValorRodada(val, estaSentado)
    if textoValorRodada then
        local novoTexto = "VALE: " .. tostring(val)
        local mudou = (textoValorRodada.Text ~= novoTexto)
        textoValorRodada.Text = novoTexto
        textoValorRodada.Visible = estaSentado
        if mudou and estaSentado and tonumber(val) and tonumber(val) >= 3 then
            aplicarPunchScale(textoValorRodada, 1.24)
        end
    end
end

function ScoreUI.AtualizarEstatisticas(parceiro, nossasQuedas, quedasInimigo, estaSentado, historicoQuedas)
    if not painelEstatisticas then return end
    painelEstatisticas.Visible = estaSentado
    if textoEstatisticas then
        textoEstatisticas.Text = "DUPLA: " .. (parceiro or "Ninguém")
    end
    atualizarMarcadoresQuedas(nossasQuedas, quedasInimigo, historicoQuedas)
end

function ScoreUI.DefinirVisibilidade(visivel)
    if painelEstatisticas then painelEstatisticas.Visible = visivel end
    if textoPlacarJogo then textoPlacarJogo.Visible = visivel end
    if painelVira then painelVira.Visible = visivel end
    if textoValorRodada then textoValorRodada.Visible = visivel end
end

function ScoreUI.MostrarPlacar(estaSentado)
    if textoPlacarJogo then textoPlacarJogo.Visible = estaSentado end
end

function ScoreUI.OcultarPlacar()
    if textoPlacarJogo then textoPlacarJogo.Visible = false end
end

return ScoreUI
