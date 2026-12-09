local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")

local jogadorLocal = Players.LocalPlayer
local Eventos = ReplicatedStorage:WaitForChild("Events")
local rfGetLeaderboard = Eventos:WaitForChild("GetLeaderboardData")
local UITheme = require(script.Parent:WaitForChild("UITheme"))

local LeaderboardUI = {}

local C = UITheme.Colors
local F = UITheme.Fonts

local btnLeaderboard = nil
local modalLeaderboard = nil
local containerLista = nil
local containerMeuPerfil = nil
local textoStatusCarregando = nil

local btnAbaVitorias = nil
local btnAbaPontos = nil
local btnAbaRobux = nil

local abaAtual = "Vitorias"
local cacheLocalDados = {}

-- Helper para obter thumbnail do avatar via rbxthumb nativo (P1-6)
local function getAvatarThumbnail(userId)
    return "rbxthumb://type=AvatarHeadShot&id=" .. tostring(userId) .. "&w=100&h=100"
end

local versaoRequisicao = 0

local function limparLista()
    if not containerLista then return end
    for _, filho in ipairs(containerLista:GetChildren()) do
        if not filho:IsA("UIListLayout") and not filho:IsA("UIPadding") then
            filho:Destroy()
        end
    end
end

-- Renderiza a lista de classificação
local function renderizarLista(topList, categoria)
    if not containerLista then return end
    limparLista()

    if #topList == 0 then
        local lblVazio = Instance.new("TextLabel", containerLista)
        lblVazio.Name = "LblVazio"
        lblVazio.Size = UDim2.new(1, 0, 0, 80)
        lblVazio.BackgroundTransparency = 1
        lblVazio.Text = "Nenhum registro encontrado nesta categoria ainda.\nSeja o primeiro a pontuar!"
        lblVazio.TextColor3 = C.InkMuted
        lblVazio.Font = F.Body
        lblVazio.TextSize = 16
        lblVazio.TextWrapped = true
        lblVazio.ZIndex = 83
        return
    end

    for rank, entry in ipairs(topList) do
        local row = Instance.new("Frame", containerLista)
        row.Size = UDim2.new(1, 0, 0, 50)
        row.LayoutOrder = rank
        row.ZIndex = 82

        local bgRow = (rank % 2 == 0) and C.CardAlt or C.Card
        local badgeCor = C.PaperSoft
        if rank == 1 then
            bgRow = C.RankGoldBg
            badgeCor = C.Gold
        elseif rank == 2 then
            bgRow = C.RankSilverBg
            badgeCor = C.RankSilver
        elseif rank == 3 then
            bgRow = C.RankBronzeBg
            badgeCor = C.RankBronze
        end

        UITheme.ApplyCard(row, {
            bg = bgRow,
            transparency = 0.08,
            borderThickness = 2,
            borderColor = C.Border,
            borderTransparency = (rank <= 3) and 0 or 0.25,
        })

        -- Etiqueta pontuda de posição (#1, #2, #3... sem emojis)
        local lblRank = Instance.new("TextLabel", row)
        lblRank.Size = UDim2.new(0, 48, 0, 32)
        lblRank.Position = UDim2.new(0, 10, 0.5, 0)
        lblRank.AnchorPoint = Vector2.new(0, 0.5)
        lblRank.Text = "#" .. tostring(rank)
        lblRank.TextSize = 16
        lblRank.ZIndex = 83
        UITheme.StyleBadge(lblRank, badgeCor, C.Ink, 2)

        -- Foto quadrada do Avatar (pontuda)
        local imgAvatar = Instance.new("ImageLabel", row)
        imgAvatar.Size = UDim2.new(0, 36, 0, 36)
        imgAvatar.Position = UDim2.new(0, 68, 0.5, 0)
        imgAvatar.AnchorPoint = Vector2.new(0, 0.5)
        imgAvatar.BackgroundColor3 = C.PaperSoft
        imgAvatar.BorderSizePixel = 0
        imgAvatar.Image = getAvatarThumbnail(entry.UserId)
        imgAvatar.ZIndex = 83
        UITheme.AddBorder(imgAvatar, 2, C.Border, 0.1)

        -- Nome do Jogador
        local ehLocal = (entry.UserId == jogadorLocal.UserId)
        local lblNome = Instance.new("TextLabel", row)
        lblNome.Size = UDim2.new(0.5, -24, 1, 0)
        lblNome.Position = UDim2.new(0, 114, 0, 0)
        lblNome.BackgroundTransparency = 1
        lblNome.Text = entry.Nome or ("Jogador_" .. tostring(entry.UserId))
        lblNome.TextColor3 = ehLocal and C.BlueLip or C.Ink
        lblNome.Font = ehLocal and F.Title or F.Body
        lblNome.TextSize = 16
        lblNome.TextXAlignment = Enum.TextXAlignment.Left
        lblNome.TextTruncate = Enum.TextTruncate.AtEnd
        lblNome.ZIndex = 83

        -- Sufixo da métrica
        local sufixo = "vitórias"
        if categoria == "Pontos" then
            sufixo = "pts"
        elseif categoria == "Robux" then
            sufixo = "Robux"
        end

        local lblValor = Instance.new("TextLabel", row)
        lblValor.Size = UDim2.new(0.35, -18, 1, 0)
        lblValor.Position = UDim2.new(0.65, 0, 0, 0)
        lblValor.BackgroundTransparency = 1
        lblValor.Text = tostring(entry.Valor) .. " " .. sufixo
        lblValor.TextColor3 = (categoria == "Robux") and C.GreenLip or C.GoldLip
        lblValor.Font = F.Title
        lblValor.TextSize = 17
        lblValor.TextXAlignment = Enum.TextXAlignment.Right
        lblValor.ZIndex = 83
    end
end

-- Renderiza o card do próprio jogador no rodapé usando layout flexível (sem sobreposição em 360px)
local function renderizarMeuPerfil(meuDado)
    if not containerMeuPerfil then return end

    for _, filho in ipairs(containerMeuPerfil:GetChildren()) do
        if filho:IsA("Frame") or filho:IsA("TextLabel") or filho:IsA("ImageLabel") or filho:IsA("UIListLayout") or filho:IsA("UIPadding") then
            filho:Destroy()
        end
    end

    local d = meuDado or {}
    local vitorias = d.Vitorias or 0
    local derrotas = d.Derrotas or 0
    local partidas = d.PartidasJogadas or (vitorias + derrotas)
    local pontos   = d.Pontos or 0
    local robux    = d.RobuxGasto or 0

    local taxa = 0
    if partidas > 0 then
        taxa = math.floor((vitorias / partidas) * 100)
    end

    local pad = Instance.new("UIPadding", containerMeuPerfil)
    pad.PaddingLeft = UDim.new(0, 8)
    pad.PaddingRight = UDim.new(0, 8)
    pad.PaddingTop = UDim.new(0, 6)
    pad.PaddingBottom = UDim.new(0, 6)

    local layout = Instance.new("UIListLayout", containerMeuPerfil)
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.VerticalAlignment = Enum.VerticalAlignment.Center
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 8)

    local imgAvatar = Instance.new("ImageLabel", containerMeuPerfil)
    imgAvatar.Size = UDim2.new(0, 42, 0, 42)
    imgAvatar.LayoutOrder = 1
    imgAvatar.BackgroundColor3 = C.Card
    imgAvatar.BorderSizePixel = 0
    imgAvatar.Image = getAvatarThumbnail(jogadorLocal.UserId)
    imgAvatar.ZIndex = 83
    UITheme.AddBorder(imgAvatar, 2, C.Border, 0)

    local infoBox = Instance.new("Frame", containerMeuPerfil)
    infoBox.Size = UDim2.new(0.26, 0, 1, 0)
    infoBox.BackgroundTransparency = 1
    infoBox.LayoutOrder = 2
    infoBox.ZIndex = 83
    local flexInfo = Instance.new("UIFlexItem", infoBox)
    flexInfo.FlexMode = Enum.UIFlexMode.Fill

    local lblNick = Instance.new("TextLabel", infoBox)
    lblNick.Size = UDim2.new(1, 0, 0, 20)
    lblNick.Position = UDim2.new(0, 0, 0, 4)
    lblNick.BackgroundTransparency = 1
    lblNick.Text = jogadorLocal.DisplayName
    lblNick.TextColor3 = C.Ink
    lblNick.Font = F.Title
    lblNick.TextScaled = true
    lblNick.TextXAlignment = Enum.TextXAlignment.Left
    lblNick.TextTruncate = Enum.TextTruncate.AtEnd
    lblNick.ZIndex = 83
    Instance.new("UITextSizeConstraint", lblNick).MaxTextSize = 15

    local lblSub = Instance.new("TextLabel", infoBox)
    lblSub.Size = UDim2.new(1, 0, 0, 16)
    lblSub.Position = UDim2.new(0, 0, 0, 26)
    lblSub.BackgroundTransparency = 1
    lblSub.Text = "Seu Desempenho"
    lblSub.TextColor3 = C.InkMuted
    lblSub.Font = F.Body
    lblSub.TextScaled = true
    lblSub.TextXAlignment = Enum.TextXAlignment.Left
    lblSub.ZIndex = 83
    Instance.new("UITextSizeConstraint", lblSub).MaxTextSize = 12

    local colunas = {
        { Titulo = "VITÓRIAS", Valor = tostring(vitorias) .. " (" .. taxa .. "%)", Cor = C.GoldLip },
        { Titulo = "PONTOS",   Valor = tostring(pontos),                          Cor = C.BlueLip },
        { Titulo = "APOIADO",  Valor = tostring(robux) .. " Robux",               Cor = C.GreenLip },
    }

    for i, col in ipairs(colunas) do
        local frameStat = Instance.new("Frame", containerMeuPerfil)
        frameStat.Size = UDim2.new(0.21, 0, 0.92, 0)
        frameStat.LayoutOrder = 2 + i
        frameStat.ZIndex = 83
        UITheme.ApplyCard(frameStat, { bg = C.Card, transparency = 0.04, borderThickness = 2 })
        local flexStat = Instance.new("UIFlexItem", frameStat)
        flexStat.FlexMode = Enum.UIFlexMode.Shrink

        local tLabel = Instance.new("TextLabel", frameStat)
        tLabel.Size = UDim2.new(1, -4, 0, 14)
        tLabel.Position = UDim2.new(0, 2, 0, 4)
        tLabel.BackgroundTransparency = 1
        tLabel.Text = col.Titulo
        tLabel.TextColor3 = C.InkMuted
        tLabel.Font = F.Compact
        tLabel.TextScaled = true
        tLabel.ZIndex = 84
        Instance.new("UITextSizeConstraint", tLabel).MaxTextSize = 10

        local vLabel = Instance.new("TextLabel", frameStat)
        vLabel.Size = UDim2.new(1, -4, 0, 22)
        vLabel.Position = UDim2.new(0, 2, 0, 20)
        vLabel.BackgroundTransparency = 1
        vLabel.Text = col.Valor
        vLabel.TextColor3 = col.Cor
        vLabel.Font = F.Title
        vLabel.TextScaled = true
        vLabel.ZIndex = 84
        Instance.new("UITextSizeConstraint", vLabel).MaxTextSize = 14
    end
end

-- Atualiza visual das abas
local function atualizarBotoesAbas()
    if not btnAbaVitorias or not btnAbaPontos or not btnAbaRobux then return end

    UITheme.SetButtonVariant(btnAbaVitorias, (abaAtual == "Vitorias") and "gold" or "neutral", (abaAtual == "Vitorias") and 0.04 or 0.14)
    UITheme.SetButtonVariant(btnAbaPontos,   (abaAtual == "Pontos")   and "gold" or "neutral", (abaAtual == "Pontos")   and 0.04 or 0.14)
    UITheme.SetButtonVariant(btnAbaRobux,    (abaAtual == "Robux")    and "gold" or "neutral", (abaAtual == "Robux")    and 0.04 or 0.14)
end

-- Carrega dados do servidor
function LeaderboardUI.CarregarDados(categoria)
    abaAtual = categoria or abaAtual
    atualizarBotoesAbas()

    versaoRequisicao += 1
    local meuIdRequisicao = versaoRequisicao

    limparLista()
    if containerLista then
        containerLista.CanvasPosition = Vector2.new(0, 0)
    end

    if textoStatusCarregando then
        textoStatusCarregando.Visible = true
        textoStatusCarregando.Text = "Carregando ranking global..."
    end

    task.spawn(function()
        local ok, resultado = pcall(function()
            return rfGetLeaderboard:InvokeServer(abaAtual)
        end)

        -- Se o usuário mudou de aba antes da resposta chegar, descarta
        if meuIdRequisicao ~= versaoRequisicao then
            return
        end

        if textoStatusCarregando then
            textoStatusCarregando.Visible = false
        end

        if ok and resultado then
            cacheLocalDados[abaAtual] = resultado.TopList or {}
            renderizarLista(resultado.TopList or {}, abaAtual)
            renderizarMeuPerfil(resultado.MeuDado or {})
        else
            warn("Falha ao buscar dados de Leaderboard:", resultado)
            if textoStatusCarregando then
                textoStatusCarregando.Visible = true
                textoStatusCarregando.Text = "Não foi possível carregar os dados. Tente novamente."
            end
        end
    end)
end

function LeaderboardUI.Abrir(categoria)
    if modalLeaderboard then
        modalLeaderboard.Visible = true
        LeaderboardUI.CarregarDados(categoria or abaAtual)
    end
end

function LeaderboardUI.Fechar()
    if modalLeaderboard then
        modalLeaderboard.Visible = false
    end
end

function LeaderboardUI.Alternar()
    if modalLeaderboard then
        if modalLeaderboard.Visible then
            LeaderboardUI.Fechar()
        else
            LeaderboardUI.Abrir()
        end
    end
end

function LeaderboardUI.DefinirVisibilidade(visivel)
    if btnLeaderboard then
        btnLeaderboard.Visible = visivel
    end
    if not visivel and modalLeaderboard then
        modalLeaderboard.Visible = false
    end
end

-- ====================================================================
-- MONTAGEM DA INTERFACE
-- ====================================================================

function LeaderboardUI.Inicializar(parentGui, containerMenu)
    -- 1. BOTÃO LATERAL PONTUDO NO TOPO ESQUERDO (SEM EMOJIS)
    if containerMenu then
        btnLeaderboard = UITheme.CreateSidebarButton(containerMenu, "BtnLeaderboard", "RANKING", C.Gold, 1, 41)
        btnLeaderboard.Activated:Connect(function()
            LeaderboardUI.Alternar()
        end)
    else
        btnLeaderboard = UITheme.CreateSidebarButton(parentGui, "BtnLeaderboard", "RANKING", C.Gold, 1, 40)
        btnLeaderboard.Size = UDim2.new(0, 102, 0, 38)

        local function recalcularPosicaoBotao()
            if not btnLeaderboard then return end
            local inset = GuiService:GetGuiInset()
            local alturaTopbar = math.max(inset.Y, 54)
            btnLeaderboard.Position = UDim2.new(0, 16, 0, alturaTopbar + 12)
        end

        recalcularPosicaoBotao()
        GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(recalcularPosicaoBotao)
        if workspace.CurrentCamera then
            workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(recalcularPosicaoBotao)
        end

        btnLeaderboard.Activated:Connect(function()
            LeaderboardUI.Alternar()
        end)
    end

    -- 2. PAINEL MODAL DO LEADERBOARD (Claro, meio transparente, pontudo)
    modalLeaderboard = Instance.new("Frame", parentGui)
    modalLeaderboard.Name = "ModalLeaderboard"
    modalLeaderboard.Size = UDim2.new(0.9, 0, 0.85, 0)
    modalLeaderboard.Position = UDim2.new(0.5, 0, 0.5, 0)
    modalLeaderboard.AnchorPoint = Vector2.new(0.5, 0.5)
    modalLeaderboard.Visible = false
    modalLeaderboard.ZIndex = 80

    UITheme.ApplyPanel(modalLeaderboard, {
        transparency = 0.12,
        borderThickness = 3,
    })

    local sizeCons = Instance.new("UISizeConstraint", modalLeaderboard)
    sizeCons.MaxSize = Vector2.new(580, 500)

    -- Header colorido
    local header = UITheme.CreateHeaderBar(modalLeaderboard, "RANKING GLOBAL", C.Gold, 52, 81)

    local btnFechar = Instance.new("TextButton", header)
    btnFechar.Name = "BtnFechar"
    btnFechar.Position = UDim2.new(1, -10, 0.5, -1)
    btnFechar.AnchorPoint = Vector2.new(1, 0.5)
    btnFechar.ZIndex = 83
    UITheme.StyleCloseButton(btnFechar, 34)
    btnFechar.Activated:Connect(function() LeaderboardUI.Fechar() end)

    -- Container de Abas
    local containerAbas = Instance.new("Frame", modalLeaderboard)
    containerAbas.Size = UDim2.new(1, -32, 0, 38)
    containerAbas.Position = UDim2.new(0, 16, 0, 62)
    containerAbas.BackgroundTransparency = 1
    containerAbas.ZIndex = 81

    local function criarBotaoAba(texto, xPos, cat)
        local btn = Instance.new("TextButton", containerAbas)
        btn.Size = UDim2.new(0.315, 0, 1, 0)
        btn.Position = UDim2.new(xPos, 0, 0, 0)
        btn.Text = texto
        btn.TextSize = 14
        btn.ZIndex = 82
        UITheme.StyleButton(btn, "neutral", { transparency = 0.14, borderThickness = 2 })

        btn.Activated:Connect(function()
            LeaderboardUI.CarregarDados(cat)
        end)
        return btn
    end

    btnAbaVitorias = criarBotaoAba("VITÓRIAS",   0.00,  "Vitorias")
    btnAbaPontos   = criarBotaoAba("PONTOS",     0.342, "Pontos")
    btnAbaRobux    = criarBotaoAba("APOIADORES", 0.685, "Robux")

    -- Texto Status / Loading
    textoStatusCarregando = Instance.new("TextLabel", modalLeaderboard)
    textoStatusCarregando.Size = UDim2.new(1, 0, 0, 30)
    textoStatusCarregando.Position = UDim2.new(0, 0, 0, 114)
    textoStatusCarregando.BackgroundTransparency = 1
    textoStatusCarregando.Text = "Carregando ranking global..."
    textoStatusCarregando.TextColor3 = C.InkMuted
    textoStatusCarregando.Font = F.Body
    textoStatusCarregando.TextSize = 15
    textoStatusCarregando.Visible = false
    textoStatusCarregando.ZIndex = 83

    -- Lista Deslizante (ScrollingFrame)
    containerLista = Instance.new("ScrollingFrame", modalLeaderboard)
    containerLista.Size = UDim2.new(1, -32, 1, -198)
    containerLista.Position = UDim2.new(0, 16, 0, 110)
    containerLista.BackgroundTransparency = 1
    containerLista.BorderSizePixel = 0
    containerLista.ScrollBarThickness = 6
    containerLista.ScrollBarImageColor3 = C.Border
    containerLista.AutomaticCanvasSize = Enum.AutomaticSize.Y
    containerLista.CanvasSize = UDim2.new(0, 0, 0, 0)
    containerLista.ZIndex = 81

    local layoutLista = Instance.new("UIListLayout", containerLista)
    layoutLista.Padding = UDim.new(0, 6)
    layoutLista.SortOrder = Enum.SortOrder.LayoutOrder
    local padLista = Instance.new("UIPadding", containerLista)
    padLista.PaddingLeft = UDim.new(0, 3)
    padLista.PaddingRight = UDim.new(0, 10)
    padLista.PaddingTop = UDim.new(0, 3)
    padLista.PaddingBottom = UDim.new(0, 4)

    -- Container do Rodapé: "Seu Desempenho"
    containerMeuPerfil = Instance.new("Frame", modalLeaderboard)
    containerMeuPerfil.Size = UDim2.new(1, -32, 0, 68)
    containerMeuPerfil.Position = UDim2.new(0, 16, 1, -78)
    containerMeuPerfil.ZIndex = 82
    UITheme.ApplyCard(containerMeuPerfil, {
        bg = C.PaperSoft,
        transparency = 0.08,
        borderThickness = 2,
    })
end

return LeaderboardUI
