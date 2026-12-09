local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")
local SocialService     = game:GetService("SocialService")
local GuiService        = game:GetService("GuiService")

local Eventos = ReplicatedStorage:WaitForChild("Events")
local UITheme = require(script.Parent:WaitForChild("UITheme"))
local CameraManager = require(script.Parent:WaitForChild("CameraManager"))

local LobbyUI = {}

local C = UITheme.Colors
local F = UITheme.Fonts

local matchmakingEvent = nil
local getRoomsDataFunc = nil

local barraLobby = nil
local btnJogarAgora = nil
local btnAbrirSalas = nil
local btnConvidarAmigos = nil
local painelEsperaMesa = nil
local btnTrocarDupla = nil
local btnCompletarBots = nil
local btnConvidarMesa = nil
local btnSairMesaEspera = nil
local btnSairEspectador = nil
local modalSalas = nil
local listaSalasFrame = nil
local lblStatusSalas = nil
local inputCodigoSala = nil
local inputNomeSala = nil
local bannerToast = nil
local lblToast = nil
local strokeToast = nil
local faixaToast = nil
local pillCodigoSala = nil
local lblCodigoSala = nil

local botoesFiltro = {}
local filtroAtual = "Todas"
local salasCache = {}
local estaSentado = false
local buscandoQuickPlay = false
local toastToken = 0

local function corPorModo(sala)
    if sala.Privada then return C.Gold end
    if sala.Modo == "SOLO 1v3" then return C.Blue end
    if sala.Modo == "DUPLA 2v2" then return C.Purple end
    if sala.Modo == "TRIO 3v1" then return C.Teal end
    return C.Green
end

local function mostrarToast(mensagem, tipo)
    if not bannerToast or not lblToast or not strokeToast then return end
    toastToken += 1
    local meuToken = toastToken

    local cor = C.Gold
    if tipo == "sucesso" then
        cor = C.Green
    elseif tipo == "erro" then
        cor = C.Red
    end

    lblToast.Text = tostring(mensagem or "")
    strokeToast.Color = C.Border
    if faixaToast then
        faixaToast.BackgroundColor3 = cor
        faixaToast.BackgroundTransparency = 0
    end
    bannerToast.Visible = true
    bannerToast.BackgroundTransparency = 0.10
    lblToast.TextTransparency = 0

    task.delay(3.5, function()
        if toastToken ~= meuToken or not bannerToast then return end
        local t1 = TweenService:Create(bannerToast, TweenInfo.new(0.35), { BackgroundTransparency = 1 })
        local t2 = TweenService:Create(lblToast, TweenInfo.new(0.35), { TextTransparency = 1 })
        if faixaToast then
            TweenService:Create(faixaToast, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
        end
        t1:Play()
        t2:Play()
        t1.Completed:Connect(function()
            if toastToken == meuToken and bannerToast then
                bannerToast.Visible = false
            end
        end)
    end)
end

function LobbyUI.ExibirCodigoPrivado(codigo)
    if not pillCodigoSala or not lblCodigoSala then return end
    if codigo and tostring(codigo) ~= "" then
        lblCodigoSala.Text = "MESA PRIVADA  |  CÓDIGO: " .. tostring(codigo)
        pillCodigoSala.Visible = true
    else
        pillCodigoSala.Visible = false
    end
end

function LobbyUI.OcultarCodigoPrivado()
    if pillCodigoSala then
        pillCodigoSala.Visible = false
    end
end

local function atualizarVisualFiltros()
    for chave, btn in pairs(botoesFiltro) do
        local ativo = (chave == filtroAtual)
        UITheme.SetButtonVariant(btn, ativo and "gold" or "neutral", ativo and 0.04 or 0.14)
    end
end

local function limparListaSalas()
    if not listaSalasFrame then return end
    for _, filho in ipairs(listaSalasFrame:GetChildren()) do
        if not filho:IsA("UIListLayout") and not filho:IsA("UIPadding") then
            filho:Destroy()
        end
    end
end

local function salaPassaFiltro(sala)
    if filtroAtual == "PvP" then
        return not sala.UsaBots
    elseif filtroAtual == "PvE" then
        return sala.UsaBots == true
    end
    return true
end

local function renderizarSalas(lista)
    salasCache = lista or salasCache or {}
    if not listaSalasFrame then return end
    limparListaSalas()

    local exibidas = 0
    for idx, sala in ipairs(salasCache) do
        if salaPassaFiltro(sala) then
            exibidas += 1
            local corModo = corPorModo(sala)

            local row = Instance.new("Frame")
            row.Name = "Sala_" .. tostring(sala.Id)
            row.Size = UDim2.new(1, 0, 0, 62)
            row.LayoutOrder = idx
            row.ZIndex = 82
            row.Parent = listaSalasFrame

            UITheme.ApplyCard(row, {
                bg = (exibidas % 2 == 0) and C.CardAlt or C.Card,
                transparency = 0.08,
                borderThickness = 2,
                borderColor = C.Border,
                borderTransparency = sala.TemVaga and 0 or 0.35,
            })

            local faixaModo = Instance.new("Frame")
            faixaModo.Name = "FaixaModo"
            faixaModo.Size = UDim2.new(0, 6, 1, 0)
            faixaModo.Position = UDim2.new(0, 0, 0, 0)
            faixaModo.BackgroundColor3 = corModo
            faixaModo.BorderSizePixel = 0
            faixaModo.ZIndex = 83
            faixaModo.Parent = row

            local camVP = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.X or 1280
            local estreito = camVP < 480

            local badge = Instance.new("TextLabel")
            badge.Name = "BadgeModo"
            badge.Size = UDim2.new(0, estreito and 68 or 92, 0, 26)
            badge.Position = UDim2.new(0, 12, 0.5, 0)
            badge.AnchorPoint = Vector2.new(0, 0.5)
            badge.Text = sala.ModoBadge or sala.Modo or "PVP 4P"
            badge.TextScaled = true
            badge.ZIndex = 83
            badge.Parent = row
            UITheme.StyleBadge(badge, corModo, nil, 2)
            Instance.new("UITextSizeConstraint", badge).MaxTextSize = 12

            local xInfo = estreito and 88 or 114
            local larguraBotao = estreito and 78 or 94
            local recuoDireito = xInfo + larguraBotao + 18

            local lblNome = Instance.new("TextLabel")
            lblNome.Name = "LblNome"
            lblNome.Size = UDim2.new(1, -recuoDireito, 0, 22)
            lblNome.Position = UDim2.new(0, xInfo, 0, 8)
            lblNome.BackgroundTransparency = 1
            lblNome.Text = sala.NomeExibicao or sala.Nome
            lblNome.TextColor3 = C.Ink
            lblNome.Font = F.Title
            lblNome.TextSize = estreito and 14 or 16
            lblNome.TextXAlignment = Enum.TextXAlignment.Left
            lblNome.TextTruncate = Enum.TextTruncate.AtEnd
            lblNome.ZIndex = 83
            lblNome.Parent = row

            -- Status / Vagas / Placar ao vivo (sem emojis)
            local subTexto = ""
            local corSub = C.InkMuted
            if sala.Estado == "WAITING" then
                local livres = math.max(0, (sala.MaxJogadores or 4) - (sala.Ocupados or 0))
                local sufixo = (livres == 1) and "1 vaga" or (tostring(livres) .. " vagas")
                subTexto = string.format("%d/%d lugares  |  %s", sala.Ocupados or 0, sala.MaxJogadores or 4, sufixo)
                if sala.Privada then
                    subTexto = subTexto .. "  |  Privada"
                    corSub = C.GoldLip
                elseif not sala.UsaBots and (sala.Humanos or 0) > 0 then
                    corSub = C.GreenLip
                end
            elseif sala.Estado == "COUNTDOWN" then
                subTexto = "Iniciando partida... (4/4)"
                corSub = C.GoldLip
            else
                subTexto = string.format("Em jogo  |  Placar %d x %d", sala.PlacarA or 0, sala.PlacarB or 0)
                if (sala.BotsTemporarios or 0) > 0 then
                    subTexto = subTexto .. "  |  Bot Sub"
                end
                corSub = C.GoldLip
            end

            local lblSub = Instance.new("TextLabel")
            lblSub.Name = "LblSub"
            lblSub.Size = UDim2.new(1, -recuoDireito, 0, 20)
            lblSub.Position = UDim2.new(0, xInfo, 0, 33)
            lblSub.BackgroundTransparency = 1
            lblSub.Text = subTexto
            lblSub.TextColor3 = corSub
            lblSub.Font = F.Body
            lblSub.TextSize = estreito and 12 or 13
            lblSub.TextXAlignment = Enum.TextXAlignment.Left
            lblSub.TextTruncate = Enum.TextTruncate.AtEnd
            lblSub.ZIndex = 83
            lblSub.Parent = row

            local btnEntrar = Instance.new("TextButton")
            btnEntrar.Name = "BtnEntrar"
            btnEntrar.Size = UDim2.new(0, larguraBotao, 0, 36)
            btnEntrar.Position = UDim2.new(1, -10, 0.5, 0)
            btnEntrar.AnchorPoint = Vector2.new(1, 0.5)
            btnEntrar.TextSize = estreito and 12 or 13
            btnEntrar.ZIndex = 84
            btnEntrar.Parent = row

            if sala.TemVaga then
                if sala.Privada then
                    btnEntrar.Text = "CÓDIGO"
                    UITheme.StyleButton(btnEntrar, "gold", { transparency = 0.04, borderThickness = 2 })
                    btnEntrar.Activated:Connect(function()
                        local codigo = inputCodigoSala and inputCodigoSala.Text or ""
                        codigo = codigo:gsub("%s+", "")
                        if codigo == "" then
                            mostrarToast("Digite o código de 4 dígitos no campo acima para entrar.", "info")
                            if inputCodigoSala then inputCodigoSala:CaptureFocus() end
                            return
                        end
                        if matchmakingEvent then
                            matchmakingEvent:FireServer("EntrarMesa", sala.Nome, codigo)
                        end
                    end)
                else
                    btnEntrar.Text = "ENTRAR"
                    UITheme.StyleButton(btnEntrar, "green", { transparency = 0.04, borderThickness = 2 })
                    btnEntrar.Activated:Connect(function()
                        if matchmakingEvent then
                            matchmakingEvent:FireServer("EntrarMesa", sala.Nome)
                        end
                    end)
                end
            else
                if sala.Estado ~= "WAITING" then
                    btnEntrar.Text = "ASSISTIR"
                    UITheme.StyleButton(btnEntrar, "blue", { transparency = 0.04, borderThickness = 2 })
                    btnEntrar.Activated:Connect(function()
                        local pastaMesas = workspace:FindFirstChild("MesasFolder")
                        local mesaAlvo = pastaMesas and pastaMesas:FindFirstChild(sala.Nome)
                        if mesaAlvo and CameraManager.AtivarModoEspectador(mesaAlvo) then
                            LobbyUI.FecharSalas()
                            if barraLobby then barraLobby.Visible = false end
                            if btnSairEspectador then btnSairEspectador.Visible = true end
                            mostrarToast("Modo espectador: " .. tostring(sala.NomeExibicao or sala.Nome), "info")
                        else
                            mostrarToast("Não foi possível assistir esta mesa agora.", "erro")
                        end
                    end)
                else
                    btnEntrar.Text = "LOTADA"
                    btnEntrar.Active = false
                    UITheme.StyleButton(btnEntrar, "disabled", {
                        transparency = 0.12,
                        borderThickness = 2,
                        noFeedback = true,
                    })
                end
            end
        end
    end

    if lblStatusSalas then
        lblStatusSalas.Visible = (exibidas == 0)
        if exibidas == 0 then
            lblStatusSalas.Text = "Nenhuma mesa encontrada neste filtro."
        end
    end
end

function LobbyUI.AtualizarSalas()
    if not getRoomsDataFunc then return end
    if lblStatusSalas then
        lblStatusSalas.Visible = true
        lblStatusSalas.Text = "Atualizando mesas..."
    end

    task.spawn(function()
        local ok, lista = pcall(function()
            return getRoomsDataFunc:InvokeServer()
        end)
        if ok and type(lista) == "table" then
            renderizarSalas(lista)
        else
            if lblStatusSalas then
                lblStatusSalas.Visible = true
                lblStatusSalas.Text = "Não foi possível carregar as mesas."
            end
        end
    end)
end

function LobbyUI.AbrirSalas()
    if estaSentado or not modalSalas then return end
    modalSalas.Visible = true
    LobbyUI.AtualizarSalas()
end

function LobbyUI.FecharSalas()
    if modalSalas then
        modalSalas.Visible = false
    end
end

function LobbyUI.AlternarSalas()
    if not modalSalas then return end
    if modalSalas.Visible then
        LobbyUI.FecharSalas()
    else
        LobbyUI.AbrirSalas()
    end
end

function LobbyUI.DefinirSentado(sentado)
    estaSentado = sentado == true
    if estaSentado then
        CameraManager.DesativarModoEspectador()
        if btnSairEspectador then btnSairEspectador.Visible = false end
    end
    if barraLobby then
        barraLobby.Visible = not estaSentado and not CameraManager.EstaEspectando()
    end
    if not estaSentado and painelEsperaMesa then
        painelEsperaMesa.Visible = false
    end
    if estaSentado then
        LobbyUI.FecharSalas()
    else
        LobbyUI.OcultarCodigoPrivado()
    end
end

function LobbyUI.DefinirEstadoEsperaMesa(emEspera, ehPvP)
    if not painelEsperaMesa then return end
    painelEsperaMesa.Visible = (estaSentado and emEspera == true)
    if btnCompletarBots then
        btnCompletarBots.Visible = (ehPvP == true)
    end
end

local function enviarConviteAmigos()
    local jogador = Players.LocalPlayer
    if not jogador then return end
    task.spawn(function()
        local okCan, pode = pcall(function()
            return SocialService:CanSendGameInviteAsync(jogador)
        end)
        if okCan and pode then
            pcall(function()
                SocialService:PromptGameInvite(jogador)
            end)
        else
            mostrarToast("Convites não disponíveis nesta conta/plataforma.", "info")
        end
    end)
end

function LobbyUI.Inicializar(painelTela)
    -- ==========================================
    -- 1. BARRA DE AÇÕES DO LOBBY ("JOGAR AGORA" + "MESAS")
    -- ==========================================
    barraLobby = Instance.new("Frame")
    barraLobby.Name = "BarraLobbyQuickPlay"
    barraLobby.Size = UDim2.new(0, 356, 0, 56)
    barraLobby.Position = UDim2.new(0.5, 0, 1, -24)
    barraLobby.AnchorPoint = Vector2.new(0.5, 1)
    barraLobby.BackgroundTransparency = 1
    barraLobby.ZIndex = 45
    barraLobby.Parent = painelTela

    local layoutBarra = Instance.new("UIListLayout", barraLobby)
    layoutBarra.FillDirection = Enum.FillDirection.Horizontal
    layoutBarra.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layoutBarra.VerticalAlignment = Enum.VerticalAlignment.Center
    layoutBarra.Padding = UDim.new(0, 12)

    -- Botão Principal: JOGAR AGORA (Quick Play)
    btnJogarAgora = Instance.new("TextButton")
    btnJogarAgora.Name = "BtnJogarAgora"
    btnJogarAgora.Size = UDim2.new(0, 214, 0, 52)
    btnJogarAgora.Text = "JOGAR AGORA"
    btnJogarAgora.TextSize = 20
    btnJogarAgora.LayoutOrder = 1
    btnJogarAgora.ZIndex = 46
    btnJogarAgora.Parent = barraLobby

    UITheme.StyleButton(btnJogarAgora, "green", {
        transparency = 0.04,
        borderThickness = 3,
    })

    btnJogarAgora.Activated:Connect(function()
        if buscandoQuickPlay or not matchmakingEvent then return end
        buscandoQuickPlay = true
        btnJogarAgora.Text = "BUSCANDO..."
        UITheme.SetButtonVariant(btnJogarAgora, "gold", 0.04)
        matchmakingEvent:FireServer("QuickPlay")
        task.delay(2.5, function()
            if buscandoQuickPlay then
                buscandoQuickPlay = false
                if btnJogarAgora then
                    btnJogarAgora.Text = "JOGAR AGORA"
                    UITheme.SetButtonVariant(btnJogarAgora, "green", 0.04)
                end
            end
        end)
    end)

    -- Botão Secundário: MESAS (Matchmaking / Mesas Públicas e Privadas)
    btnAbrirSalas = Instance.new("TextButton")
    btnAbrirSalas.Name = "BtnMesas"
    btnAbrirSalas.Size = UDim2.new(0, 126, 0, 52)
    btnAbrirSalas.Text = "MESAS"
    btnAbrirSalas.TextSize = 18
    btnAbrirSalas.LayoutOrder = 2
    btnAbrirSalas.ZIndex = 46
    btnAbrirSalas.Parent = barraLobby

    UITheme.StyleButton(btnAbrirSalas, "gold", {
        transparency = 0.06,
        borderThickness = 3,
    })

    btnAbrirSalas.Activated:Connect(function()
        LobbyUI.AlternarSalas()
    end)

    btnConvidarAmigos = Instance.new("TextButton")
    btnConvidarAmigos.Name = "BtnConvidarAmigos"
    btnConvidarAmigos.Size = UDim2.new(0, 118, 0, 52)
    btnConvidarAmigos.Text = "CONVIDAR"
    btnConvidarAmigos.TextSize = 16
    btnConvidarAmigos.LayoutOrder = 3
    btnConvidarAmigos.ZIndex = 46
    btnConvidarAmigos.Parent = barraLobby
    UITheme.StyleButton(btnConvidarAmigos, "blue", {
        transparency = 0.06,
        borderThickness = 3,
    })
    btnConvidarAmigos.Activated:Connect(enviarConviteAmigos)

    -- Barra rápida exibida enquanto o jogador aguarda na mesa em WAITING (Social + Completar com Bots)
    painelEsperaMesa = Instance.new("Frame")
    painelEsperaMesa.Name = "PainelEsperaMesa"
    painelEsperaMesa.Size = UDim2.new(0.92, 0, 0, 44)
    painelEsperaMesa.Position = UDim2.new(0.5, 0, 1, -24)
    painelEsperaMesa.AnchorPoint = Vector2.new(0.5, 1)
    painelEsperaMesa.BackgroundTransparency = 1
    painelEsperaMesa.Visible = false
    painelEsperaMesa.ZIndex = 46
    painelEsperaMesa.Parent = painelTela

    local layoutEspera = Instance.new("UIListLayout", painelEsperaMesa)
    layoutEspera.FillDirection = Enum.FillDirection.Horizontal
    layoutEspera.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layoutEspera.VerticalAlignment = Enum.VerticalAlignment.Center
    layoutEspera.Padding = UDim.new(0, 8)

    local function criarBtnEspera(nome, texto, largura, variante, aoClicar)
        local b = Instance.new("TextButton")
        b.Name = nome
        b.Size = UDim2.new(0, largura, 0, 40)
        b.Text = texto
        b.TextSize = 13
        b.ZIndex = 47
        b.Parent = painelEsperaMesa
        UITheme.StyleButton(b, variante, { transparency = 0.06, borderThickness = 2.5 })
        b.Activated:Connect(aoClicar)
        return b
    end

    btnTrocarDupla = criarBtnEspera("BtnTrocarDupla", "TROCAR DUPLA", 132, "gold", function()
        if matchmakingEvent then matchmakingEvent:FireServer("TrocarDupla") end
    end)
    btnCompletarBots = criarBtnEspera("BtnCompletarBots", "COMPLETAR C/ BOTS", 156, "green", function()
        if matchmakingEvent then matchmakingEvent:FireServer("CompletarComBots") end
    end)
    btnConvidarMesa = criarBtnEspera("BtnConvidarMesa", "CONVIDAR", 104, "blue", enviarConviteAmigos)
    btnSairMesaEspera = criarBtnEspera("BtnSairMesaEspera", "SAIR", 78, "red", function()
        if matchmakingEvent then matchmakingEvent:FireServer("SairMesa") end
    end)

    btnSairEspectador = Instance.new("TextButton")
    btnSairEspectador.Name = "BtnSairEspectador"
    btnSairEspectador.Size = UDim2.new(0, 238, 0, 46)
    btnSairEspectador.Position = UDim2.new(0.5, 0, 1, -24)
    btnSairEspectador.AnchorPoint = Vector2.new(0.5, 1)
    btnSairEspectador.Text = "SAIR DO MODO ESPECTADOR"
    btnSairEspectador.TextSize = 14
    btnSairEspectador.Visible = false
    btnSairEspectador.ZIndex = 60
    btnSairEspectador.Parent = painelTela
    UITheme.StyleButton(btnSairEspectador, "red", { transparency = 0.04, borderThickness = 2.5 })
    btnSairEspectador.Activated:Connect(function()
        CameraManager.DesativarModoEspectador()
        btnSairEspectador.Visible = false
        if barraLobby then barraLobby.Visible = not estaSentado end
    end)

    -- ==========================================
    -- 2. BANNER TOAST & TAG DE CÓDIGO PRIVADO (PONTUDOS E CLAROS)
    -- ==========================================
    local insetTop = math.max(GuiService:GetGuiInset().Y, 54)
    bannerToast = Instance.new("Frame")
    bannerToast.Name = "BannerToastMatchmaking"
    bannerToast.Size = UDim2.new(0, 400, 0, 44)
    bannerToast.Position = UDim2.new(0.5, 0, 0, insetTop + 10)
    bannerToast.AnchorPoint = Vector2.new(0.5, 0)
    bannerToast.Visible = false
    bannerToast.ZIndex = 120
    bannerToast.Parent = painelTela

    strokeToast = UITheme.ApplyHud(bannerToast, {
        bg = C.Paper,
        transparency = 0.10,
        borderThickness = 2.5,
    })

    faixaToast = Instance.new("Frame", bannerToast)
    faixaToast.Name = "FaixaToast"
    faixaToast.Size = UDim2.new(0, 8, 1, 0)
    faixaToast.Position = UDim2.new(0, 0, 0, 0)
    faixaToast.BackgroundColor3 = C.Gold
    faixaToast.BorderSizePixel = 0
    faixaToast.ZIndex = 121

    lblToast = Instance.new("TextLabel")
    lblToast.Size = UDim2.new(1, -24, 1, 0)
    lblToast.Position = UDim2.new(0, 16, 0, 0)
    lblToast.BackgroundTransparency = 1
    lblToast.TextColor3 = C.Ink
    lblToast.Font = F.Title
    lblToast.TextSize = 15
    lblToast.TextTruncate = Enum.TextTruncate.AtEnd
    lblToast.ZIndex = 121
    lblToast.Parent = bannerToast

    pillCodigoSala = Instance.new("Frame")
    pillCodigoSala.Name = "PillCodigoSalaPrivada"
    pillCodigoSala.Size = UDim2.new(0, 290, 0, 36)
    pillCodigoSala.Position = UDim2.new(0.5, 0, 0, insetTop + 44)
    pillCodigoSala.AnchorPoint = Vector2.new(0.5, 0)
    pillCodigoSala.Visible = false
    pillCodigoSala.ZIndex = 95
    pillCodigoSala.Parent = painelTela

    UITheme.ApplyHud(pillCodigoSala, {
        bg = C.GoldSoft,
        transparency = 0.08,
        borderThickness = 2.5,
    })

    lblCodigoSala = Instance.new("TextLabel")
    lblCodigoSala.Size = UDim2.new(1, -16, 1, 0)
    lblCodigoSala.Position = UDim2.new(0, 8, 0, 0)
    lblCodigoSala.BackgroundTransparency = 1
    lblCodigoSala.TextColor3 = C.Ink
    lblCodigoSala.Font = F.Title
    lblCodigoSala.TextSize = 15
    lblCodigoSala.ZIndex = 96
    lblCodigoSala.Parent = pillCodigoSala

    -- ==========================================
    -- 3. MODAL DE SALAS & MATCHMAKING
    -- ==========================================
    modalSalas = Instance.new("Frame")
    modalSalas.Name = "ModalSalas"
    modalSalas.Size = UDim2.new(0.92, 0, 0.86, 0)
    modalSalas.Position = UDim2.new(0.5, 0, 0.5, 0)
    modalSalas.AnchorPoint = Vector2.new(0.5, 0.5)
    modalSalas.Visible = false
    modalSalas.ZIndex = 80
    modalSalas.Parent = painelTela

    UITheme.ApplyPanel(modalSalas, {
        transparency = 0.12,
        borderThickness = 3,
    })

    local sizeCons = Instance.new("UISizeConstraint", modalSalas)
    sizeCons.MaxSize = Vector2.new(600, 540)

    -- Header colorido
    local header = UITheme.CreateHeaderBar(modalSalas, "MESAS E PARTIDAS", C.Gold, 52, 81)

    local btnAtualizar = Instance.new("TextButton", header)
    btnAtualizar.Name = "BtnAtualizar"
    btnAtualizar.Size = UDim2.new(0, 92, 0, 32)
    btnAtualizar.Position = UDim2.new(1, -54, 0.5, -1)
    btnAtualizar.AnchorPoint = Vector2.new(1, 0.5)
    btnAtualizar.Text = "ATUALIZAR"
    btnAtualizar.TextSize = 12
    btnAtualizar.ZIndex = 83
    UITheme.StyleButton(btnAtualizar, "neutral", { transparency = 0.06, borderThickness = 2 })
    btnAtualizar.Activated:Connect(function() LobbyUI.AtualizarSalas() end)

    local btnFechar = Instance.new("TextButton", header)
    btnFechar.Name = "BtnFechar"
    btnFechar.Position = UDim2.new(1, -10, 0.5, -1)
    btnFechar.AnchorPoint = Vector2.new(1, 0.5)
    btnFechar.ZIndex = 83
    UITheme.StyleCloseButton(btnFechar, 34)
    btnFechar.Activated:Connect(function() LobbyUI.FecharSalas() end)

    -- Abas de Filtro
    local containerFiltros = Instance.new("Frame", modalSalas)
    containerFiltros.Size = UDim2.new(1, -32, 0, 36)
    containerFiltros.Position = UDim2.new(0, 16, 0, 62)
    containerFiltros.BackgroundTransparency = 1
    containerFiltros.ZIndex = 81

    local function criarBotaoFiltro(texto, chave, xPos)
        local btn = Instance.new("TextButton", containerFiltros)
        btn.Size = UDim2.new(0.32, 0, 1, 0)
        btn.Position = UDim2.new(xPos, 0, 0, 0)
        btn.Text = texto
        btn.TextSize = 14
        btn.ZIndex = 82
        UITheme.StyleButton(btn, "neutral", { transparency = 0.14, borderThickness = 2 })
        btn.Activated:Connect(function()
            filtroAtual = chave
            atualizarVisualFiltros()
            renderizarSalas(salasCache)
        end)
        botoesFiltro[chave] = btn
    end

    criarBotaoFiltro("TODAS", "Todas", 0)
    criarBotaoFiltro("PVP PÚBLICAS", "PvP", 0.34)
    criarBotaoFiltro("PVE (BOTS)", "PvE", 0.68)
    atualizarVisualFiltros()

    -- Barra Rápida: Entrar por Código de Sala Privada
    local barraCodigo = Instance.new("Frame", modalSalas)
    barraCodigo.Size = UDim2.new(1, -32, 0, 40)
    barraCodigo.Position = UDim2.new(0, 16, 0, 106)
    barraCodigo.ZIndex = 81
    UITheme.ApplyCard(barraCodigo, { bg = C.PaperSoft, transparency = 0.12, borderThickness = 2 })

    inputCodigoSala = Instance.new("TextBox", barraCodigo)
    inputCodigoSala.Size = UDim2.new(1, -120, 1, -8)
    inputCodigoSala.Position = UDim2.new(0, 4, 0, 4)
    inputCodigoSala.Text = ""
    inputCodigoSala.TextXAlignment = Enum.TextXAlignment.Left
    inputCodigoSala.ClearTextOnFocus = false
    inputCodigoSala.ZIndex = 82
    UITheme.StyleInput(inputCodigoSala, "Código da mesa privada (4 dígitos)...", 14)

    local btnEntrarCodigo = Instance.new("TextButton", barraCodigo)
    btnEntrarCodigo.Size = UDim2.new(0, 106, 1, -8)
    btnEntrarCodigo.Position = UDim2.new(1, -4, 0, 4)
    btnEntrarCodigo.AnchorPoint = Vector2.new(1, 0)
    btnEntrarCodigo.Text = "ENTRAR"
    btnEntrarCodigo.TextSize = 14
    btnEntrarCodigo.ZIndex = 82
    UITheme.StyleButton(btnEntrarCodigo, "gold", { transparency = 0.04, borderThickness = 2 })
    btnEntrarCodigo.Activated:Connect(function()
        if not matchmakingEvent then return end
        local codigo = inputCodigoSala.Text:gsub("%s+", "")
        if codigo == "" then
            mostrarToast("Informe o código de 4 dígitos da mesa privada.", "erro")
            return
        end
        matchmakingEvent:FireServer("EntrarPorCodigo", codigo)
    end)

    -- Status vazio/carregando
    lblStatusSalas = Instance.new("TextLabel", modalSalas)
    lblStatusSalas.Size = UDim2.new(1, -32, 0, 28)
    lblStatusSalas.Position = UDim2.new(0, 16, 0, 160)
    lblStatusSalas.BackgroundTransparency = 1
    lblStatusSalas.Text = ""
    lblStatusSalas.TextColor3 = C.InkMuted
    lblStatusSalas.Font = F.Body
    lblStatusSalas.TextSize = 15
    lblStatusSalas.Visible = false
    lblStatusSalas.ZIndex = 83

    -- Lista de Salas (ScrollingFrame)
    listaSalasFrame = Instance.new("ScrollingFrame", modalSalas)
    listaSalasFrame.Name = "ListaSalas"
    listaSalasFrame.Size = UDim2.new(1, -32, 1, -264)
    listaSalasFrame.Position = UDim2.new(0, 16, 0, 154)
    listaSalasFrame.BackgroundTransparency = 1
    listaSalasFrame.BorderSizePixel = 0
    listaSalasFrame.ScrollBarThickness = 6
    listaSalasFrame.ScrollBarImageColor3 = C.Border
    listaSalasFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    listaSalasFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
    listaSalasFrame.ZIndex = 81

    local layoutLista = Instance.new("UIListLayout", listaSalasFrame)
    layoutLista.Padding = UDim.new(0, 8)
    layoutLista.SortOrder = Enum.SortOrder.LayoutOrder

    local padLista = Instance.new("UIPadding", listaSalasFrame)
    padLista.PaddingLeft = UDim.new(0, 3)
    padLista.PaddingRight = UDim.new(0, 10)
    padLista.PaddingTop = UDim.new(0, 3)
    padLista.PaddingBottom = UDim.new(0, 4)

    -- Rodapé: Criar Sala PvP Pública ou Privada
    local rodapeCriar = Instance.new("Frame", modalSalas)
    rodapeCriar.Name = "RodapeCriarSala"
    rodapeCriar.Size = UDim2.new(1, -32, 0, 92)
    rodapeCriar.Position = UDim2.new(0, 16, 1, -102)
    rodapeCriar.ZIndex = 82
    UITheme.ApplyCard(rodapeCriar, { bg = C.PaperSoft, transparency = 0.10, borderThickness = 2 })

    inputNomeSala = Instance.new("TextBox", rodapeCriar)
    inputNomeSala.Size = UDim2.new(1, -16, 0, 34)
    inputNomeSala.Position = UDim2.new(0, 8, 0, 8)
    inputNomeSala.Text = ""
    inputNomeSala.TextXAlignment = Enum.TextXAlignment.Left
    inputNomeSala.ClearTextOnFocus = false
    inputNomeSala.ZIndex = 83
    UITheme.StyleInput(inputNomeSala, "Nome da nova mesa PvP (opcional)...", 14)

    local btnCriarPublica = Instance.new("TextButton", rodapeCriar)
    btnCriarPublica.Size = UDim2.new(0.48, -6, 0, 36)
    btnCriarPublica.Position = UDim2.new(0, 8, 0, 48)
    btnCriarPublica.Text = "+ MESA PÚBLICA"
    btnCriarPublica.TextSize = 14
    btnCriarPublica.ZIndex = 83
    UITheme.StyleButton(btnCriarPublica, "green", { transparency = 0.04, borderThickness = 2 })
    btnCriarPublica.Activated:Connect(function()
        if not matchmakingEvent then return end
        matchmakingEvent:FireServer("CriarSala", {
            NomeSala = inputNomeSala.Text,
            Privada = false,
        })
    end)

    local btnCriarPrivada = Instance.new("TextButton", rodapeCriar)
    btnCriarPrivada.Size = UDim2.new(0.48, -6, 0, 36)
    btnCriarPrivada.Position = UDim2.new(1, -8, 0, 48)
    btnCriarPrivada.AnchorPoint = Vector2.new(1, 0)
    btnCriarPrivada.Text = "+ MESA PRIVADA"
    btnCriarPrivada.TextSize = 14
    btnCriarPrivada.ZIndex = 83
    UITheme.StyleButton(btnCriarPrivada, "gold", { transparency = 0.04, borderThickness = 2 })
    btnCriarPrivada.Activated:Connect(function()
        if not matchmakingEvent then return end
        matchmakingEvent:FireServer("CriarSala", {
            NomeSala = inputNomeSala.Text,
            Privada = true,
        })
    end)

    -- Responsividade mobile para a barra de Quick Play e Pill
    local connVP = nil
    local function ajustarResponsivo()
        local inset = math.max(GuiService:GetGuiInset().Y, 54)
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        bannerToast.Position = UDim2.new(0.5, 0, 0, inset + 10)
        pillCodigoSala.Position = UDim2.new(0.5, 0, 0, inset + 42)
        if vp.X < 520 or vp.Y < 500 then
            barraLobby.Size = UDim2.new(0.95, 0, 0, 48)
            barraLobby.Position = UDim2.new(0.5, 0, 1, -14)
            btnJogarAgora.Size = UDim2.new(0, 148, 0, 44)
            btnJogarAgora.TextSize = 15
            btnAbrirSalas.Size = UDim2.new(0, 86, 0, 44)
            btnAbrirSalas.TextSize = 14
            if btnConvidarAmigos then
                btnConvidarAmigos.Size = UDim2.new(0, 96, 0, 44)
                btnConvidarAmigos.TextSize = 13
            end
            bannerToast.Size = UDim2.new(0.9, 0, 0, 40)
            if painelEsperaMesa then
                painelEsperaMesa.Position = UDim2.new(0.5, 0, 1, -14)
            end
            if btnSairEspectador then
                btnSairEspectador.Position = UDim2.new(0.5, 0, 1, -14)
            end
        else
            barraLobby.Size = UDim2.new(0, 484, 0, 56)
            barraLobby.Position = UDim2.new(0.5, 0, 1, -24)
            btnJogarAgora.Size = UDim2.new(0, 210, 0, 52)
            btnJogarAgora.TextSize = 20
            btnAbrirSalas.Size = UDim2.new(0, 124, 0, 52)
            btnAbrirSalas.TextSize = 18
            if btnConvidarAmigos then
                btnConvidarAmigos.Size = UDim2.new(0, 124, 0, 52)
                btnConvidarAmigos.TextSize = 16
            end
            bannerToast.Size = UDim2.new(0, 400, 0, 44)
            if painelEsperaMesa then
                painelEsperaMesa.Position = UDim2.new(0.5, 0, 1, -24)
            end
            if btnSairEspectador then
                btnSairEspectador.Position = UDim2.new(0.5, 0, 1, -24)
            end
        end
    end
    local function vincularCameraLobby()
        if connVP then connVP:Disconnect(); connVP = nil end
        if workspace.CurrentCamera then
            connVP = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajustarResponsivo)
        end
    end
    ajustarResponsivo()
    vincularCameraLobby()
    workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
        vincularCameraLobby()
        ajustarResponsivo()
    end)

    -- ==========================================
    -- 4. CONEXÃO COM REMOTOS DE MATCHMAKING
    -- ==========================================
    task.spawn(function()
        matchmakingEvent = Eventos:WaitForChild("MatchmakingEvent", 15)
        getRoomsDataFunc = Eventos:WaitForChild("GetRoomsData", 15)

        if matchmakingEvent then
            matchmakingEvent.OnClientEvent:Connect(function(tipo, dados)
                if tipo == "RoomListUpdate" and type(dados) == "table" then
                    salasCache = dados
                    if modalSalas and modalSalas.Visible then
                        renderizarSalas(dados)
                    end
                elseif tipo == "QuickPlayResult" and type(dados) == "table" then
                    buscandoQuickPlay = false
                    if btnJogarAgora then
                        btnJogarAgora.Text = "JOGAR AGORA"
                        UITheme.SetButtonVariant(btnJogarAgora, "green", 0.04)
                    end

                    if dados.Sucesso then
                        LobbyUI.FecharSalas()
                        mostrarToast(dados.Mensagem or "Entrando na mesa...", "sucesso")
                        if dados.Privada and dados.Codigo then
                            LobbyUI.ExibirCodigoPrivado(dados.Codigo)
                        else
                            LobbyUI.OcultarCodigoPrivado()
                        end
                    else
                        mostrarToast(dados.Mensagem or "Não foi possível entrar na mesa.", "erro")
                    end
                end
            end)
        end
    end)
end

return LobbyUI
