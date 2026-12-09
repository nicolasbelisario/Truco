local UIManager = {}

local TweenService      = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService  = game:GetService("UserInputService")
local GuiService        = game:GetService("GuiService")
local CardSettings      = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CardSettings"))
local UITheme           = require(script.Parent:WaitForChild("UITheme"))

local C = UITheme.Colors
local F = UITheme.Fonts

-- Sub-módulos (I)
local HandUI        = require(script.Parent.HandUI)
local TableUI       = require(script.Parent.TableUI)
local TrucoUI       = require(script.Parent.TrucoUI)
local ShopUI        = require(script.Parent.ShopUI)
local TutorialUI    = require(script.Parent.TutorialUI)
local TutorialMatch = require(script.Parent.TutorialMatch)
local ScoreUI       = require(script.Parent.ScoreUI)
local SoundManager  = require(script.Parent.SoundManager)
local AudioUI       = require(script.Parent.AudioUI)
local CameraManager = require(script.Parent.CameraManager)
local LeaderboardUI = require(script.Parent.LeaderboardUI)
local LobbyUI       = require(script.Parent.LobbyUI)

local Eventos      = ReplicatedStorage:WaitForChild("Events")
local jogadorLocal = game:GetService("Players").LocalPlayer

local painelTela
local estaSentado    = false
local eMinhaVez      = false
local possoPedirTruco = true
local trucoPendente  = false
local btnTruco
local mesaAtualRef   = nil
local assentoAtualRef = nil
local modoTutorialHandlers = nil
local boasVindasProcessada = false
local tutorialEvent = nil
local matchmakingEvent = nil

-- Variáveis locais resgatadas
local painelCorte, barraTempoCorte
local painelEmotes, callbackEmote
local painelControlesMesa, btnCamera, btnGrade2D, atualizarVisualGrade2D
local painelVira, containerInfoScore
local marcadoresQuedas = {}
local painelOpcoesJogada
local painelMaoDeOnze
local containerCartasParceiro, statusLabelMaoDeOnze, btnJogarMaoDeOnze, btnCorrerMaoDeOnze

-- VARIÁVEIS RESTAURADAS DO CÓDIGO ANTIGO
local textoCronometro
local valorRodadaAtual = 1
local dadosJogador = { SkinEquipada = "Padrao" }
local viraAtual = nil
local imgViraAtual = nil
local layoutResponsivoCallbacks = {}
local viewportConn = nil
local tokenCorte = 0
local tweenCorteAtivo = nil
local avisoFugaAtivo = nil
local vencedorRodadaAtivo = nil
local modalFimPartidaAtivo = nil
local tokenAvisoFuga = 0
local tokenVencedorRodada = 0
local tokenFimPartida = 0

-- Barra de menu principal (topo-esquerdo: RANKING, LOJA, AJUDA, SOM)
local barraMenuPrincipal

local function registrarLayoutResponsivo(fn)
    table.insert(layoutResponsivoCallbacks, fn)
    fn()
end

local function atualizarLayoutsResponsivos()
    for _, fn in ipairs(layoutResponsivoCallbacks) do
        fn()
    end
end

local function marcarTutorialVistoNoServidor()
    local ev = tutorialEvent or Eventos:FindFirstChild("TutorialEvent")
    if ev then
        ev:FireServer("MarcarVisto")
    end
end

local function concluirTutorialNoServidor()
    local ev = tutorialEvent or Eventos:FindFirstChild("TutorialEvent")
    if ev then
        ev:FireServer("ConcluirTutorial")
    end
end

local function irParaMesaSolo()
    local ev = matchmakingEvent or Eventos:FindFirstChild("MatchmakingEvent")
    if ev then
        ev:FireServer("QuickPlay", "PvE_Solo")
    end
end

function UIManager.Inicializar()
    task.spawn(function()
        tutorialEvent = Eventos:WaitForChild("TutorialEvent", 15)
    end)
    task.spawn(function()
        matchmakingEvent = Eventos:WaitForChild("MatchmakingEvent", 15)
    end)

    painelTela = Instance.new("ScreenGui")
    painelTela.Name           = "TrucoGui"
    painelTela.ResetOnSpawn   = false
    painelTela.IgnoreGuiInset = true
    painelTela.AutoLocalize   = false
    painelTela.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    painelTela.Parent         = jogadorLocal:WaitForChild("PlayerGui")

    -- Barra de navegação unificada no canto inferior esquerdo (abaixo da área do chat)
    barraMenuPrincipal = Instance.new("Frame")
    barraMenuPrincipal.Name                   = "BarraMenuPrincipal"
    barraMenuPrincipal.Size                   = UDim2.new(0, 102, 0, 0)
    barraMenuPrincipal.AnchorPoint            = Vector2.new(0, 1)
    barraMenuPrincipal.AutomaticSize          = Enum.AutomaticSize.Y
    barraMenuPrincipal.BackgroundTransparency = 1
    barraMenuPrincipal.ZIndex                 = 40
    barraMenuPrincipal.Parent                 = painelTela

    local layoutMenu = Instance.new("UIListLayout", barraMenuPrincipal)
    layoutMenu.FillDirection       = Enum.FillDirection.Vertical
    layoutMenu.Padding             = UDim.new(0, 8)
    layoutMenu.HorizontalAlignment = Enum.HorizontalAlignment.Left
    layoutMenu.VerticalAlignment   = Enum.VerticalAlignment.Bottom
    layoutMenu.SortOrder           = Enum.SortOrder.LayoutOrder

    local function atualizarPosicaoBarraMenu()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local compacto = (vp.X < 600 or vp.Y < 520)
        barraMenuPrincipal.Size = UDim2.new(0, compacto and 84 or 102, 0, 0)
        barraMenuPrincipal.Position = UDim2.new(0, 14, 1, compacto and -12 or -16)
    end
    local function conectarViewportCamera()
        if viewportConn then
            viewportConn:Disconnect()
            viewportConn = nil
        end
        local cam = workspace.CurrentCamera
        if cam then
            viewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
                atualizarPosicaoBarraMenu()
                atualizarLayoutsResponsivos()
            end)
        end
    end
    atualizarPosicaoBarraMenu()
    GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(function()
        atualizarPosicaoBarraMenu()
        atualizarLayoutsResponsivos()
    end)
    conectarViewportCamera()
    workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
        conectarViewportCamera()
        atualizarPosicaoBarraMenu()
        atualizarLayoutsResponsivos()
    end)

    -- CORREÇÃO DA ORDEM DE RENDERIZAÇÃO: TableUI inicializa primeiro!
    TableUI.Inicializar(painelTela)

    HandUI.Inicializar(painelTela, {
        onJogarCarta   = function(cardId, escondida)
            if modoTutorialHandlers and modoTutorialHandlers.onJogarCarta then
                modoTutorialHandlers.onJogarCarta(cardId, escondida)
            else
                Eventos.PlayCardEvent:FireServer(cardId, escondida)
            end
        end,
        onPedirOpcoes  = function(btn, card, container, cbJogar) UIManager.MostrarOpcoesJogada(btn, card, container, cbJogar) end,
        onOcultarOpcoes = function() UIManager.OcultarOpcoesJogada() end
    })

    ScoreUI.Inicializar(UIManager._CriarElementosScore())

    -- Inicializa módulos de menu dentro da barra unificada (SoundManager já é inicializado no client init)
    LeaderboardUI.Inicializar(painelTela, barraMenuPrincipal)
    ShopUI.Inicializar(painelTela, barraMenuPrincipal)
    TutorialUI.Inicializar(painelTela, barraMenuPrincipal, {
        onIniciarPartidaTutorial = function() UIManager.IniciarPartidaTutorial() end,
        onIrMesaSolo = irParaMesaSolo,
        onMarcarVisto = marcarTutorialVistoNoServidor,
    })
    AudioUI.Inicializar(painelTela, barraMenuPrincipal, SoundManager)
    LobbyUI.Inicializar(painelTela)

    UIManager.LeaderboardUI = LeaderboardUI
    UIManager.LobbyUI = LobbyUI

    -- Inicializado depois das cartas para garantir que o pop-up fique por cima
    TrucoUI.Inicializar(painelTela, CameraManager)

    UIManager._CriarBtnTruco()
    UIManager._CriarMenuAdmin()
    UIManager._CriarMenuCorte()
    UIManager._CriarBotoesEmote()
    UIManager._CriarControlesMesa()
    UIManager._CriarMenuMaoDeOnze()
    UIManager._InicializarPartidaTutorial()
end

function UIManager._InicializarPartidaTutorial()
    TutorialMatch.Inicializar(painelTela, {
        ativarModoTutorial = function(handlers)
            LeaderboardUI.Fechar()
            TutorialUI.FecharBoasVindas(false)
            TutorialUI.Mostrar(false)
            LobbyUI.DefinirSentado(true)
            TableUI.DefinirVisivel(true)
            ScoreUI.DefinirVisibilidade(true)
            modoTutorialHandlers = handlers
        end,
        desativarModoTutorial = function()
            modoTutorialHandlers = nil
            HandUI.DefinirFiltroClique(nil)
            TrucoUI.DefinirInterceptador(nil, nil)
            TrucoUI.Ocultar(true)
            TableUI.DefinirModoLateral(false)
            if not estaSentado then
                TableUI.DefinirVisivel(false)
                UIManager.ResetTotal()
            end
            LobbyUI.DefinirSentado(estaSentado)
        end,
        obterBtnTruco = function() return btnTruco end,
        definirBtnTruco = function(visivel, texto)
            if not btnTruco then return end
            btnTruco.Visible = (visivel == true)
            if texto then btnTruco.Text = texto end
        end,
        obterPainelVira = function() return ScoreUI.ObterPainelVira() end,
        obterContainerInfo = function() return ScoreUI.ObterContainerInfo() end,
        obterElementoCarta = function(cardId) return HandUI.ObterElementoCarta(cardId) end,
        definirFiltroCliqueCarta = function(fn) HandUI.DefinirFiltroClique(fn) end,
        definirEstadoMao = function(minhaVez, numQueda, truco)
            eMinhaVez = (minhaVez == true)
            HandUI.DefinirEstado(minhaVez, numQueda, truco, nil)
        end,
        definirVira = function(val, naipe)
            ScoreUI.DefinirVira(val, naipe, dadosJogador.SkinEquipada or "Padrao", true)
            HandUI.DefinirVira({ Value = val, Suit = naipe })
            TableUI.DefinirVira(val)
        end,
        adicionarCartaMao = function(card) HandUI.AdicionarCarta(card) end,
        limparMao = function() HandUI.Limpar(); UIManager.OcultarOpcoesJogada() end,
        adicionarCartaMesa = function(nome, val, naipe, escondida, equipe)
            TableUI.AdicionarCarta(nome, val, naipe, escondida, dadosJogador.SkinEquipada or "Padrao", equipe)
        end,
        limparMesa = function() TableUI.Limpar() end,
        atualizarPlacar = function(meus, inimigos)
            ScoreUI.AtualizarPlacar(meus, inimigos)
            ScoreUI.MostrarPlacar(true)
        end,
        atualizarValorRodada = function(val)
            valorRodadaAtual = tonumber(val) or 1
            ScoreUI.AtualizarValorRodada(val, true)
        end,
        atualizarEstatisticas = function(parceiro, nossas, deles, historico)
            ScoreUI.AtualizarEstatisticas(parceiro, nossas, deles, true, historico)
        end,
        atualizarStatus = function(msg, cor)
            ScoreUI.AtualizarStatus(msg, 0)
            if textoCronometro and cor then
                textoCronometro.TextColor3 = cor
            end
        end,
        mostrarAvisoFuga = function(msg) UIManager.MostrarAvisoFuga(msg) end,
        mostrarVencedorRodada = function(msg) UIManager.MostrarVencedorRodada(msg) end,
        mostrarDesafioTruco = function(val, quemPediu, onResposta, respostaPermitida)
            TableUI.DefinirModoLateral(true)
            TrucoUI.DefinirInterceptador(onResposta, respostaPermitida)
            TrucoUI.Mostrar(val, quemPediu, 0, true)
        end,
        ocultarDesafioTruco = function()
            TrucoUI.DefinirInterceptador(nil, nil)
            TrucoUI.Ocultar(true)
            TableUI.DefinirModoLateral(false)
        end,
        obterBotaoTrucoUI = function(nome) return TrucoUI.ObterBotao(nome) end,
        obterPainelTrucoUI = function() return TrucoUI.ObterPainel() end,
        tocarSom = function(nome) SoundManager.Tocar(nome) end,
        marcarTutorialVisto = marcarTutorialVistoNoServidor,
        concluirTutorial = concluirTutorialNoServidor,
        irParaMesaSolo = irParaMesaSolo,
        abrirSlidesRegras = function() TutorialUI.Mostrar(true) end,
    })
end

function UIManager.IniciarPartidaTutorial()
    if estaSentado then
        TutorialUI.Mostrar(true)
        return
    end
    local ev = tutorialEvent or Eventos:FindFirstChild("TutorialEvent")
    if ev then ev:FireServer("TutorialIniciado") end
    TutorialMatch.Iniciar()
end

function UIManager.MostrarBoasVindasTutorial(ehReabertura)
    if estaSentado or TutorialMatch.EstaAtivo() then
        TutorialUI.Mostrar(true)
        return
    end
    local ev = tutorialEvent or Eventos:FindFirstChild("TutorialEvent")
    if ev then ev:FireServer("BoasVindasExibida") end
    TutorialUI.MostrarBoasVindas(ehReabertura)
end

-- ==========================================
-- OPÇÕES DE JOGADA (MENU ABERTA/COBERTA)
-- ==========================================

function UIManager.MostrarOpcoesJogada(botaoCarta, card, container, onJogarCartaCallback)
    if painelOpcoesJogada then painelOpcoesJogada:Destroy() end

    local larguraMenu = 172
    local alturaMenu  = 112

    painelOpcoesJogada = Instance.new("Frame")
    painelOpcoesJogada.Name        = "OpcoesJogada"
    painelOpcoesJogada.Size        = UDim2.new(0, larguraMenu, 0, alturaMenu)
    painelOpcoesJogada.ZIndex      = 150 -- Garante que fique acima de TUDO
    painelOpcoesJogada.AnchorPoint = Vector2.new(0.5, 1)

    local absPos   = botaoCarta.AbsolutePosition
    local absSize  = botaoCarta.AbsoluteSize
    local telaPos  = painelTela and painelTela.AbsolutePosition or Vector2.zero
    local telaSize = painelTela and painelTela.AbsoluteSize or (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
    local posX = math.clamp((absPos.X - telaPos.X) + (absSize.X / 2), (larguraMenu / 2) + 8, math.max(telaSize.X - (larguraMenu / 2) - 8, (larguraMenu / 2) + 8))
    local posY = math.max(alturaMenu + 12, (absPos.Y - telaPos.Y) - 8)
    painelOpcoesJogada.Position = UDim2.new(0, posX, 0, posY)
    painelOpcoesJogada.Parent   = painelTela

    UITheme.ApplyPanel(painelOpcoesJogada, {
        transparency = 0.10,
        borderThickness = 2.5,
    })

    local margem = Instance.new("UIPadding", painelOpcoesJogada)
    margem.PaddingTop    = UDim.new(0, 8); margem.PaddingBottom = UDim.new(0, 8)
    margem.PaddingLeft   = UDim.new(0, 8); margem.PaddingRight  = UDim.new(0, 8)

    local layoutOpcoes = Instance.new("UIListLayout", painelOpcoesJogada)
    layoutOpcoes.Padding             = UDim.new(0, 8)
    layoutOpcoes.HorizontalAlignment = Enum.HorizontalAlignment.Center

    local function criarBotaoOpcao(texto, variante, escondida)
        local btn = Instance.new("TextButton")
        btn.Name     = escondida and "BtnJogarCoberta" or "BtnJogarAberta"
        btn.Size     = UDim2.new(1, 0, 0.5, -4)
        btn.Text     = texto
        btn.TextSize = 14
        btn.ZIndex   = 151
        btn.Parent   = painelOpcoesJogada

        UITheme.StyleButton(btn, variante, {
            transparency = 0.04,
            borderThickness = 2,
        })

        btn.Activated:Connect(function()
            if btn:GetAttribute("BloqueadoTutorial") then return end
            eMinhaVez = false
            HandUI.DefinirEstado(eMinhaVez, nil, nil, nil)
            if card and card.idUnico then
                HandUI.MarcarCartaPendente(card.idUnico)
            end
            if onJogarCartaCallback then onJogarCartaCallback(card.idUnico, escondida) end
            if painelOpcoesJogada then
                painelOpcoesJogada:Destroy()
                painelOpcoesJogada = nil
            end
        end)
    end

    criarBotaoOpcao("JOGAR ABERTA",  "green",   false)
    criarBotaoOpcao("JOGAR COBERTA", "neutral", true)

    if modoTutorialHandlers and modoTutorialHandlers.onOpcoesJogadaAbertas then
        modoTutorialHandlers.onOpcoesJogadaAbertas(painelOpcoesJogada)
    end
end

function UIManager.OcultarOpcoesJogada()
    if painelOpcoesJogada then painelOpcoesJogada:Destroy() end
end

-- ==========================================
-- DELEGAÇÕES E ATUALIZAÇÕES GERAIS
-- ==========================================

function UIManager.AtualizarStatus(msg, val)       ScoreUI.AtualizarStatus(msg, val) end
function UIManager.AtualizarPlacar(m, i)           ScoreUI.AtualizarPlacar(m, i) end

-- Restaura o rastreamento do valor da rodada para o botão de truco
function UIManager.AtualizarValorRodada(v)
    valorRodadaAtual = tonumber(v) or 1
    ScoreUI.AtualizarValorRodada(v, estaSentado)
end

function UIManager.AtualizarEstatisticasRodada(p, n, e, historico)
    ScoreUI.AtualizarEstatisticas(p, n, e, estaSentado, historico)
end
function UIManager.LimparMao()                     HandUI.Limpar(); UIManager.OcultarOpcoesJogada() end
function UIManager.AdicionarCartaMao(card)         HandUI.AdicionarCarta(card) end
function UIManager.AdicionarCartaJogadaUI(...)     TableUI.AdicionarCarta(...) end
function UIManager.LimparMesa()                    TableUI.Limpar() end
function UIManager.TocarSom(nome, opcoes)          SoundManager.Tocar(nome, opcoes) end
function UIManager.TremerCamera(intensidade, dur)  CameraManager.Tremer(intensidade, dur) end
function UIManager.DefinirModoTensao(ativo)        SoundManager.DefinirModoTensao(ativo) end
function UIManager.DefinirMesaAtual(modeloMesa)
    mesaAtualRef = modeloMesa
    CameraManager.DefinirMesaAtual(modeloMesa, assentoAtualRef)
    if estaSentado and mesaAtualRef and assentoAtualRef then
        CameraManager.AtivarModoMesa(mesaAtualRef, assentoAtualRef)
    end
end
function UIManager.FocarCameraMesa()               CameraManager.FocarMesaSeAtivo() end
function UIManager.AoMudarModoCamera(cb)           CameraManager.AoMudarModoCamera(cb) end
function UIManager.ResetarCamera()                 CameraManager.Resetar() end
function UIManager.MostrarDesafioTruco(v, q, t)   TableUI.DefinirModoLateral(true); TrucoUI.Mostrar(v, q, t) end
function UIManager.OcultarDesafioTruco()           TrucoUI.Ocultar(); TableUI.DefinirModoLateral(false) end
function UIManager.AtualizarStatusDesafio(msg)     TrucoUI.AtualizarStatus(msg) end
function UIManager.MostrarTutorial(abrir)          TutorialUI.Mostrar(abrir) end
function UIManager.AtualizarDadosJogador(dados)
    if dados then dadosJogador = dados end
    ShopUI.AtualizarDados(dados)
    HandUI.DefinirEstado(eMinhaVez, nil, nil, dados)
    ScoreUI.AtualizarSkinVira(dadosJogador.SkinEquipada or "Padrao")
    TutorialUI.DefinirTutorialConcluido(dados ~= nil and (dados.TutorialVisto == true or dados.TutorialRecompensado == true))

    if dados and not boasVindasProcessada then
        boasVindasProcessada = true
        if dados.TutorialVisto == false then
            task.delay(0.85, function()
                if not estaSentado and not TutorialMatch.EstaAtivo() then
                    TutorialUI.MostrarBoasVindas(false)
                end
            end)
        end
    end
end
function UIManager.MostrarPlacar()                 ScoreUI.MostrarPlacar(estaSentado) end
function UIManager.OcultarPlacar()                 ScoreUI.OcultarPlacar() end

-- ==========================================
-- CRIAÇÃO DE COMPONENTES DE TELA
-- ==========================================

function UIManager._CriarElementosScore()
    containerInfoScore = Instance.new("Frame")
    containerInfoScore.Name                   = "InfoContainer"
    containerInfoScore.Position               = UDim2.new(0, 128, 1, -16)
    containerInfoScore.AnchorPoint            = Vector2.new(0, 1)
    containerInfoScore.Size                   = UDim2.new(0, 212, 0, 0)
    containerInfoScore.AutomaticSize          = Enum.AutomaticSize.Y
    containerInfoScore.BackgroundTransparency = 1
    containerInfoScore.Parent                 = painelTela

    local layoutLista = Instance.new("UIListLayout", containerInfoScore)
    layoutLista.SortOrder         = Enum.SortOrder.LayoutOrder
    layoutLista.VerticalAlignment = Enum.VerticalAlignment.Bottom
    layoutLista.Padding           = UDim.new(0, 8)

    -- Cronômetro / Status: topo-centro, legível com contorno pontudo forte
    textoCronometro = Instance.new("TextLabel")
    textoCronometro.Name                   = "TextoCronometro"
    textoCronometro.Size                   = UDim2.new(0.6, 0, 0, 38)
    textoCronometro.Position               = UDim2.new(0.5, 0, 0, 12)
    textoCronometro.AnchorPoint            = Vector2.new(0.5, 0)
    textoCronometro.BackgroundTransparency = 1
    textoCronometro.TextColor3             = C.White
    textoCronometro.TextScaled             = false
    textoCronometro.TextSize               = 22
    textoCronometro.Font                   = F.Title
    textoCronometro.Text                   = ""
    textoCronometro.ZIndex                 = 100
    textoCronometro.Parent                 = painelTela
    UITheme.AddTextOutline(textoCronometro, 2.8, C.Border, 0)

    local painelEstatisticas = Instance.new("Frame")
    painelEstatisticas.Name        = "PainelEstatisticas"
    painelEstatisticas.Size        = UDim2.new(0, 206, 0, 74)
    painelEstatisticas.Visible     = false
    painelEstatisticas.LayoutOrder = 1
    painelEstatisticas.Parent      = containerInfoScore
    UITheme.ApplyHud(painelEstatisticas, { transparency = 0.20, borderThickness = 2.5 })

    local padEstat = Instance.new("UIPadding", painelEstatisticas)
    padEstat.PaddingTop    = UDim.new(0, 7)
    padEstat.PaddingBottom = UDim.new(0, 7)
    padEstat.PaddingLeft   = UDim.new(0, 10)
    padEstat.PaddingRight  = UDim.new(0, 10)

    local textoEstatisticas = Instance.new("TextLabel")
    textoEstatisticas.Name                   = "TextoDupla"
    textoEstatisticas.Size                   = UDim2.new(1, 0, 0, 22)
    textoEstatisticas.Position               = UDim2.new(0, 0, 0, 0)
    textoEstatisticas.BackgroundTransparency = 1
    textoEstatisticas.TextColor3             = C.Ink
    textoEstatisticas.TextXAlignment         = Enum.TextXAlignment.Left
    textoEstatisticas.Font                   = F.Title
    textoEstatisticas.TextSize               = 15
    textoEstatisticas.TextTruncate           = Enum.TextTruncate.AtEnd
    textoEstatisticas.Text                   = "DUPLA: Ninguém"
    textoEstatisticas.Parent                 = painelEstatisticas

    local linhaQuedas = Instance.new("Frame")
    linhaQuedas.Name                   = "LinhaQuedas"
    linhaQuedas.Size                   = UDim2.new(1, 0, 0, 28)
    linhaQuedas.Position               = UDim2.new(0, 0, 1, 0)
    linhaQuedas.AnchorPoint            = Vector2.new(0, 1)
    linhaQuedas.BackgroundTransparency = 1
    linhaQuedas.Parent                 = painelEstatisticas

    local lblQuedas = Instance.new("TextLabel")
    lblQuedas.Name                   = "LabelQuedas"
    lblQuedas.Size                   = UDim2.new(0, 68, 1, 0)
    lblQuedas.BackgroundTransparency = 1
    lblQuedas.Text                   = "QUEDAS:"
    lblQuedas.TextColor3             = C.InkMuted
    lblQuedas.Font                   = F.Title
    lblQuedas.TextSize               = 13
    lblQuedas.TextXAlignment         = Enum.TextXAlignment.Left
    lblQuedas.Parent                 = linhaQuedas

    local containerMarcadores = Instance.new("Frame")
    containerMarcadores.Name                   = "CirculosQuedas"
    containerMarcadores.Size                   = UDim2.new(1, -70, 1, 0)
    containerMarcadores.Position               = UDim2.new(0, 70, 0, 0)
    containerMarcadores.BackgroundTransparency = 1
    containerMarcadores.Parent                 = linhaQuedas

    local layoutMarcadores = Instance.new("UIListLayout", containerMarcadores)
    layoutMarcadores.FillDirection       = Enum.FillDirection.Horizontal
    layoutMarcadores.HorizontalAlignment = Enum.HorizontalAlignment.Left
    layoutMarcadores.VerticalAlignment   = Enum.VerticalAlignment.Center
    layoutMarcadores.Padding             = UDim.new(0, 10)

    table.clear(marcadoresQuedas)
    for i = 1, 3 do
        local quadrado = Instance.new("Frame")
        quadrado.Name             = "MarcadorQueda" .. i
        quadrado.Size             = UDim2.new(0, 20, 0, 20)
        quadrado.BackgroundColor3 = C.PaperSoft
        quadrado.BorderSizePixel  = 0
        quadrado.LayoutOrder      = i
        quadrado.Parent           = containerMarcadores
        UITheme.AddBorder(quadrado, 2, C.BorderSoft, 0.1)

        table.insert(marcadoresQuedas, quadrado)
    end

    local textoPlacarJogo = Instance.new("TextLabel")
    textoPlacarJogo.Size        = UDim2.new(0, 206, 0, 44)
    textoPlacarJogo.TextColor3  = C.Ink
    textoPlacarJogo.Font        = F.Title
    textoPlacarJogo.TextScaled  = false
    textoPlacarJogo.TextSize    = 21
    textoPlacarJogo.Visible     = false
    textoPlacarJogo.LayoutOrder = 2
    textoPlacarJogo.Parent      = containerInfoScore
    UITheme.ApplyHud(textoPlacarJogo, { bg = C.HudBg, transparency = 0.16, borderThickness = 2.5 })

    local textoValorRodada = Instance.new("TextLabel")
    textoValorRodada.Size        = UDim2.new(0, 140, 0, 36)
    textoValorRodada.TextColor3  = C.Ink
    textoValorRodada.Font        = F.Title
    textoValorRodada.TextScaled  = false
    textoValorRodada.TextSize    = 18
    textoValorRodada.Visible     = false
    textoValorRodada.LayoutOrder = 3
    textoValorRodada.Parent      = containerInfoScore
    UITheme.ApplyHud(textoValorRodada, { bg = C.GoldSoft, transparency = 0.10, borderThickness = 2.5 })

    painelVira = Instance.new("Frame")
    painelVira.Name        = "ViraDisplayFrame"
    painelVira.Size        = UDim2.new(0, 114, 0, 182)
    painelVira.Position    = UDim2.new(1, -16, 0, 62)
    painelVira.AnchorPoint = Vector2.new(1, 0)
    painelVira.Visible     = false
    painelVira.Parent      = painelTela
    UITheme.ApplyHud(painelVira, { bg = C.HudBg, transparency = 0.16, borderThickness = 2.5 })

    registrarLayoutResponsivo(function()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local topInset = math.max(GuiService:GetGuiInset().Y, 36)
        local ehMobile = (vp.Y < 520 or vp.X < 600)

        textoCronometro.Position = UDim2.new(0.5, 0, 0, topInset + (ehMobile and 6 or 8))
        textoCronometro.TextSize = ehMobile and 18 or 22

        local larguraInfo = (vp.X < 600) and 156 or (ehMobile and 172 or 206)
        containerInfoScore.Position = UDim2.new(0, ehMobile and 106 or 128, 1, ehMobile and -12 or -16)
        containerInfoScore.Size = UDim2.new(0, larguraInfo + 8, 0, 0)
        painelEstatisticas.Size = UDim2.new(0, larguraInfo, 0, ehMobile and 64 or 74)
        textoEstatisticas.TextSize = ehMobile and 13 or 15
        textoPlacarJogo.Size = UDim2.new(0, larguraInfo, 0, ehMobile and 38 or 44)
        textoPlacarJogo.TextSize = ehMobile and 18 or 21
        textoValorRodada.Size = UDim2.new(0, ehMobile and 118 or 140, 0, ehMobile and 30 or 36)
        textoValorRodada.TextSize = ehMobile and 15 or 18

        if ehMobile then
            painelVira.Size = UDim2.new(0, 86, 0, 140)
            painelVira.Position = UDim2.new(1, -14, 0, topInset + 10)
        else
            painelVira.Size = UDim2.new(0, 114, 0, 182)
            painelVira.Position = UDim2.new(1, -16, 0, topInset + 12)
        end
    end)

    return {
        textoCronometro    = textoCronometro,
        textoPlacarJogo    = textoPlacarJogo,
        textoValorRodada   = textoValorRodada,
        textoEstatisticas  = textoEstatisticas,
        painelEstatisticas = painelEstatisticas,
        painelVira         = painelVira,
        containerInfoScore = containerInfoScore,
        marcadoresQuedas   = marcadoresQuedas,
    }
end

-- ==========================================
-- BOTÃO TRUCO (LATERAL DIREITA DA MÃO)
-- ==========================================

function UIManager._CriarBtnTruco()
    btnTruco = Instance.new("TextButton")
    btnTruco.Name        = "BtnTruco"
    btnTruco.Size        = UDim2.new(0, 118, 0, 54)
    btnTruco.Position    = UDim2.new(1, -22, 1, -24)
    btnTruco.AnchorPoint = Vector2.new(1, 1)
    btnTruco.Text        = "TRUCO!"
    btnTruco.TextScaled  = true
    btnTruco.Visible     = false
    btnTruco.ZIndex      = 25
    btnTruco.Parent      = painelTela

    UITheme.StyleButton(btnTruco, "red", {
        transparency = 0.03,
        borderThickness = 3,
    })

    local padTruco = Instance.new("UIPadding", btnTruco)
    padTruco.PaddingLeft = UDim.new(0, 8)
    padTruco.PaddingRight = UDim.new(0, 8)

    local tsConstraint = Instance.new("UITextSizeConstraint", btnTruco)
    tsConstraint.MaxTextSize = 24

    registrarLayoutResponsivo(function()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        if vp.X < 520 then
            btnTruco.Size = UDim2.new(0, 102, 0, 44)
            btnTruco.Position = UDim2.new(1, -12, 1, -150)
        elseif vp.Y < 520 then
            btnTruco.Size = UDim2.new(0, 104, 0, 44)
            btnTruco.Position = UDim2.new(1, -14, 1, -64)
        else
            btnTruco.Size = UDim2.new(0, 120, 0, 54)
            btnTruco.Position = UDim2.new(1, -24, 1, -76)
        end
    end)

    btnTruco.Activated:Connect(function()
        if modoTutorialHandlers and modoTutorialHandlers.onPedirTruco then
            modoTutorialHandlers.onPedirTruco()
            return
        end
        Eventos.TrucoEvent:FireServer("Request")
        UIManager.PermitirTruco(false)
    end)
end

-- ==========================================
-- CONTROLES DE CÂMERA E GRADE 2D OPCIONAL (SEM EMOJIS, BORDAS PONTUDAS)
-- ==========================================

function UIManager._CriarControlesMesa()
    painelControlesMesa = Instance.new("Frame")
    painelControlesMesa.Name                   = "PainelControlesMesa"
    painelControlesMesa.Size                   = UDim2.new(0, 180, 0, 40)
    painelControlesMesa.Position               = UDim2.new(1, -140, 0, 62)
    painelControlesMesa.AnchorPoint            = Vector2.new(1, 0)
    painelControlesMesa.BackgroundTransparency = 1
    painelControlesMesa.Visible                = false
    painelControlesMesa.ZIndex                 = 25
    painelControlesMesa.Parent                 = painelTela

    local layout = Instance.new("UIListLayout", painelControlesMesa)
    layout.FillDirection       = Enum.FillDirection.Horizontal
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
    layout.VerticalAlignment   = Enum.VerticalAlignment.Top
    layout.Padding             = UDim.new(0, 8)

    local function criarBotaoControle(nome, texto, layoutOrder, largura)
        local btn = Instance.new("TextButton")
        btn.Name        = nome
        btn.Size        = UDim2.new(0, largura or 76, 0, 36)
        btn.Text        = texto
        btn.TextSize    = 13
        btn.LayoutOrder = layoutOrder
        btn.ZIndex      = 26
        btn.Parent      = painelControlesMesa

        UITheme.StyleButton(btn, "neutral", {
            transparency = 0.14,
            borderThickness = 2.5,
        })
        return btn
    end

    btnCamera  = criarBotaoControle("BtnCameraLivre",     "CAM: LIVRE", 1, 96)
    btnGrade2D = criarBotaoControle("BtnGrade2DOpcional", "2D: ON",     2, 68)

    local function sincronizarBotaoCamera(cameraLivre)
        if not btnCamera then return end
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        if vp.X < 520 then
            btnCamera.Size = UDim2.new(0, 64, 0, 34)
            btnCamera.Text = cameraLivre and "MESA" or "LIVRE"
            btnCamera.TextSize = 12
        else
            btnCamera.Size = UDim2.new(0, 96, 0, 36)
            btnCamera.Text = cameraLivre and "CAM: MESA" or "CAM: LIVRE"
            btnCamera.TextSize = 13
        end
        UITheme.SetButtonVariant(btnCamera, cameraLivre and "gold" or "neutral", cameraLivre and 0.06 or 0.14)
    end

    local function sincronizarBotao2D(ativo)
        if not btnGrade2D then return end
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        btnGrade2D.Size = UDim2.new(0, (vp.X < 520) and 64 or 72, 0, (vp.X < 520) and 34 or 36)
        btnGrade2D.Text = ativo and "2D: ON" or "2D: OFF"
        btnGrade2D.TextSize = (vp.X < 520) and 12 or 13
        UITheme.SetButtonVariant(btnGrade2D, ativo and "green" or "neutral", ativo and 0.06 or 0.14)
    end
    atualizarVisualGrade2D = sincronizarBotao2D

    btnCamera.Activated:Connect(function()
        CameraManager.AlternarCameraLivre()
    end)

    btnGrade2D.Activated:Connect(function()
        local ativo = TableUI.AlternarVisivel()
        sincronizarBotao2D(ativo)
    end)

    CameraManager.AoMudarModoCamera(function(cameraLivre)
        sincronizarBotaoCamera(cameraLivre)
    end)
    sincronizarBotaoCamera(false)
    sincronizarBotao2D(TableUI.EstaVisivel())

    registrarLayoutResponsivo(function()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local topInset = math.max(GuiService:GetGuiInset().Y, 36)
        sincronizarBotaoCamera(CameraManager.EstaCameraLivre())
        sincronizarBotao2D(TableUI.EstaVisivel())
        if vp.X < 600 then
            layout.FillDirection = Enum.FillDirection.Vertical
            painelControlesMesa.Size = UDim2.new(0, 68, 0, 78)
            painelControlesMesa.Position = UDim2.new(1, -14, 0, topInset + 158)
        elseif vp.Y < 520 then
            layout.FillDirection = Enum.FillDirection.Horizontal
            painelControlesMesa.Size = UDim2.new(0, 178, 0, 38)
            painelControlesMesa.Position = UDim2.new(1, -108, 0, topInset + 10)
        else
            layout.FillDirection = Enum.FillDirection.Horizontal
            painelControlesMesa.Size = UDim2.new(0, 180, 0, 40)
            painelControlesMesa.Position = UDim2.new(1, -140, 0, topInset + 12)
        end
    end)
end

-- ==========================================
-- BOTÕES DE EMOTE / SINAIS (NA MESA — SEM EMOJIS)
-- ==========================================

function UIManager._CriarBotoesEmote()
    painelEmotes = Instance.new("Frame")
    painelEmotes.Name                   = "PainelEmotes"
    painelEmotes.Size                   = UDim2.new(0, 96, 0, 86)
    painelEmotes.Position               = UDim2.new(1, -16, 0.58, 0)
    painelEmotes.AnchorPoint            = Vector2.new(1, 0.5)
    painelEmotes.BackgroundTransparency = 1
    painelEmotes.Visible                = false
    painelEmotes.ZIndex                 = 20
    painelEmotes.Parent                 = painelTela

    local layout = Instance.new("UIListLayout", painelEmotes)
    layout.FillDirection       = Enum.FillDirection.Vertical
    layout.Padding             = UDim.new(0, 8)
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Right

    local function criarBotaoEmote(texto, nomeSinal)
        local btn = Instance.new("TextButton")
        btn.Name     = "Btn_" .. nomeSinal
        btn.Size     = UDim2.new(0, 94, 0, UserInputService.TouchEnabled and 44 or 36)
        btn.Text     = texto
        btn.TextSize = 13
        btn.ZIndex   = 21
        btn.Parent   = painelEmotes

        UITheme.StyleButton(btn, "neutral", {
            transparency = 0.14,
            borderThickness = 2.5,
        })

        btn.Activated:Connect(function()
            if callbackEmote then callbackEmote(nomeSinal) end
        end)
    end

    local ehSomenteTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
    criarBotaoEmote(ehSomenteTouch and "MÃO" or "[Q] MÃO",     "Sinal_Mao")
    criarBotaoEmote(ehSomenteTouch and "OLHAR" or "[E] OLHAR", "Sinal_Olhar")

    registrarLayoutResponsivo(function()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local topInset = math.max(GuiService:GetGuiInset().Y, 36)
        if vp.X < 600 then
            painelEmotes.Position = UDim2.new(1, -14, 0, topInset + 244)
            painelEmotes.AnchorPoint = Vector2.new(1, 0)
        elseif vp.Y < 520 then
            painelEmotes.Position = UDim2.new(1, -14, 0.56, 0)
            painelEmotes.AnchorPoint = Vector2.new(1, 0.5)
        else
            painelEmotes.Position = UDim2.new(1, -16, 0.58, 0)
            painelEmotes.AnchorPoint = Vector2.new(1, 0.5)
        end
    end)
end

function UIManager.DefinirTrucoPendente(pendente)
    trucoPendente = (pendente == true)
    HandUI.DefinirEstado(nil, nil, trucoPendente, nil)
    if trucoPendente then
        UIManager.OcultarOpcoesJogada()
        HandUI.RestaurarCartaPendente()
    end
    if btnTruco then
        btnTruco.Visible = estaSentado and eMinhaVez and possoPedirTruco and not trucoPendente and valorRodadaAtual < 12
    end
end

function UIManager.ConfirmarCartaJogadaLocal(cardId)
    HandUI.ConfirmarCartaJogada(cardId)
end

function UIManager.PermitirTruco(permitido)
    possoPedirTruco = permitido
    if btnTruco then
        btnTruco.Visible = estaSentado and eMinhaVez and possoPedirTruco and not trucoPendente and valorRodadaAtual < 12
    end
end

function UIManager.DefinirVira(val, naipe)
    viraAtual = { valor = val, naipe = naipe }
    ScoreUI.DefinirVira(val, naipe, dadosJogador.SkinEquipada or "Padrao", estaSentado or (modoTutorialHandlers ~= nil))
    HandUI.DefinirVira({ Value = val, Suit = naipe })
    TableUI.DefinirVira(val)
end

function UIManager._CriarMenuAdmin()
    if jogadorLocal.UserId ~= 164867918 then return end

    local painelAdmin = Instance.new("Frame")
    painelAdmin.Name        = "PainelAdmin"
    painelAdmin.Size        = UDim2.new(0, 276, 0, 188)
    painelAdmin.Position    = UDim2.new(0.5, 0, 0, 14)
    painelAdmin.AnchorPoint = Vector2.new(0.5, 0)
    painelAdmin.Visible     = false
    painelAdmin.ZIndex      = 200
    painelAdmin.Parent      = painelTela

    UITheme.ApplyPanel(painelAdmin, { transparency = 0.10, borderThickness = 3 })
    local hdr = UITheme.CreateHeaderBar(painelAdmin, "PAINEL ADMIN (F4)", C.Gold, 38, 201)
    local hdrTitle = hdr:FindFirstChild("HeaderTitle")
    if hdrTitle and hdrTitle:IsA("TextLabel") then
        hdrTitle.TextSize = 16
    end

    local inputNome = Instance.new("TextBox", painelAdmin)
    inputNome.Size = UDim2.new(0.9, 0, 0, 34)
    inputNome.Position = UDim2.new(0.05, 0, 0, 48)
    inputNome.Text = jogadorLocal.Name
    inputNome.ZIndex = 202
    UITheme.StyleInput(inputNome, "Nome do Jogador", 14)

    local inputValor = Instance.new("TextBox", painelAdmin)
    inputValor.Size = UDim2.new(0.9, 0, 0, 34)
    inputValor.Position = UDim2.new(0.05, 0, 0, 90)
    inputValor.Text = "300"
    inputValor.ZIndex = 202
    UITheme.StyleInput(inputValor, "Quantidade", 14)

    local btnAdd = Instance.new("TextButton", painelAdmin)
    btnAdd.Size = UDim2.new(0.42, 0, 0, 36)
    btnAdd.Position = UDim2.new(0.05, 0, 0, 136)
    btnAdd.Text = "+ DAR PTS"
    btnAdd.TextSize = 13
    btnAdd.ZIndex = 202
    UITheme.StyleButton(btnAdd, "green", { transparency = 0.04, borderThickness = 2 })

    local btnRem = Instance.new("TextButton", painelAdmin)
    btnRem.Size = UDim2.new(0.42, 0, 0, 36)
    btnRem.Position = UDim2.new(0.53, 0, 0, 136)
    btnRem.Text = "- TIRAR PTS"
    btnRem.TextSize = 13
    btnRem.ZIndex = 202
    UITheme.StyleButton(btnRem, "red", { transparency = 0.04, borderThickness = 2 })

    btnAdd.Activated:Connect(function()
        Eventos.AdminActionEvent:FireServer("Adicionar", inputNome.Text, inputValor.Text)
    end)
    btnRem.Activated:Connect(function()
        Eventos.AdminActionEvent:FireServer("Remover", inputNome.Text, inputValor.Text)
    end)

    UserInputService.InputBegan:Connect(function(input, emChat)
        if not emChat and input.KeyCode == Enum.KeyCode.F4 then
            painelAdmin.Visible = not painelAdmin.Visible
        end
    end)
end

function UIManager._CriarMenuCorte()
    painelCorte = Instance.new("Frame")
    painelCorte.Name        = "PainelCorte"
    painelCorte.Size        = UDim2.new(0.92, 0, 0, 196)
    painelCorte.Position    = UDim2.new(0.5, 0, 0.45, 0)
    painelCorte.AnchorPoint = Vector2.new(0.5, 0.5)
    painelCorte.Visible     = false
    painelCorte.ZIndex      = 110
    painelCorte.Parent      = painelTela

    local constraintCorte = Instance.new("UISizeConstraint", painelCorte)
    constraintCorte.MaxSize = Vector2.new(396, 200)

    UITheme.ApplyPanel(painelCorte, { transparency = 0.10, borderThickness = 3 })
    local _, tituloCorte = UITheme.CreateHeaderBar(painelCorte, "SUA VEZ DE CORTAR", C.Gold, 48, 111)
    tituloCorte.TextXAlignment = Enum.TextXAlignment.Center
    tituloCorte.Size = UDim2.new(1, -16, 1, -4)
    tituloCorte.Position = UDim2.new(0, 8, 0, 0)

    local fundoBarraTimer = Instance.new("Frame")
    fundoBarraTimer.Size             = UDim2.new(1, -24, 0, 10)
    fundoBarraTimer.Position         = UDim2.new(0.5, 0, 1, -14)
    fundoBarraTimer.AnchorPoint      = Vector2.new(0.5, 1)
    fundoBarraTimer.BackgroundColor3 = C.PaperSoft
    fundoBarraTimer.BorderSizePixel  = 0
    fundoBarraTimer.ZIndex           = 111
    fundoBarraTimer.Parent           = painelCorte
    UITheme.AddBorder(fundoBarraTimer, 2, C.Border, 0)

    barraTempoCorte = Instance.new("Frame")
    barraTempoCorte.Size             = UDim2.new(1, 0, 1, 0)
    barraTempoCorte.BackgroundColor3 = C.Blue
    barraTempoCorte.BorderSizePixel  = 0
    barraTempoCorte.ZIndex           = 112
    barraTempoCorte.Parent           = fundoBarraTimer

    local containerBotoes = Instance.new("Frame")
    containerBotoes.Size                   = UDim2.new(0.9, 0, 0, 74)
    containerBotoes.Position               = UDim2.new(0.5, 0, 0.56, 0)
    containerBotoes.AnchorPoint            = Vector2.new(0.5, 0.5)
    containerBotoes.BackgroundTransparency = 1
    containerBotoes.ZIndex                 = 111
    containerBotoes.Parent                 = painelCorte

    local layoutBotoes = Instance.new("UIListLayout")
    layoutBotoes.FillDirection       = Enum.FillDirection.Horizontal
    layoutBotoes.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layoutBotoes.VerticalAlignment   = Enum.VerticalAlignment.Center
    layoutBotoes.Padding             = UDim.new(0, 18)
    layoutBotoes.Parent              = containerBotoes

    local function criarBotaoCorte(texto, variante)
        local btn = Instance.new("TextButton")
        btn.Text     = texto
        btn.Size     = UDim2.new(0, 94, 0, 66)
        btn.TextSize = 24
        btn.ZIndex   = 112
        btn.Parent   = containerBotoes

        UITheme.StyleButton(btn, variante, { transparency = 0.04, borderThickness = 2.5 })

        btn.Activated:Connect(function()
            painelCorte.Visible = false
            Eventos.GameStatusEvent:FireServer("CutAction", tonumber(string.sub(texto, 1, 1)))
        end)
    end

    criarBotaoCorte("1x", "green")
    criarBotaoCorte("2x", "blue")
    criarBotaoCorte("3x", "gold")
end

function UIManager.MostrarOpcoesCorte(tempoLimite)
    if painelCorte then
        tokenCorte += 1
        local meuToken = tokenCorte
        if tweenCorteAtivo then
            pcall(function() tweenCorteAtivo:Cancel() end)
            tweenCorteAtivo = nil
        end
        painelCorte.Visible  = true
        barraTempoCorte.Size = UDim2.new(1, 0, 1, 0)
        local duracao = math.max(tonumber(tempoLimite) or 10, 0.1)
        local tweenInfo = TweenInfo.new(duracao, Enum.EasingStyle.Linear)
        tweenCorteAtivo = TweenService:Create(barraTempoCorte, tweenInfo, {Size = UDim2.new(0, 0, 1, 0)})
        tweenCorteAtivo:Play()

        task.delay(duracao + 0.5, function()
            if tokenCorte == meuToken and painelCorte and painelCorte.Visible then
                painelCorte.Visible = false
            end
        end)
    end
end

function UIManager.OcultarMenuCorte()
    tokenCorte += 1
    if tweenCorteAtivo then
        pcall(function() tweenCorteAtivo:Cancel() end)
        tweenCorteAtivo = nil
    end
    if painelCorte then painelCorte.Visible = false end
end

-- ==========================================
-- MENU / MODAL MÃO DE ONZE
-- ==========================================

function UIManager._CriarMenuMaoDeOnze()
    painelMaoDeOnze = Instance.new("Frame")
    painelMaoDeOnze.Name          = "PainelMaoDeOnze"
    painelMaoDeOnze.Position      = UDim2.new(0.5, 0, 0.44, 0)
    painelMaoDeOnze.AnchorPoint   = Vector2.new(0.5, 0.5)
    painelMaoDeOnze.Size          = UDim2.new(0.9, 0, 0, 0)
    painelMaoDeOnze.AutomaticSize = Enum.AutomaticSize.Y
    painelMaoDeOnze.ZIndex        = 160
    painelMaoDeOnze.Visible       = false
    painelMaoDeOnze.Parent        = painelTela

    UITheme.ApplyPanel(painelMaoDeOnze, {
        transparency = 0.10,
        borderThickness = 3,
    })

    local constraint = Instance.new("UISizeConstraint", painelMaoDeOnze)
    constraint.MaxSize = Vector2.new(450, 340)

    local layoutRaiz = Instance.new("UIListLayout", painelMaoDeOnze)
    layoutRaiz.FillDirection       = Enum.FillDirection.Vertical
    layoutRaiz.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layoutRaiz.SortOrder           = Enum.SortOrder.LayoutOrder
    layoutRaiz.Padding             = UDim.new(0, 0)

    -- Faixa de cabeçalho (LayoutOrder = 1)
    local faixa = Instance.new("Frame")
    faixa.Name                   = "FaixaMaoDeOnze"
    faixa.Size                   = UDim2.new(1, 0, 0, 46)
    faixa.BackgroundColor3       = C.Gold
    faixa.BackgroundTransparency = 0.06
    faixa.BorderSizePixel        = 0
    faixa.LayoutOrder            = 1
    faixa.ZIndex                 = 161
    faixa.Parent                 = painelMaoDeOnze

    local div = Instance.new("Frame", faixa)
    div.Size             = UDim2.new(1, 0, 0, 3)
    div.Position         = UDim2.new(0, 0, 1, 0)
    div.AnchorPoint      = Vector2.new(0, 1)
    div.BackgroundColor3 = C.Border
    div.BorderSizePixel  = 0
    div.ZIndex           = 162

    local titulo = Instance.new("TextLabel", faixa)
    titulo.Name                   = "Titulo"
    titulo.Size                   = UDim2.new(1, -16, 1, -4)
    titulo.Position               = UDim2.new(0, 8, 0, 0)
    titulo.BackgroundTransparency = 1
    titulo.Text                   = "MÃO DE ONZE (VALE 3 PONTOS)"
    titulo.TextColor3             = C.Ink
    titulo.Font                   = F.Title
    titulo.TextSize               = 19
    titulo.ZIndex                 = 162

    -- Corpo interno (LayoutOrder = 2)
    local corpo = Instance.new("Frame")
    corpo.Name                   = "CorpoMaoDeOnze"
    corpo.Size                   = UDim2.new(1, 0, 0, 0)
    corpo.AutomaticSize          = Enum.AutomaticSize.Y
    corpo.BackgroundTransparency = 1
    corpo.LayoutOrder            = 2
    corpo.ZIndex                 = 161
    corpo.Parent                 = painelMaoDeOnze

    local padding = Instance.new("UIPadding", corpo)
    padding.PaddingTop    = UDim.new(0, 12)
    padding.PaddingBottom = UDim.new(0, 14)
    padding.PaddingLeft   = UDim.new(0, 14)
    padding.PaddingRight  = UDim.new(0, 14)

    local layout = Instance.new("UIListLayout", corpo)
    layout.FillDirection       = Enum.FillDirection.Vertical
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.SortOrder           = Enum.SortOrder.LayoutOrder
    layout.Padding             = UDim.new(0, 10)

    -- Subtítulo (LayoutOrder = 1)
    local subtitulo = Instance.new("TextLabel")
    subtitulo.Name                   = "Subtitulo"
    subtitulo.LayoutOrder            = 1
    subtitulo.Size                   = UDim2.new(1, 0, 0, 20)
    subtitulo.BackgroundTransparency = 1
    subtitulo.Text                   = "Cartas do seu Parceiro:"
    subtitulo.TextColor3             = C.Ink
    subtitulo.Font                   = F.Title
    subtitulo.TextSize               = 15
    subtitulo.ZIndex                 = 162
    subtitulo.Parent                 = corpo

    -- Container Cartas Parceiro (LayoutOrder = 2)
    containerCartasParceiro = Instance.new("Frame")
    containerCartasParceiro.Name                   = "ContainerCartasParceiro"
    containerCartasParceiro.LayoutOrder            = 2
    containerCartasParceiro.Size                   = UDim2.new(1, 0, 0, 122)
    containerCartasParceiro.BackgroundTransparency = 1
    containerCartasParceiro.ZIndex                 = 162
    containerCartasParceiro.Parent                 = corpo

    local layoutCartas = Instance.new("UIListLayout", containerCartasParceiro)
    layoutCartas.FillDirection       = Enum.FillDirection.Horizontal
    layoutCartas.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layoutCartas.VerticalAlignment   = Enum.VerticalAlignment.Center
    layoutCartas.Padding             = UDim.new(0, 10)

    -- StatusLabel (LayoutOrder = 3)
    statusLabelMaoDeOnze = Instance.new("TextLabel")
    statusLabelMaoDeOnze.Name                   = "StatusLabel"
    statusLabelMaoDeOnze.LayoutOrder            = 3
    statusLabelMaoDeOnze.Size                   = UDim2.new(1, 0, 0, 20)
    statusLabelMaoDeOnze.BackgroundTransparency = 1
    statusLabelMaoDeOnze.Text                   = "Analise o jogo e decida com sua dupla!"
    statusLabelMaoDeOnze.TextColor3             = C.InkMuted
    statusLabelMaoDeOnze.Font                   = F.Body
    statusLabelMaoDeOnze.TextSize               = 14
    statusLabelMaoDeOnze.ZIndex                 = 162
    statusLabelMaoDeOnze.Parent                 = corpo

    -- Container de Botões (LayoutOrder = 4)
    local containerBotoes = Instance.new("Frame")
    containerBotoes.Name                   = "ContainerBotoes"
    containerBotoes.LayoutOrder            = 4
    containerBotoes.Size                   = UDim2.new(1, 0, 0, 44)
    containerBotoes.BackgroundTransparency = 1
    containerBotoes.ZIndex                 = 162
    containerBotoes.Parent                 = corpo

    local layoutBotoes = Instance.new("UIListLayout", containerBotoes)
    layoutBotoes.FillDirection       = Enum.FillDirection.Horizontal
    layoutBotoes.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layoutBotoes.VerticalAlignment   = Enum.VerticalAlignment.Center
    layoutBotoes.Padding             = UDim.new(0, 12)

    registrarLayoutResponsivo(function()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        if vp.Y < 520 then
            painelMaoDeOnze.Position = UDim2.new(0.5, 0, 0.38, 0)
            containerCartasParceiro.Size = UDim2.new(1, 0, 0, 88)
        else
            painelMaoDeOnze.Position = UDim2.new(0.5, 0, 0.44, 0)
            containerCartasParceiro.Size = UDim2.new(1, 0, 0, 122)
        end
    end)

    -- Botão JOGAR
    btnJogarMaoDeOnze = Instance.new("TextButton")
    btnJogarMaoDeOnze.Name     = "BtnJogar"
    btnJogarMaoDeOnze.Size     = UDim2.new(0.48, 0, 1, 0)
    btnJogarMaoDeOnze.Text     = "JOGAR (VALE 3)"
    btnJogarMaoDeOnze.TextSize = 15
    btnJogarMaoDeOnze.ZIndex   = 163
    btnJogarMaoDeOnze.Parent   = containerBotoes
    UITheme.StyleButton(btnJogarMaoDeOnze, "green", { transparency = 0.04, borderThickness = 2.5 })

    btnJogarMaoDeOnze.Activated:Connect(function()
        if statusLabelMaoDeOnze then statusLabelMaoDeOnze.Text = "Decisão enviada..." end
        btnJogarMaoDeOnze.Active = false
        btnCorrerMaoDeOnze.Active = false
        Eventos.GameStatusEvent:FireServer("HandOfElevenDecision", "JOGAR")
    end)

    -- Botão CORRER
    btnCorrerMaoDeOnze = Instance.new("TextButton")
    btnCorrerMaoDeOnze.Name     = "BtnCorrer"
    btnCorrerMaoDeOnze.Size     = UDim2.new(0.48, 0, 1, 0)
    btnCorrerMaoDeOnze.Text     = "CORRER (-1 PT)"
    btnCorrerMaoDeOnze.TextSize = 15
    btnCorrerMaoDeOnze.ZIndex   = 163
    btnCorrerMaoDeOnze.Parent   = containerBotoes
    UITheme.StyleButton(btnCorrerMaoDeOnze, "red", { transparency = 0.04, borderThickness = 2.5 })

    btnCorrerMaoDeOnze.Activated:Connect(function()
        if statusLabelMaoDeOnze then statusLabelMaoDeOnze.Text = "Decisão enviada..." end
        btnJogarMaoDeOnze.Active = false
        btnCorrerMaoDeOnze.Active = false
        Eventos.GameStatusEvent:FireServer("HandOfElevenDecision", "CORRER")
    end)
end

function UIManager.MostrarDecisaoMaoDeOnze(dados)
    if not painelMaoDeOnze or not containerCartasParceiro then return end

    for _, filho in ipairs(containerCartasParceiro:GetChildren()) do
        if not filho:IsA("UIListLayout") then
            filho:Destroy()
        end
    end

    local cartasParceiro = (type(dados) == "table" and dados.MaoParceiro) or dados

    if type(cartasParceiro) == "table" then
        for _, carta in ipairs(cartasParceiro) do
            if type(carta) == "table" and carta.Value and carta.Suit then
                local img = Instance.new("ImageLabel")
                img.Size                   = UDim2.new(0, 80, 0, 114)
                img.BackgroundTransparency = 1
                img.BorderSizePixel        = 0
                img.ZIndex                 = 163
                img.Parent                 = containerCartasParceiro
                UITheme.AddBorder(img, 2, C.Border, 0.15)

                CardSettings.AplicarSkinCarta(img, carta.Value, carta.Suit, false, "Padrao")
            end
        end
    end

    if statusLabelMaoDeOnze then
        statusLabelMaoDeOnze.Text = "Analise o jogo e decida com sua dupla!"
    end
    if btnJogarMaoDeOnze then
        btnJogarMaoDeOnze.Active = true
    end
    if btnCorrerMaoDeOnze then
        btnCorrerMaoDeOnze.Active = true
    end

    painelMaoDeOnze.Visible = true
end

function UIManager.OcultarDecisaoMaoDeOnze()
    if painelMaoDeOnze then
        painelMaoDeOnze.Visible = false
    end
end

function UIManager.MostrarAvisoFuga(texto)
    tokenAvisoFuga += 1
    local meuToken = tokenAvisoFuga
    if avisoFugaAtivo and avisoFugaAtivo.Parent then
        avisoFugaAtivo:Destroy()
    end

    local lblFuga = Instance.new("TextLabel")
    lblFuga.Size                   = UDim2.new(0.8, 0, 0.16, 0)
    lblFuga.Position               = UDim2.new(0.5, 0, 0.35, 0)
    lblFuga.AnchorPoint            = Vector2.new(0.5, 0.5)
    lblFuga.BackgroundTransparency = 1
    lblFuga.TextColor3             = C.RedHover
    lblFuga.Font                   = F.Title
    lblFuga.TextScaled             = true
    lblFuga.Text                   = texto
    lblFuga.ZIndex                 = 180
    lblFuga.Parent                 = painelTela
    local stroke = UITheme.AddTextOutline(lblFuga, 3.5, C.Border, 0)
    avisoFugaAtivo = lblFuga

    task.delay(2.5, function()
        if tokenAvisoFuga == meuToken and lblFuga and lblFuga.Parent then
            local tween = TweenService:Create(lblFuga, TweenInfo.new(0.5), {TextTransparency = 1})
            TweenService:Create(stroke, TweenInfo.new(0.5), {Transparency = 1}):Play()
            tween:Play()
            tween.Completed:Connect(function()
                if avisoFugaAtivo == lblFuga then avisoFugaAtivo = nil end
                if lblFuga and lblFuga.Parent then lblFuga:Destroy() end
            end)
        end
    end)
end

function UIManager.MostrarVencedorRodada(nomeEquipe, tipoEspecial)
    tokenVencedorRodada += 1
    local meuToken = tokenVencedorRodada
    if vencedorRodadaAtivo and vencedorRodadaAtivo.Parent then
        vencedorRodadaAtivo:Destroy()
    end

    local corTexto = C.Gold
    if tipoEspecial == "canga" then
        corTexto = Color3.fromRGB(255, 196, 62)
    elseif tipoEspecial == "onze" then
        corTexto = C.BlueHover
    elseif tipoEspecial == "ferro" then
        corTexto = C.RedHover
    end

    local lblVencedor = Instance.new("TextLabel")
    lblVencedor.Size                   = UDim2.new(0.82, 0, 0.16, 0)
    lblVencedor.Position               = UDim2.new(0.5, 0, 0.4, 0)
    lblVencedor.AnchorPoint            = Vector2.new(0.5, 0.5)
    lblVencedor.BackgroundTransparency = 1
    lblVencedor.TextColor3             = corTexto
    lblVencedor.Font                   = F.Title
    lblVencedor.TextScaled             = true
    lblVencedor.Text                   = nomeEquipe
    lblVencedor.ZIndex                 = 180
    lblVencedor.Parent                 = painelTela
    local stroke = UITheme.AddTextOutline(lblVencedor, 3.5, C.Border, 0)
    local sc = Instance.new("UIScale", lblVencedor)
    sc.Scale = 0.72
    TweenService:Create(sc, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
    vencedorRodadaAtivo = lblVencedor

    task.delay(2.4, function()
        if tokenVencedorRodada == meuToken and lblVencedor and lblVencedor.Parent then
            local tween = TweenService:Create(lblVencedor, TweenInfo.new(0.8), {TextTransparency = 1})
            TweenService:Create(stroke, TweenInfo.new(0.8), {Transparency = 1}):Play()
            tween:Play()
            tween.Completed:Connect(function()
                if vencedorRodadaAtivo == lblVencedor then vencedorRodadaAtivo = nil end
                if lblVencedor and lblVencedor.Parent then lblVencedor:Destroy() end
            end)
        end
    end)
end

function UIManager.MostrarVencedorPartida(dados, venceuLocal)
    tokenFimPartida += 1
    local meuToken = tokenFimPartida
    if modalFimPartidaAtivo and modalFimPartidaAtivo.Parent then
        modalFimPartidaAtivo:Destroy()
        modalFimPartidaAtivo = nil
    end

    local textoResumo = type(dados) == "table" and tostring(dados.Texto or "") or tostring(dados or "")
    local tituloTexto = (venceuLocal == true) and "VITÓRIA DA DUPLA!" or ((venceuLocal == false) and "DERROTA" or "FIM DE PARTIDA")
    local corHeader = (venceuLocal == true) and C.Gold or ((venceuLocal == false) and C.Red or C.Blue)
    local corTextoHeader = (venceuLocal == true) and C.Ink or C.White

    local overlay = Instance.new("Frame")
    overlay.Name                   = "ModalFimPartida"
    overlay.Size                   = UDim2.new(1, 0, 1, 0)
    overlay.BackgroundColor3       = Color3.fromRGB(22, 18, 14)
    overlay.BackgroundTransparency = 1
    overlay.ZIndex                 = 200
    overlay.Parent                 = painelTela
    modalFimPartidaAtivo = overlay

    local card = Instance.new("Frame")
    card.Size          = UDim2.new(0.90, 0, 0, 0)
    card.AutomaticSize = Enum.AutomaticSize.Y
    card.Position      = UDim2.new(0.5, 0, 0.46, 0)
    card.AnchorPoint   = Vector2.new(0.5, 0.5)
    card.ZIndex        = 201
    card.Parent        = overlay
    UITheme.ApplyPanel(card, { transparency = 0.06, borderThickness = 3 })

    local sizeConstraint = Instance.new("UISizeConstraint", card)
    sizeConstraint.MaxSize = Vector2.new(440, 280)

    local layoutCard = Instance.new("UIListLayout", card)
    layoutCard.FillDirection       = Enum.FillDirection.Vertical
    layoutCard.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layoutCard.SortOrder           = Enum.SortOrder.LayoutOrder

    local faixa = UITheme.CreateHeaderBar(card, tituloTexto, corHeader, 48, 202)
    faixa.LayoutOrder = 1
    local hdrLabel = faixa:FindFirstChild("HeaderTitle")
    if hdrLabel and hdrLabel:IsA("TextLabel") then
        hdrLabel.TextColor3 = corTextoHeader
    end

    local corpo = Instance.new("Frame", card)
    corpo.Size                   = UDim2.new(1, 0, 0, 0)
    corpo.AutomaticSize          = Enum.AutomaticSize.Y
    corpo.BackgroundTransparency = 1
    corpo.LayoutOrder            = 2
    corpo.ZIndex                 = 202

    local pad = Instance.new("UIPadding", corpo)
    pad.PaddingTop    = UDim.new(0, 14)
    pad.PaddingBottom = UDim.new(0, 16)
    pad.PaddingLeft   = UDim.new(0, 16)
    pad.PaddingRight  = UDim.new(0, 16)

    local layoutCorpo = Instance.new("UIListLayout", corpo)
    layoutCorpo.FillDirection       = Enum.FillDirection.Vertical
    layoutCorpo.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layoutCorpo.SortOrder           = Enum.SortOrder.LayoutOrder
    layoutCorpo.Padding             = UDim.new(0, 12)

    local lblResumo = Instance.new("TextLabel", corpo)
    lblResumo.LayoutOrder            = 1
    lblResumo.Size                   = UDim2.new(1, 0, 0, 48)
    lblResumo.BackgroundTransparency = 1
    lblResumo.Text                   = textoResumo
    lblResumo.TextColor3             = C.Ink
    lblResumo.Font                   = F.Title
    lblResumo.TextSize               = 19
    lblResumo.TextWrapped            = true
    lblResumo.ZIndex                 = 203

    local rowBtns = Instance.new("Frame", corpo)
    rowBtns.LayoutOrder            = 2
    rowBtns.Size                   = UDim2.new(1, 0, 0, 44)
    rowBtns.BackgroundTransparency = 1
    rowBtns.ZIndex                 = 203

    local layoutBtns = Instance.new("UIListLayout", rowBtns)
    layoutBtns.FillDirection       = Enum.FillDirection.Horizontal
    layoutBtns.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layoutBtns.VerticalAlignment   = Enum.VerticalAlignment.Center
    layoutBtns.Padding             = UDim.new(0, 12)

    local function fecharModal()
        tokenFimPartida += 1
        if overlay and overlay.Parent then
            overlay:Destroy()
        end
        if modalFimPartidaAtivo == overlay then
            modalFimPartidaAtivo = nil
        end
    end

    local btnRevanche = Instance.new("TextButton", rowBtns)
    btnRevanche.Size     = UDim2.new(0, 166, 0, 42)
    btnRevanche.Text     = "REVANCHE"
    btnRevanche.TextSize = 15
    btnRevanche.ZIndex   = 204
    UITheme.StyleButton(btnRevanche, "green", { transparency = 0.04, borderThickness = 2.5 })
    btnRevanche.Activated:Connect(fecharModal)

    local btnSair = Instance.new("TextButton", rowBtns)
    btnSair.Size     = UDim2.new(0, 166, 0, 42)
    btnSair.Text     = "SAIR DA MESA"
    btnSair.TextSize = 15
    btnSair.ZIndex   = 204
    UITheme.StyleButton(btnSair, "red", { transparency = 0.04, borderThickness = 2.5 })
    btnSair.Activated:Connect(function()
        fecharModal()
        local ev = matchmakingEvent or Eventos:FindFirstChild("MatchmakingEvent")
        if ev then
            ev:FireServer("SairMesa")
        end
    end)

    TweenService:Create(overlay, TweenInfo.new(0.35), {BackgroundTransparency = 0.42}):Play()

    if venceuLocal == true then
        local coresConfete = { C.Gold, C.Green, C.Blue, C.Red }
        for i = 1, 22 do
            local conf = Instance.new("Frame")
            conf.Size             = UDim2.new(0, math.random(8, 14), 0, math.random(8, 14))
            conf.Position         = UDim2.new(math.random(12, 88) / 100, 0, -0.05, 0)
            conf.Rotation         = math.random(0, 360)
            conf.BackgroundColor3 = coresConfete[(i % #coresConfete) + 1]
            conf.BorderSizePixel  = 0
            conf.ZIndex           = 205
            conf.Parent           = overlay
            local dur = 1.2 + (math.random(0, 90) / 100)
            local alvoX = conf.Position.X.Scale + (math.random(-12, 12) / 100)
            TweenService:Create(conf, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                Position = UDim2.new(alvoX, 0, 1.06, 0),
                Rotation = conf.Rotation + math.random(180, 540),
                BackgroundTransparency = 0.2,
            }):Play()
        end
    end

    task.delay(8.5, function()
        if tokenFimPartida == meuToken and overlay and overlay.Parent then
            local fade = TweenService:Create(overlay, TweenInfo.new(0.45), {BackgroundTransparency = 1})
            fade:Play()
            fade.Completed:Connect(fecharModal)
        end
    end)
end

function UIManager.DefinirVisibilidadeUIJogo(visivel)
    ScoreUI.DefinirVisibilidade(visivel)
    if visivel then LobbyUI.OcultarCodigoPrivado() end
    if btnTruco then btnTruco.Visible = false end
    if painelCorte then painelCorte.Visible = false end
    if not visivel then
        UIManager.OcultarDecisaoMaoDeOnze()
    end
end

function UIManager.DefinirMeuAssento(nomeAssento)
    assentoAtualRef = nomeAssento
    CameraManager.DefinirMeuAssento(nomeAssento)
    if estaSentado and mesaAtualRef and nomeAssento then
        CameraManager.AtivarModoMesa(mesaAtualRef, nomeAssento)
    end
end

function UIManager.DefinirCallbackEmote(callback)
    callbackEmote = callback
end

local sinaisAtivosPorJogador = {}

function UIManager.MostrarSinal(remetente, tipoSinal)
    if not remetente or not remetente.Character or not remetente.Character:FindFirstChild("Head") then return end
    local head = remetente.Character.Head

    -- Reutiliza/substitui BillboardGui e Highlight anteriores do mesmo remetente (P0-10)
    local prev = sinaisAtivosPorJogador[remetente]
    if prev then
        if prev.bg and prev.bg.Parent then prev.bg:Destroy() end
        if prev.destaque and prev.destaque.Parent then prev.destaque:Destroy() end
    end

    local tokenSinal = ((prev and prev.token) or 0) + 1

    local bg = Instance.new("BillboardGui")
    bg.Name        = "BillboardSinal"
    bg.Size        = UDim2.new(0, 152, 0, 42)
    bg.StudsOffset = Vector3.new(0, 2.2, 0)
    bg.Adornee     = head
    bg.AlwaysOnTop = true

    local card = Instance.new("Frame", bg)
    card.Size = UDim2.new(1, 0, 1, 0)
    UITheme.ApplyHud(card, { bg = C.GoldSoft, transparency = 0.08, borderThickness = 2.5 })

    local faixa = Instance.new("Frame", card)
    faixa.Size = UDim2.new(0, 8, 1, 0)
    faixa.BackgroundColor3 = C.Gold
    faixa.BorderSizePixel = 0

    local lbl = Instance.new("TextLabel", card)
    lbl.Size                   = UDim2.new(1, -16, 1, 0)
    lbl.Position               = UDim2.new(0, 12, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text                   = (tipoSinal == "Sinal_Mao" or tipoSinal == "LevantarMao") and "SINAL: MÃO!" or "SINAL: OLHAR!"
    lbl.TextColor3             = C.Ink
    lbl.Font                   = F.Title
    lbl.TextScaled             = true
    Instance.new("UITextSizeConstraint", lbl).MaxTextSize = 18

    bg.Parent = head

    local destaque = Instance.new("Highlight")
    destaque.Name             = "HighlightSinal"
    destaque.Adornee          = remetente.Character
    destaque.FillTransparency = 1
    destaque.OutlineColor     = C.Gold
    destaque.Parent           = remetente.Character

    sinaisAtivosPorJogador[remetente] = { bg = bg, destaque = destaque, token = tokenSinal }

    task.delay(2, function()
        local atual = sinaisAtivosPorJogador[remetente]
        if atual and atual.token == tokenSinal then
            sinaisAtivosPorJogador[remetente] = nil
        end
        if bg and bg.Parent then bg:Destroy() end
        if destaque and destaque.Parent then destaque:Destroy() end
    end)
end

-- ==========================================
-- SENTAR / LEVANTAR
-- ==========================================

function UIManager.DefinirSentado(s)
    estaSentado = s
    if s and TutorialMatch.EstaAtivo() then
        TutorialMatch.Encerrar()
    end
    TutorialUI.DefinirSentado(s)
    LobbyUI.DefinirSentado(s)
    if s then LeaderboardUI.Fechar() end
    if painelEmotes then painelEmotes.Visible = s end
    if painelControlesMesa then painelControlesMesa.Visible = s end
    if btnTruco    then btnTruco.Visible    = s and eMinhaVez and possoPedirTruco end
    if s then
        TableUI.DefinirVisivel(true)
        if atualizarVisualGrade2D then atualizarVisualGrade2D(true) end
        if mesaAtualRef and assentoAtualRef then
            CameraManager.AtivarModoMesa(mesaAtualRef, assentoAtualRef)
        end
    else
        assentoAtualRef = nil
        CameraManager.DesativarModoMesa()
        TableUI.DefinirVisivel(false)
        if atualizarVisualGrade2D then atualizarVisualGrade2D(false) end
        UIManager.ResetTotal()
    end
end

function UIManager.ResetTotal()
    viraAtual = nil
    imgViraAtual = nil
    eMinhaVez = false
    possoPedirTruco = true
    trucoPendente = false
    valorRodadaAtual = 1
    tokenAvisoFuga += 1
    tokenVencedorRodada += 1
    tokenFimPartida += 1

    if avisoFugaAtivo and avisoFugaAtivo.Parent then
        avisoFugaAtivo:Destroy()
    end
    avisoFugaAtivo = nil
    if vencedorRodadaAtivo and vencedorRodadaAtivo.Parent then
        vencedorRodadaAtivo:Destroy()
    end
    vencedorRodadaAtivo = nil
    if modalFimPartidaAtivo and modalFimPartidaAtivo.Parent then
        modalFimPartidaAtivo:Destroy()
    end
    modalFimPartidaAtivo = nil

    if btnTruco then
        btnTruco.Visible = false
    end
    if not estaSentado then
        LobbyUI.DefinirEstadoEsperaMesa(false)
    end

    SoundManager.DefinirModoTensao(false)
    TableUI.DefinirModoLateral(false)
    HandUI.DefinirVira(nil)
    HandUI.Limpar()
    TableUI.Limpar()
    ScoreUI.LimparVira()
    ScoreUI.DefinirVisibilidade(false)
    ScoreUI.OcultarPlacar()
    ScoreUI.AtualizarStatus("", 0)
    ScoreUI.AtualizarEstatisticas("Ninguém", 0, 0, false, nil)
    TrucoUI.Ocultar()
    UIManager.OcultarOpcoesJogada()
    UIManager.OcultarMenuCorte()
    UIManager.OcultarDecisaoMaoDeOnze()
end

function UIManager.AtualizarTurno(nomeJogador, numQueda)
    eMinhaVez = (nomeJogador == jogadorLocal.Name)
    HandUI.RestaurarCartaPendente()
    HandUI.DefinirEstado(eMinhaVez, numQueda, trucoPendente, nil)

    if btnTruco then
        btnTruco.Visible = estaSentado and eMinhaVez and possoPedirTruco and not trucoPendente

        if     valorRodadaAtual == 1  then btnTruco.Text = "TRUCO!"
        elseif valorRodadaAtual == 3  then btnTruco.Text = "SEIS!"
        elseif valorRodadaAtual == 6  then btnTruco.Text = "NOVE!"
        elseif valorRodadaAtual == 9  then btnTruco.Text = "DOZE!"
        else   btnTruco.Visible = false end
    end

    if eMinhaVez then
        UIManager.AtualizarStatus("SUA VEZ!", 0)
        if textoCronometro then textoCronometro.TextColor3 = C.Gold end
    else
        UIManager.AtualizarStatus("Vez de: " .. nomeJogador, 0)
        if textoCronometro then textoCronometro.TextColor3 = C.White end
    end
end

return UIManager
