local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataManager = require(script.Parent.DataManager)
local TokenBucket = require(script.Parent.Utils:WaitForChild("TokenBucket"))

local LeaderboardManager = {}
local bucketLeaderboard = TokenBucket.novo(4, 1.5)

-- OrderedDataStores para cada métrica competitiva
local ODS_Vitorias = DataStoreService:GetOrderedDataStore("Leaderboard_Vitorias_v1")
local ODS_Pontos   = DataStoreService:GetOrderedDataStore("Leaderboard_Pontos_v1")
local ODS_Robux    = DataStoreService:GetOrderedDataStore("Leaderboard_Robux_v1")

local cacheRanking = {
    Vitorias = {},
    Pontos = {},
    Robux = {}
}

local cacheNomes = {}
local pendentesSalvar = {}
local ultimoValorSalvoODS = {}
local ultimoTimestampSavePorChave = {}
local atualizandoRankings = false

local Eventos = ReplicatedStorage:WaitForChild("Events")
local rfGetLeaderboard = Eventos:WaitForChild("GetLeaderboardData")

-- Helper para buscar nome de usuário com cache
local function obterNomeJogador(userId)
    if cacheNomes[userId] then return cacheNomes[userId] end
    local jogadorOnline = Players:GetPlayerByUserId(userId)
    if jogadorOnline then
        cacheNomes[userId] = jogadorOnline.DisplayName or jogadorOnline.Name
        return cacheNomes[userId]
    end
    
    local ok, nome = pcall(function()
        return Players:GetNameFromUserIdAsync(userId)
    end)
    if ok and nome then
        cacheNomes[userId] = nome
        return nome
    end
    return "Jogador_" .. tostring(userId)
end

-- Coalesce alterações do jogador na fila debounced (evita rajadas de DataStore - P0-9)
function LeaderboardManager.AtualizarODSJogador(jogador, dados)
    if not jogador or not dados then return end
    local userId = tostring(jogador.UserId)
    
    pendentesSalvar[userId] = {
        UserId = userId,
        Vitorias = math.max(0, math.floor(tonumber(dados.Vitorias) or 0)),
        Pontos = math.max(0, math.floor(tonumber(dados.Pontos) or 0)),
        RobuxGasto = math.max(0, math.floor(tonumber(dados.RobuxGasto) or 0)),
    }
end

-- Salva apenas métricas alteradas no OrderedDataStore respeitando cooldown por chave
function LeaderboardManager.SalvarEntradaODS(chave, info)
    if not info then return false end
    local ultimo = ultimoValorSalvoODS[chave]
    local novoCache = ultimo and {
        Vitorias = ultimo.Vitorias,
        Pontos = ultimo.Pontos,
        RobuxGasto = ultimo.RobuxGasto,
    } or {}

    local function gravarCategoria(ods, campo, valorNovo)
        local valorAntigo = ultimo and ultimo[campo] or nil
        if valorAntigo == valorNovo then
            return true
        end
        if valorNovo <= 0 and valorAntigo == nil then
            return true
        end
        local ok, err = pcall(function()
            if valorNovo <= 0 then
                ods:RemoveAsync(chave)
            else
                ods:SetAsync(chave, valorNovo)
            end
        end)
        if not ok then
            warn("[LeaderboardManager] Erro ODS " .. campo .. ":", err)
            return false
        end
        novoCache[campo] = valorNovo
        return true
    end

    local okVit = gravarCategoria(ODS_Vitorias, "Vitorias", info.Vitorias or 0)
    local okPts = gravarCategoria(ODS_Pontos, "Pontos", info.Pontos or 0)
    local okRbx = gravarCategoria(ODS_Robux, "RobuxGasto", info.RobuxGasto or 0)

    ultimoValorSalvoODS[chave] = novoCache
    ultimoTimestampSavePorChave[chave] = os.clock()
    return okVit and okPts and okRbx
end

-- Processa fila pendente de atualização no OrderedDataStore com throttling seguro
local function processarFilaODS()
    local agora = os.clock()
    for userIdStr, info in pairs(pendentesSalvar) do
        local ultimoSave = ultimoTimestampSavePorChave[userIdStr] or 0
        if (agora - ultimoSave) >= 6 then
            pendentesSalvar[userIdStr] = nil
            local ok = LeaderboardManager.SalvarEntradaODS(userIdStr, info)
            if not ok then
                -- Reenfileira apenas se ainda não houver atualização mais nova
                if not pendentesSalvar[userIdStr] then
                    pendentesSalvar[userIdStr] = info
                end
            end
            task.wait(0.35)
        end
    end
end

-- Consulta os melhores do OrderedDataStore e atualiza o cache
local function carregarTopRanking(ods, categoria)
    local lista = {}
    local ok, pages = pcall(function()
        return ods:GetSortedAsync(false, 50, 1) -- Maiores primeiro, top 50, mínimo 1
    end)
    
    if ok and pages then
        local currentPage = pages:GetCurrentPage()
        for rank, entry in ipairs(currentPage) do
            local userId = tonumber(entry.key)
            if userId then
                local nome = obterNomeJogador(userId)
                table.insert(lista, {
                    Rank = rank,
                    UserId = userId,
                    Nome = nome,
                    Valor = entry.value
                })
            end
        end
    else
        warn("[LeaderboardManager] Falha ao consultar ranking " .. categoria .. ":", tostring(pages))
    end
    
    cacheRanking[categoria] = lista
end



function LeaderboardManager.AtualizarTodosRankings()
    if atualizandoRankings then return end
    atualizandoRankings = true
    local ok, err = pcall(function()
        carregarTopRanking(ODS_Vitorias, "Vitorias")
        task.wait(0.5)
        carregarTopRanking(ODS_Pontos, "Pontos")
        task.wait(0.5)
        carregarTopRanking(ODS_Robux, "Robux")
        
        LeaderboardManager.AtualizarQuadroFisico()
        task.spawn(function()
            LeaderboardManager.AtualizarPodio3D()
        end)
    end)
    atualizandoRankings = false
    if not ok then
        warn("[LeaderboardManager] Erro ao atualizar rankings:", tostring(err))
    end
end

-- ====================================================================
-- QUADRO FÍSICO NO MAPA (LOBBY SURFACEGUI)
-- ====================================================================

local surfaceGuiQuadro = nil
local frameListaQuadro = nil
local textoTituloQuadro = nil

function LeaderboardManager._ConfigurarQuadroNoMapa()
    -- Procura no Workspace por uma Part ou Model chamada "LeaderboardBoard"
    local boardObj = workspace:FindFirstChild("LeaderboardBoard", true)
    local boardPart = nil
    
    if boardObj then
        if boardObj:IsA("BasePart") then
            boardPart = boardObj
        elseif boardObj:IsA("Model") then
            boardPart = boardObj:FindFirstChild("DisplayPart") or boardObj.PrimaryPart or boardObj:FindFirstChildWhichIsA("BasePart")
        end
    end

    if not boardPart then
        -- Cria uma estrutura física elegante caso ainda não tenha sido colocada no mapa pelo desenvolvedor no Studio
        local pastaMesas = workspace:FindFirstChild("MesasFolder")
        local basePos = Vector3.new(0, 10, 30)
        if pastaMesas and #pastaMesas:GetChildren() > 0 then
            local primeiraMesa = pastaMesas:GetChildren()[1]
            if primeiraMesa:IsA("Model") and primeiraMesa.PrimaryPart then
                basePos = primeiraMesa.PrimaryPart.Position + Vector3.new(0, 8, 35)
            end
        end
        
        local modelo = Instance.new("Model")
        modelo.Name = "LeaderboardBoard"
        modelo.Parent = workspace
        
        boardPart = Instance.new("Part")
        boardPart.Name = "DisplayPart"
        boardPart.Size = Vector3.new(16, 12, 1)
        boardPart.Position = basePos
        boardPart.Anchored = true
        boardPart.Color = Color3.fromRGB(245, 245, 248)
        boardPart.Material = Enum.Material.SmoothPlastic
        boardPart.Parent = modelo
        modelo.PrimaryPart = boardPart
    else
        boardPart.Color = Color3.fromRGB(245, 245, 248)
        boardPart.Material = Enum.Material.SmoothPlastic
    end

    -- Se já tinha SurfaceGui anterior, limpa
    for _, child in ipairs(boardPart:GetChildren()) do
        if child:IsA("SurfaceGui") and child.Name == "LeaderboardSurfaceGui" then
            child:Destroy()
        end
    end

    surfaceGuiQuadro = Instance.new("SurfaceGui")
    surfaceGuiQuadro.Name = "LeaderboardSurfaceGui"
    surfaceGuiQuadro.Face = Enum.NormalId.Front
    surfaceGuiQuadro.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
    surfaceGuiQuadro.PixelsPerStud = 50
    surfaceGuiQuadro.LightInfluence = 0.15
    surfaceGuiQuadro.Brightness = 0.95

    local container = Instance.new("Frame")
    container.Size = UDim2.new(1, 0, 1, 0)
    container.BackgroundColor3 = Color3.fromRGB(252, 248, 238)
    container.BackgroundTransparency = 0.08
    container.BorderSizePixel = 0

    local strokeContainer = Instance.new("UIStroke")
    strokeContainer.Thickness = 6
    strokeContainer.Color = Color3.fromRGB(42, 36, 30)
    strokeContainer.LineJoinMode = Enum.LineJoinMode.Miter
    strokeContainer.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    strokeContainer.Parent = container

    -- Top Header (faixa amarela solar pontuda, sem emojis)
    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 82)
    header.BackgroundColor3 = Color3.fromRGB(255, 204, 54)
    header.BackgroundTransparency = 0.04
    header.BorderSizePixel = 0

    local linhaDivisoria = Instance.new("Frame")
    linhaDivisoria.Size = UDim2.new(1, 0, 0, 4)
    linhaDivisoria.Position = UDim2.new(0, 0, 1, -4)
    linhaDivisoria.BackgroundColor3 = Color3.fromRGB(42, 36, 30)
    linhaDivisoria.BorderSizePixel = 0
    linhaDivisoria.Parent = header

    textoTituloQuadro = Instance.new("TextLabel")
    textoTituloQuadro.Size = UDim2.new(1, -24, 1, -4)
    textoTituloQuadro.Position = UDim2.new(0, 12, 0, 0)
    textoTituloQuadro.BackgroundTransparency = 1
    textoTituloQuadro.Text = "TOP 10 VITÓRIAS - TRUCO PAULISTA"
    textoTituloQuadro.TextColor3 = Color3.fromRGB(40, 34, 28)
    textoTituloQuadro.Font = Enum.Font.FredokaOne
    textoTituloQuadro.TextScaled = true
    local tituloCons = Instance.new("UITextSizeConstraint")
    tituloCons.MaxTextSize = 34
    tituloCons.Parent = textoTituloQuadro
    textoTituloQuadro.Parent = header
    header.Parent = container

    -- Lista de jogadores do quadro
    frameListaQuadro = Instance.new("ScrollingFrame")
    frameListaQuadro.Size = UDim2.new(1, -36, 1, -104)
    frameListaQuadro.Position = UDim2.new(0, 18, 0, 92)
    frameListaQuadro.BackgroundTransparency = 1
    frameListaQuadro.BorderSizePixel = 0
    frameListaQuadro.ScrollBarThickness = 6
    frameListaQuadro.ScrollBarImageColor3 = Color3.fromRGB(42, 36, 30)
    frameListaQuadro.AutomaticCanvasSize = Enum.AutomaticSize.Y
    
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = frameListaQuadro

    local padQuadro = Instance.new("UIPadding")
    padQuadro.PaddingLeft = UDim.new(0, 4)
    padQuadro.PaddingRight = UDim.new(0, 12)
    padQuadro.PaddingTop = UDim.new(0, 4)
    padQuadro.PaddingBottom = UDim.new(0, 4)
    padQuadro.Parent = frameListaQuadro

    frameListaQuadro.Parent = container
    container.Parent = surfaceGuiQuadro
    surfaceGuiQuadro.Parent = boardPart
end

function LeaderboardManager.AtualizarQuadroFisico()
    if not frameListaQuadro then return end
    
    for _, filho in ipairs(frameListaQuadro:GetChildren()) do
        if not filho:IsA("UIListLayout") and not filho:IsA("UIPadding") then filho:Destroy() end
    end
    
    local topVitorias = cacheRanking.Vitorias or {}
    
    if #topVitorias == 0 then
        local lblVazio = Instance.new("TextLabel")
        lblVazio.Size = UDim2.new(1, 0, 0, 60)
        lblVazio.BackgroundTransparency = 1
        lblVazio.Text = "Aguardando primeiras vitórias registradas..."
        lblVazio.TextColor3 = Color3.fromRGB(98, 88, 76)
        lblVazio.Font = Enum.Font.Cartoon
        lblVazio.TextSize = 22
        lblVazio.Parent = frameListaQuadro
        return
    end

    for rank = 1, math.min(10, #topVitorias) do
        local item = topVitorias[rank]
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, 48)
        row.LayoutOrder = rank
        row.BorderSizePixel = 0
        row.BackgroundTransparency = 0.06
        
        -- Destaques claros pontudos estilo feito à mão
        local corBadge = Color3.fromRGB(244, 238, 224)
        if rank == 1 then
            row.BackgroundColor3 = Color3.fromRGB(255, 244, 198)
            corBadge = Color3.fromRGB(255, 204, 54)
        elseif rank == 2 then
            row.BackgroundColor3 = Color3.fromRGB(236, 242, 250)
            corBadge = Color3.fromRGB(178, 192, 212)
        elseif rank == 3 then
            row.BackgroundColor3 = Color3.fromRGB(250, 236, 220)
            corBadge = Color3.fromRGB(214, 142, 82)
        else
            row.BackgroundColor3 = (rank % 2 == 0) and Color3.fromRGB(255, 254, 249) or Color3.fromRGB(247, 242, 230)
        end

        local borda = Instance.new("UIStroke")
        borda.Thickness = 2.5
        borda.Color = Color3.fromRGB(42, 36, 30)
        borda.LineJoinMode = Enum.LineJoinMode.Miter
        borda.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        borda.Transparency = (rank <= 3) and 0 or 0.25
        borda.Parent = row

        local lblRank = Instance.new("TextLabel")
        lblRank.Size = UDim2.new(0, 62, 0, 34)
        lblRank.Position = UDim2.new(0, 10, 0.5, 0)
        lblRank.AnchorPoint = Vector2.new(0, 0.5)
        lblRank.BackgroundColor3 = corBadge
        lblRank.BorderSizePixel = 0
        lblRank.Text = "#" .. tostring(rank)
        lblRank.TextColor3 = Color3.fromRGB(40, 34, 28)
        lblRank.Font = Enum.Font.FredokaOne
        lblRank.TextSize = 22
        local strokeBadge = Instance.new("UIStroke")
        strokeBadge.Thickness = 2
        strokeBadge.Color = Color3.fromRGB(42, 36, 30)
        strokeBadge.LineJoinMode = Enum.LineJoinMode.Miter
        strokeBadge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        strokeBadge.Parent = lblRank
        lblRank.Parent = row

        local lblNome = Instance.new("TextLabel")
        lblNome.Size = UDim2.new(0.55, 0, 1, 0)
        lblNome.Position = UDim2.new(0, 86, 0, 0)
        lblNome.BackgroundTransparency = 1
        lblNome.Text = item.Nome
        lblNome.TextColor3 = Color3.fromRGB(40, 34, 28)
        lblNome.Font = Enum.Font.FredokaOne
        lblNome.TextSize = 22
        lblNome.TextXAlignment = Enum.TextXAlignment.Left
        lblNome.TextTruncate = Enum.TextTruncate.AtEnd
        lblNome.Parent = row

        local lblValor = Instance.new("TextLabel")
        lblValor.Size = UDim2.new(0.32, -18, 1, 0)
        lblValor.Position = UDim2.new(0.68, 0, 0, 0)
        lblValor.BackgroundTransparency = 1
        lblValor.Text = tostring(item.Valor) .. " vitórias"
        lblValor.TextColor3 = Color3.fromRGB(184, 120, 14)
        lblValor.Font = Enum.Font.FredokaOne
        lblValor.TextSize = 22
        lblValor.TextXAlignment = Enum.TextXAlignment.Right
        lblValor.Parent = row

        row.Parent = frameListaQuadro
    end
end

-- ====================================================================
-- PÓDIO 3D DO TOP 3 GLOBAL (AVATARES REAIS DE Leaderboard_Vitorias_v1)
-- ====================================================================

local ANIMACOES_PODIO_R15 = {
    [1] = "rbxassetid://507770677", -- Cheer (1º lugar)
    [2] = "rbxassetid://507766388", -- Idle (2º lugar)
    [3] = "rbxassetid://507766388", -- Idle (3º lugar)
}

local estadoPodioAtual = {} -- [rank] = { UserId = number?, Nome = string?, Valor = number? }
local versaoPodio = 0

local function atualizarPlacaPedestal(pedestal, nomeTexto, vitoriasTexto)
    if not pedestal then return end
    local placa = pedestal:FindFirstChild("Placa")
    local gui = placa and placa:FindFirstChild("PlacaPodioGui")
    local container = gui and gui:FindFirstChild("Container")
    if not container then return end

    local lblNome = container:FindFirstChild("LblNome")
    if lblNome and lblNome:IsA("TextLabel") then
        lblNome.Text = nomeTexto
    end
    local lblVit = container:FindFirstChild("LblVitorias")
    if lblVit and lblVit:IsA("TextLabel") then
        lblVit.Text = vitoriasTexto
    end
end

local function obterDescricaoAvatarSegura(userId)
    if type(userId) == "number" and userId > 0 then
        local ok, desc = pcall(function()
            return Players:GetHumanoidDescriptionFromUserIdAsync(userId)
        end)
        if ok and desc then
            return desc
        end
    end
    return Instance.new("HumanoidDescription")
end

local function posicionarAvatarNoPedestal(modeloAvatar, pontoCF)
    local hrp = modeloAvatar:FindFirstChild("HumanoidRootPart")
    local humanoide = modeloAvatar:FindFirstChildOfClass("Humanoid")

    local alturaPe = 3.0
    if hrp and humanoide and humanoide.HipHeight > 0.1 then
        alturaPe = humanoide.HipHeight + (hrp.Size.Y * 0.5)
    else
        local bboxCF, bboxSize = modeloAvatar:GetBoundingBox()
        local refY = hrp and hrp.Position.Y or bboxCF.Position.Y
        alturaPe = math.max(refY - (bboxCF.Position.Y - bboxSize.Y * 0.5), 2.5)
    end

    local destinoCF = pontoCF * CFrame.new(0, alturaPe, 0)
    if hrp then
        hrp.PivotOffset = CFrame.identity
        modeloAvatar.PrimaryPart = hrp
        modeloAvatar:PivotTo(destinoCF)
    else
        modeloAvatar:PivotTo(destinoCF)
    end
end

local function aplicarAnimacaoPodio(modeloAvatar, rank)
    local humanoide = modeloAvatar:FindFirstChildOfClass("Humanoid")
    if not humanoide then return end

    local animator = humanoide:FindFirstChildOfClass("Animator")
    if not animator then
        animator = Instance.new("Animator")
        animator.Parent = humanoide
    end

    local animId = ANIMACOES_PODIO_R15[rank] or ANIMACOES_PODIO_R15[2]
    local anim = Instance.new("Animation")
    anim.Name = "PodioAnim"
    anim.AnimationId = animId
    anim.Parent = modeloAvatar

    local ok, track = pcall(function()
        local tr = animator:LoadAnimation(anim)
        tr.Priority = (rank == 1) and Enum.AnimationPriority.Action or Enum.AnimationPriority.Idle
        tr.Looped = true
        tr:Play()
        return tr
    end)
    if not ok then
        warn("[LeaderboardManager] Falha ao tocar animação do pódio rank " .. tostring(rank) .. ":", tostring(track))
    end
end

function LeaderboardManager.AtualizarPodio3D()
    local podio = workspace:FindFirstChild("PodioTop3", true)
    if not podio then return end

    versaoPodio += 1
    local minhaVersao = versaoPodio

    local pastaAvatares = podio:FindFirstChild("AvataresTop3")
    if not pastaAvatares then
        pastaAvatares = Instance.new("Folder")
        pastaAvatares.Name = "AvataresTop3"
        pastaAvatares.Parent = podio
    end

    local topVitorias = cacheRanking.Vitorias or {}

    for rank = 1, 3 do
        if minhaVersao ~= versaoPodio then return end

        local pedestal = podio:FindFirstChild("Pedestal" .. tostring(rank))
        local pontoAvatar = pedestal and pedestal:FindFirstChild("PontoAvatar")
        local item = topVitorias[rank]
        local nomeModelo = "AvatarRank" .. tostring(rank)

        if not item then
            atualizarPlacaPedestal(pedestal, "Vaga Aberta", "— vitórias")
            local antigo = pastaAvatares:FindFirstChild(nomeModelo)
            if antigo then antigo:Destroy() end
            estadoPodioAtual[rank] = nil
        else
            local sufixoVit = (item.Valor == 1) and " vitória" or " vitórias"
            atualizarPlacaPedestal(pedestal, item.Nome, tostring(item.Valor) .. sufixoVit)

            local anterior = estadoPodioAtual[rank]
            local jaExiste = pastaAvatares:FindFirstChild(nomeModelo) ~= nil

            -- Só recria o modelo 3D se o UserId mudou ou se o avatar ainda não foi instanciado
            if (not jaExiste) or (not anterior) or (anterior.UserId ~= item.UserId) then
                local desc = obterDescricaoAvatarSegura(item.UserId)
                local okModelo, modeloAvatar = pcall(function()
                    return Players:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
                end)

                if minhaVersao ~= versaoPodio then
                    if okModelo and modeloAvatar then modeloAvatar:Destroy() end
                    return
                end

                if okModelo and modeloAvatar and pontoAvatar then
                    local antigo = pastaAvatares:FindFirstChild(nomeModelo)
                    if antigo then antigo:Destroy() end

                    modeloAvatar.Name = nomeModelo
                    modeloAvatar.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

                    -- Remove quaisquer scripts internos e desativa colisão/queries para impedir empurrões e custo espacial
                    for _, descPart in ipairs(modeloAvatar:GetDescendants()) do
                        if descPart:IsA("BaseScript") then
                            descPart:Destroy()
                        elseif descPart:IsA("BasePart") then
                            descPart.CanCollide = false
                            descPart.CanTouch = false
                            descPart.CanQuery = false
                            descPart.Anchored = (descPart.Name == "HumanoidRootPart")
                        end
                    end

                    local humanoide = modeloAvatar:FindFirstChildOfClass("Humanoid")
                    if humanoide then
                        humanoide.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
                        humanoide.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
                        pcall(function() humanoide.EvaluateStateMachine = false end)
                    end

                    modeloAvatar.Parent = pastaAvatares
                    posicionarAvatarNoPedestal(modeloAvatar, pontoAvatar.CFrame)
                    aplicarAnimacaoPodio(modeloAvatar, rank)

                    estadoPodioAtual[rank] = {
                        UserId = item.UserId,
                        Nome = item.Nome,
                        Valor = item.Valor,
                    }
                elseif not okModelo then
                    warn("[LeaderboardManager] Falha ao criar avatar 3D do pódio rank " .. rank .. ":", tostring(modeloAvatar))
                end
            else
                estadoPodioAtual[rank].Nome = item.Nome
                estadoPodioAtual[rank].Valor = item.Valor
            end
        end
    end
end

-- ====================================================================
-- ATENDIMENTO DE REDE (CLIENT REQUESTS)
-- ====================================================================

rfGetLeaderboard.OnServerInvoke = function(jogador, categoria)
    if not bucketLeaderboard:Consumir(jogador) then
        return {
            Categoria = "Vitorias",
            TopList = cacheRanking.Vitorias or {},
            MeuDado = {},
        }
    end
    local cat = (typeof(categoria) == "string") and categoria or "Vitorias"
    if not cacheRanking[cat] then cat = "Vitorias" end
    
    local dadosJogador = DataManager.ObterDados(jogador) or {}
    
    return {
        Categoria = cat,
        TopList = cacheRanking[cat] or {},
        MeuDado = {
            Pontos = dadosJogador.Pontos or 0,
            Vitorias = dadosJogador.Vitorias or 0,
            Derrotas = dadosJogador.Derrotas or 0,
            PartidasJogadas = dadosJogador.PartidasJogadas or 0,
            RobuxGasto = dadosJogador.RobuxGasto or 0
        }
    }
end

-- ====================================================================
-- INICIALIZAÇÃO E LOOPS
-- ====================================================================

function LeaderboardManager.Inicializar()
    -- Vincula callback de alteração de dados no DataManager
    DataManager.OnStatChanged = function(jogador, dados)
        LeaderboardManager.AtualizarODSJogador(jogador, dados)
    end

    -- Registra jogadores que já estejam online
    for _, jog in ipairs(Players:GetPlayers()) do
        local dados = DataManager.ObterDados(jog)
        if dados then
            LeaderboardManager.AtualizarODSJogador(jog, dados)
        end
    end

    LeaderboardManager._ConfigurarQuadroNoMapa()

    -- Primeira carga
    task.spawn(function()
        task.wait(1)
        LeaderboardManager.AtualizarTodosRankings()
    end)

    -- Loop de persistência periódica de ODS (30s)
    task.spawn(function()
        while true do
            task.wait(30)
            processarFilaODS()
        end
    end)

    -- Loop de atualização do ranking a cada 60 segundos
    task.spawn(function()
        while true do
            task.wait(60)
            LeaderboardManager.AtualizarTodosRankings()
        end
    end)
end

LeaderboardManager.Inicializar()

return LeaderboardManager
