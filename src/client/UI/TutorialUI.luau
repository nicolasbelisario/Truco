local GuideAvatar = require(script.Parent:WaitForChild("GuideAvatar"))
local UITheme = require(script.Parent:WaitForChild("UITheme"))

local TutorialUI = {}

local C = UITheme.Colors
local F = UITheme.Fonts

-- Referências de Slides
local menuTutorial, imgTutorial, textoTutorial, tituloTutorial, indicadorSlide
local btnAnteriorTut, btnProximoTut, btnTestarSoloSlide, btnInterativoSlide
local retratoSlide = nil
local slideAtualTutorial = 1

-- Referências de Boas-Vindas (1ª sessão / Barraca)
local backdropBoasVindas, modalBoasVindas, tituloBoasVindas, textoBoasVindas
local btnPularBoasVindas = nil
local btnAprenderBoasVindas = nil
local retratoBoasVindas = nil
local tutorialJaConcluido = false
local reaberturaAtual = false

local btnTutorialAbrir = nil
local estaSentado = false

-- Callbacks injetados pelo UIManager
local callbacksConfig = {
    onIniciarPartidaTutorial = nil,
    onIrMesaSolo = nil,
    onMarcarVisto = nil,
}

local SLIDES_TUTORIAL = {
    {
        Titulo = "O OBJETIVO",
        Texto  = "Bem-vindo ao Truco! O jogo é disputado em duplas (2 contra 2). O objetivo da sua equipe é alcançar 12 pontos antes dos adversários.",
        Imagem = "rbxassetid://94577408525560",
    },
    {
        Titulo = "A RODADA",
        Texto  = "Cada rodada (Mão) vale 1 ponto. Para ganhar, sua dupla precisa vencer 2 de 3 quedas. Cada jogador joga uma carta por queda, a mais forte vence.",
        Imagem = "rbxassetid://117539543208859",
    },
    {
        Titulo = "A FORÇA",
        Texto  = "A força das cartas normais, da mais fraca para a mais forte, é: 4, 5, 6, 7, Q, J, K, A, 2, 3. Naipe não importa aqui, apenas o número!",
        Imagem = "rbxassetid://73972302411191",
    },
    {
        Titulo = "AS MANILHAS",
        Texto  = "A Manilha é a carta logo acima da Vira (ex: Vira 5 -> Manilha 6). Suas Manilhas brilham em dourado na mão: ZAP (Paus) > COPAS > ESPADAS > OUROS!",
        Imagem = "rbxassetid://109233300765686",
    },
    {
        Titulo = "TRUCO!",
        Texto  = "Acha que tem cartas boas? Clique em TRUCO! Isso aumenta o valor da Mão para 3 pontos. Os adversários podem Aceitar (Descer), Fugir ou puxar SEIS (6)!",
        Imagem = "rbxassetid://86983343730484",
    },
    {
        Titulo = "PRONTO PARA JOGAR!",
        Texto  = "Jogue cartas Cobertas a partir da 2ª queda para esconder seu jogo e use os Sinais (Q / E) com seu parceiro. Teste agora na Mesa Solo contra Bots!",
        Imagem = "rbxassetid://75845041324394",
    },
}

local function notificarTutorialVisto()
    if callbacksConfig.onMarcarVisto then
        callbacksConfig.onMarcarVisto()
    end
end

local function atualizarSlideTutorial()
    if not menuTutorial then return end
    local dados = SLIDES_TUTORIAL[slideAtualTutorial]
    tituloTutorial.Text = dados.Titulo
    textoTutorial.Text  = dados.Texto
    if indicadorSlide then
        indicadorSlide.Text = string.format("%d / %d", slideAtualTutorial, #SLIDES_TUTORIAL)
    end

    if dados.Imagem ~= "" then
        imgTutorial.Image = dados.Imagem
        imgTutorial.BackgroundTransparency = 0.08
    else
        imgTutorial.Image = ""
        imgTutorial.BackgroundTransparency = 0.08
    end

    local ehUltimo = (slideAtualTutorial == #SLIDES_TUTORIAL)
    btnAnteriorTut.Visible = (slideAtualTutorial > 1)

    if btnInterativoSlide then
        btnInterativoSlide.Visible = (not estaSentado) and (not ehUltimo)
    end

    if ehUltimo then
        if btnTestarSoloSlide then
            btnTestarSoloSlide.Visible = not estaSentado
        end
        if not estaSentado then
            btnAnteriorTut.Size     = UDim2.new(0.24, 0, 0, 42)
            btnAnteriorTut.Position = UDim2.new(0.05, 0, 1, -54)
            btnAnteriorTut.Text     = "< VOLTAR"

            btnProximoTut.Size     = UDim2.new(0.24, 0, 0, 42)
            btnProximoTut.Position = UDim2.new(0.71, 0, 1, -54)
            btnProximoTut.Text     = "FECHAR"
            UITheme.SetButtonVariant(btnProximoTut, "neutral", 0.08)
        else
            btnAnteriorTut.Size     = UDim2.new(0.4, 0, 0, 44)
            btnAnteriorTut.Position = UDim2.new(0.07, 0, 1, -56)
            btnAnteriorTut.Text     = "< ANTERIOR"

            btnProximoTut.Size     = UDim2.new(0.4, 0, 0, 44)
            btnProximoTut.Position = UDim2.new(0.53, 0, 1, -56)
            btnProximoTut.Text     = "ENTENDI!"
            UITheme.SetButtonVariant(btnProximoTut, "blue", 0.04)
        end
    else
        if btnTestarSoloSlide then
            btnTestarSoloSlide.Visible = false
        end
        btnAnteriorTut.Size     = UDim2.new(0.36, 0, 0, 42)
        btnAnteriorTut.Position = UDim2.new(0.06, 0, 1, -54)
        btnAnteriorTut.Text     = "< ANTERIOR"

        btnProximoTut.Size     = UDim2.new(0.36, 0, 0, 42)
        btnProximoTut.Position = UDim2.new(0.58, 0, 1, -54)
        btnProximoTut.Text     = "PRÓXIMO >"
        UITheme.SetButtonVariant(btnProximoTut, "green", 0.04)
    end

    if retratoSlide then
        retratoSlide:PulsarFala()
    end
end

local function criarModalBoasVindas(pai)
    backdropBoasVindas = Instance.new("Frame")
    backdropBoasVindas.Name = "BackdropBoasVindasTutorial"
    backdropBoasVindas.Size = UDim2.new(1, 0, 1, 0)
    backdropBoasVindas.BackgroundColor3 = Color3.fromRGB(22, 20, 18)
    backdropBoasVindas.BackgroundTransparency = 0.55
    backdropBoasVindas.Visible = false
    backdropBoasVindas.Active = true
    backdropBoasVindas.ZIndex = 135
    backdropBoasVindas.Parent = pai

    modalBoasVindas = Instance.new("Frame")
    modalBoasVindas.Name = "ModalBoasVindasTutorial"
    modalBoasVindas.Size = UDim2.new(0.92, 0, 0.88, 0)
    modalBoasVindas.Position = UDim2.new(0.5, 0, 0.5, 0)
    modalBoasVindas.AnchorPoint = Vector2.new(0.5, 0.5)
    modalBoasVindas.ZIndex = 136
    modalBoasVindas.Parent = backdropBoasVindas

    UITheme.ApplyPanel(modalBoasVindas, {
        transparency = 0.10,
        borderThickness = 3,
    })

    local sizeCons = Instance.new("UISizeConstraint", modalBoasVindas)
    sizeCons.MaxSize = Vector2.new(530, 360)

    -- Faixa de cabeçalho
    local header, hdrTitle = UITheme.CreateHeaderBar(modalBoasVindas, "GOSTARIA DE APRENDER A JOGAR?", C.Gold, 48, 137)
    tituloBoasVindas = hdrTitle
    tituloBoasVindas.Name = "TituloBoasVindas"
    tituloBoasVindas.TextScaled = true
    Instance.new("UITextSizeConstraint", tituloBoasVindas).MaxTextSize = 20

    local btnFecharX = Instance.new("TextButton", header)
    btnFecharX.Name = "BtnFecharBoasVindas"
    btnFecharX.Position = UDim2.new(1, -8, 0.5, -1)
    btnFecharX.AnchorPoint = Vector2.new(1, 0.5)
    btnFecharX.ZIndex = 139
    UITheme.StyleCloseButton(btnFecharX, 32)
    btnFecharX.Activated:Connect(function()
        TutorialUI.FecharBoasVindas(true)
    end)

    -- Personagem guia da barraca do tutorial (copinhodecocacola) no cantinho esquerdo
    retratoBoasVindas = GuideAvatar.CriarRetrato(modalBoasVindas, {
        Name = "RetratoBoasVindasGuia",
        Size = UDim2.new(0, 108, 0, 128),
        Position = UDim2.new(0, 16, 0, 58),
        AnchorPoint = Vector2.new(0, 0),
        ZIndex = 137,
        MostrarTag = true,
        DistanciaCamera = 3.85,
        FieldOfView = 36,
    })

    -- Caixa de fala clara e pontuda
    local caixaFala = Instance.new("Frame", modalBoasVindas)
    caixaFala.Size = UDim2.new(1, -152, 0, 128)
    caixaFala.Position = UDim2.new(0, 136, 0, 58)
    caixaFala.ZIndex = 137
    UITheme.ApplyCard(caixaFala, { bg = C.Card, transparency = 0.08, borderThickness = 2 })

    local padFala = Instance.new("UIPadding", caixaFala)
    padFala.PaddingTop = UDim.new(0, 8)
    padFala.PaddingBottom = UDim.new(0, 8)
    padFala.PaddingLeft = UDim.new(0, 10)
    padFala.PaddingRight = UDim.new(0, 10)

    textoBoasVindas = Instance.new("TextLabel", caixaFala)
    textoBoasVindas.Name = "TextoBoasVindas"
    textoBoasVindas.Size = UDim2.new(1, 0, 1, 0)
    textoBoasVindas.BackgroundTransparency = 1
    textoBoasVindas.Text = "Oi! Eu sou a guia do Truco Paulista.\n\nAprenda Manilhas, TRUCO e SEIS em 1 minuto e ganhe +60 Pontos!"
    textoBoasVindas.TextColor3 = C.Ink
    textoBoasVindas.Font = F.Body
    textoBoasVindas.TextScaled = true
    textoBoasVindas.TextWrapped = true
    textoBoasVindas.TextXAlignment = Enum.TextXAlignment.Left
    textoBoasVindas.TextYAlignment = Enum.TextYAlignment.Top
    textoBoasVindas.ZIndex = 138
    Instance.new("UITextSizeConstraint", textoBoasVindas).MaxTextSize = 16

    -- 2 CTAs principais claros (sem paralisia de escolha - P1-5)
    local btnAprender = Instance.new("TextButton", modalBoasVindas)
    btnAprender.Name = "BtnIniciarTutorialInterativo"
    btnAprender.Size = UDim2.new(1, -32, 0, 46)
    btnAprender.Position = UDim2.new(0.5, 0, 1, -142)
    btnAprender.AnchorPoint = Vector2.new(0.5, 0)
    btnAprender.Text = "APRENDER EM 1 MIN (+60 PTS)"
    btnAprender.TextSize = 15
    btnAprender.ZIndex = 138
    UITheme.StyleButton(btnAprender, "green", { transparency = 0.04, borderThickness = 2.5 })
    btnAprenderBoasVindas = btnAprender

    btnAprender.Activated:Connect(function()
        TutorialUI.FecharBoasVindas(false)
        if callbacksConfig.onIniciarPartidaTutorial then
            callbacksConfig.onIniciarPartidaTutorial()
        end
    end)

    local btnMesaSolo = Instance.new("TextButton", modalBoasVindas)
    btnMesaSolo.Name = "BtnIrMesaSoloBoasVindas"
    btnMesaSolo.Size = UDim2.new(1, -32, 0, 42)
    btnMesaSolo.Position = UDim2.new(0.5, 0, 1, -90)
    btnMesaSolo.AnchorPoint = Vector2.new(0.5, 0)
    btnMesaSolo.Text = "JOGAR AGORA (MESA SOLO)"
    btnMesaSolo.TextSize = 15
    btnMesaSolo.ZIndex = 138
    UITheme.StyleButton(btnMesaSolo, "gold", { transparency = 0.06, borderThickness = 2 })

    btnMesaSolo.Activated:Connect(function()
        TutorialUI.FecharBoasVindas(true)
        if callbacksConfig.onIrMesaSolo then
            callbacksConfig.onIrMesaSolo()
        end
    end)

    -- Links secundários compactos no rodapé
    local btnSlides = Instance.new("TextButton", modalBoasVindas)
    btnSlides.Name = "BtnAbrirSlides"
    btnSlides.Size = UDim2.new(0.46, -12, 0, 34)
    btnSlides.Position = UDim2.new(0, 16, 1, -42)
    btnSlides.Text = "Ver Slides"
    btnSlides.TextSize = 13
    btnSlides.ZIndex = 138
    UITheme.StyleButton(btnSlides, "blue", { transparency = 0.08, borderThickness = 2 })

    btnSlides.Activated:Connect(function()
        TutorialUI.FecharBoasVindas(true)
        TutorialUI.Mostrar(true)
    end)

    btnPularBoasVindas = Instance.new("TextButton", modalBoasVindas)
    btnPularBoasVindas.Name = "BtnPularTutorial"
    btnPularBoasVindas.Size = UDim2.new(0.46, -12, 0, 34)
    btnPularBoasVindas.Position = UDim2.new(1, -16, 1, -42)
    btnPularBoasVindas.AnchorPoint = Vector2.new(1, 0)
    btnPularBoasVindas.Text = "Já sei jogar"
    btnPularBoasVindas.TextSize = 13
    btnPularBoasVindas.ZIndex = 138
    UITheme.StyleButton(btnPularBoasVindas, "neutral", { transparency = 0.16, borderThickness = 2 })

    btnPularBoasVindas.Activated:Connect(function()
        TutorialUI.FecharBoasVindas(true)
    end)
end

function TutorialUI.Inicializar(pai, containerMenu, callbacks)
    if type(callbacks) == "table" then
        callbacksConfig.onIniciarPartidaTutorial = callbacks.onIniciarPartidaTutorial
        callbacksConfig.onIrMesaSolo = callbacks.onIrMesaSolo
        callbacksConfig.onMarcarVisto = callbacks.onMarcarVisto
    end

    if containerMenu then
        btnTutorialAbrir = UITheme.CreateSidebarButton(containerMenu, "BtnTutorial", "AJUDA", C.Blue, 3, 41)
        btnTutorialAbrir.Activated:Connect(function()
            TutorialUI.Alternar()
        end)
    end

    -- Modal de boas-vindas (1ª sessão + barraca do tutorial)
    criarModalBoasVindas(pai)

    -- Modal principal de slides (claro, meio transparente, pontudo)
    menuTutorial = Instance.new("Frame")
    menuTutorial.Name        = "MenuTutorial"
    menuTutorial.Size        = UDim2.new(0.92, 0, 0.86, 0)
    menuTutorial.Position    = UDim2.new(0.5, 0, 0.5, 0)
    menuTutorial.AnchorPoint = Vector2.new(0.5, 0.5)
    menuTutorial.Visible     = false
    menuTutorial.ZIndex      = 60
    menuTutorial.Parent      = pai

    UITheme.ApplyPanel(menuTutorial, {
        transparency = 0.10,
        borderThickness = 3,
    })

    local sizeCons = Instance.new("UISizeConstraint", menuTutorial)
    sizeCons.MaxSize = Vector2.new(580, 535)

    -- Faixa de cabeçalho
    local header = Instance.new("Frame", menuTutorial)
    header.Name = "HeaderTutorial"
    header.Size = UDim2.new(1, 0, 0, 64)
    header.BackgroundColor3 = C.Gold
    header.BackgroundTransparency = 0.08
    header.BorderSizePixel = 0
    header.ZIndex = 61

    local divHeader = Instance.new("Frame", header)
    divHeader.Size = UDim2.new(1, 0, 0, 3)
    divHeader.Position = UDim2.new(0, 0, 1, 0)
    divHeader.AnchorPoint = Vector2.new(0, 1)
    divHeader.BackgroundColor3 = C.Border
    divHeader.BorderSizePixel = 0
    divHeader.ZIndex = 62

    -- Mini retrato quadrado da personagem guia no cantinho esquerdo do header
    retratoSlide = GuideAvatar.CriarRetrato(header, {
        Name = "RetratoSlideGuia",
        Size = UDim2.new(0, 50, 0, 50),
        Position = UDim2.new(0, 10, 0.5, -1),
        AnchorPoint = Vector2.new(0, 0.5),
        ZIndex = 63,
        MostrarTag = false,
        DistanciaCamera = 3.6,
        FieldOfView = 35,
    })

    -- Botão fechar
    local btnFechar = Instance.new("TextButton", header)
    btnFechar.Name        = "BtnFechar"
    btnFechar.Position    = UDim2.new(1, -10, 0.5, -1)
    btnFechar.AnchorPoint = Vector2.new(1, 0.5)
    btnFechar.ZIndex      = 63
    UITheme.StyleCloseButton(btnFechar, 34)

    btnFechar.Activated:Connect(function()
        notificarTutorialVisto()
        TutorialUI.Mostrar(false)
    end)

    -- Título do slide
    tituloTutorial = Instance.new("TextLabel", header)
    tituloTutorial.Size                   = UDim2.new(1, -124, 0, 30)
    tituloTutorial.Position               = UDim2.new(0, 72, 0, 8)
    tituloTutorial.BackgroundTransparency = 1
    tituloTutorial.TextColor3             = C.Ink
    tituloTutorial.Font                   = F.Title
    tituloTutorial.TextScaled             = true
    tituloTutorial.TextXAlignment         = Enum.TextXAlignment.Left
    tituloTutorial.ZIndex                 = 62
    Instance.new("UITextSizeConstraint", tituloTutorial).MaxTextSize = 23

    indicadorSlide = Instance.new("TextLabel", header)
    indicadorSlide.Size                   = UDim2.new(0.4, 0, 0, 16)
    indicadorSlide.Position               = UDim2.new(0, 72, 0, 39)
    indicadorSlide.BackgroundTransparency = 1
    indicadorSlide.TextColor3             = C.InkMuted
    indicadorSlide.Font                   = F.Compact
    indicadorSlide.TextSize               = 12
    indicadorSlide.TextXAlignment         = Enum.TextXAlignment.Left
    indicadorSlide.Text                   = "1 / 6"
    indicadorSlide.ZIndex                 = 62

    -- Imagem do slide (bordas pontudas)
    imgTutorial = Instance.new("ImageLabel", menuTutorial)
    imgTutorial.Size                   = UDim2.new(0.88, 0, 0.30, 0)
    imgTutorial.Position               = UDim2.new(0.5, 0, 0, 72)
    imgTutorial.AnchorPoint            = Vector2.new(0.5, 0)
    imgTutorial.BackgroundColor3       = C.Card
    imgTutorial.BackgroundTransparency = 0.08
    imgTutorial.BorderSizePixel        = 0
    imgTutorial.ScaleType              = Enum.ScaleType.Fit
    imgTutorial.ZIndex                 = 61
    UITheme.AddBorder(imgTutorial, 2.5, C.Border, 0)

    -- Texto do slide dentro de uma caixa de papel limpa sem sobrepor botões no mobile landscape
    local caixaTexto = Instance.new("Frame", menuTutorial)
    caixaTexto.Size        = UDim2.new(0.88, 0, 0.28, 0)
    caixaTexto.Position    = UDim2.new(0.5, 0, 0.48, 0)
    caixaTexto.AnchorPoint = Vector2.new(0.5, 0)
    caixaTexto.ZIndex      = 61
    UITheme.ApplyCard(caixaTexto, { bg = C.Card, transparency = 0.08, borderThickness = 2 })

    local padTxt = Instance.new("UIPadding", caixaTexto)
    padTxt.PaddingTop = UDim.new(0, 6)
    padTxt.PaddingBottom = UDim.new(0, 6)
    padTxt.PaddingLeft = UDim.new(0, 10)
    padTxt.PaddingRight = UDim.new(0, 10)

    textoTutorial = Instance.new("TextLabel", caixaTexto)
    textoTutorial.Size                   = UDim2.new(1, 0, 1, 0)
    textoTutorial.BackgroundTransparency = 1
    textoTutorial.TextColor3             = C.Ink
    textoTutorial.Font                   = F.Body
    textoTutorial.TextScaled             = true
    textoTutorial.TextWrapped            = true
    textoTutorial.ZIndex                 = 62
    Instance.new("UITextSizeConstraint", textoTutorial).MaxTextSize = 17

    -- Botão opcional para abrir a Partida Tutorial Interativa a partir dos slides
    btnInterativoSlide = Instance.new("TextButton", menuTutorial)
    btnInterativoSlide.Name        = "BtnPartidaInterativaSlide"
    btnInterativoSlide.Size        = UDim2.new(0.68, 0, 0, 34)
    btnInterativoSlide.Position    = UDim2.new(0.5, 0, 1, -98)
    btnInterativoSlide.AnchorPoint = Vector2.new(0.5, 0)
    btnInterativoSlide.Text        = "FAZER PARTIDA TUTORIAL INTERATIVA"
    btnInterativoSlide.TextSize    = 13
    btnInterativoSlide.ZIndex      = 62
    UITheme.StyleButton(btnInterativoSlide, "gold", { transparency = 0.06, borderThickness = 2 })

    btnInterativoSlide.Activated:Connect(function()
        TutorialUI.Mostrar(false)
        notificarTutorialVisto()
        if callbacksConfig.onIniciarPartidaTutorial then
            callbacksConfig.onIniciarPartidaTutorial()
        end
    end)

    -- Botão ANTERIOR
    btnAnteriorTut = Instance.new("TextButton", menuTutorial)
    btnAnteriorTut.Name        = "BtnAnterior"
    btnAnteriorTut.Size        = UDim2.new(0.36, 0, 0, 42)
    btnAnteriorTut.Position    = UDim2.new(0.06, 0, 1, -54)
    btnAnteriorTut.AnchorPoint = Vector2.new(0, 0)
    btnAnteriorTut.Text        = "< ANTERIOR"
    btnAnteriorTut.TextScaled  = false
    btnAnteriorTut.TextSize    = 14
    btnAnteriorTut.ZIndex      = 62
    UITheme.StyleButton(btnAnteriorTut, "neutral", { transparency = 0.08, borderThickness = 2 })

    -- Botão central no último slide: Testar na Mesa Solo (MesaPvE_Solo)
    btnTestarSoloSlide = Instance.new("TextButton", menuTutorial)
    btnTestarSoloSlide.Name        = "BtnTestarMesaSolo"
    btnTestarSoloSlide.Size        = UDim2.new(0.38, 0, 0, 42)
    btnTestarSoloSlide.Position    = UDim2.new(0.5, 0, 1, -54)
    btnTestarSoloSlide.AnchorPoint = Vector2.new(0.5, 0)
    btnTestarSoloSlide.Text        = "TESTAR NA MESA SOLO"
    btnTestarSoloSlide.TextScaled  = true
    btnTestarSoloSlide.Visible     = false
    btnTestarSoloSlide.ZIndex      = 62
    UITheme.StyleButton(btnTestarSoloSlide, "green", { transparency = 0.04, borderThickness = 2 })
    local padSolo = Instance.new("UIPadding", btnTestarSoloSlide)
    padSolo.PaddingLeft = UDim.new(0, 8)
    padSolo.PaddingRight = UDim.new(0, 8)
    Instance.new("UITextSizeConstraint", btnTestarSoloSlide).MaxTextSize = 14

    btnTestarSoloSlide.Activated:Connect(function()
        notificarTutorialVisto()
        TutorialUI.Mostrar(false)
        if callbacksConfig.onIrMesaSolo then
            callbacksConfig.onIrMesaSolo()
        end
    end)

    -- Botão PRÓXIMO / FECHAR
    btnProximoTut = Instance.new("TextButton", menuTutorial)
    btnProximoTut.Name        = "BtnProximo"
    btnProximoTut.Size        = UDim2.new(0.36, 0, 0, 42)
    btnProximoTut.Position    = UDim2.new(0.58, 0, 1, -54)
    btnProximoTut.AnchorPoint = Vector2.new(0, 0)
    btnProximoTut.Text        = "PRÓXIMO >"
    btnProximoTut.TextScaled  = false
    btnProximoTut.TextSize    = 14
    btnProximoTut.ZIndex      = 62
    UITheme.StyleButton(btnProximoTut, "green", { transparency = 0.04, borderThickness = 2 })

    btnAnteriorTut.Activated:Connect(function()
        if slideAtualTutorial > 1 then
            slideAtualTutorial -= 1
            atualizarSlideTutorial()
        end
    end)

    btnProximoTut.Activated:Connect(function()
        if slideAtualTutorial < #SLIDES_TUTORIAL then
            slideAtualTutorial += 1
            atualizarSlideTutorial()
        else
            notificarTutorialVisto()
            TutorialUI.Mostrar(false)
        end
    end)
end

local function atualizarTextosBoasVindas()
    if btnAprenderBoasVindas then
        btnAprenderBoasVindas.Text = tutorialJaConcluido
            and "REFAZER TUTORIAL (1 MIN)"
            or "APRENDER EM 1 MIN (+60 PTS)"
    end

    if not tituloBoasVindas or not textoBoasVindas then return end
    if reaberturaAtual then
        tituloBoasVindas.Text = "QUIOSQUE DO TUTORIAL"
        textoBoasVindas.Text = "Oi de novo! Quer treinar na partida guiada contra bots, revisar os slides de regras ou ir direto para a Mesa Solo?"
        if btnPularBoasVindas then
            btnPularBoasVindas.Text = "Fechar"
        end
    else
        tituloBoasVindas.Text = "GOSTARIA DE APRENDER A JOGAR?"
        textoBoasVindas.Text = tutorialJaConcluido
            and "Oi! Eu sou a guia do Truco Paulista.\n\nQuer fazer uma partida rápida guiada contra bots para treinar Manilhas, TRUCO e SEIS em 1 minuto?"
            or "Oi! Eu sou a guia do Truco Paulista.\n\nAprenda Manilhas, TRUCO e SEIS em 1 minuto e ganhe +60 Pontos!"
        if btnPularBoasVindas then
            btnPularBoasVindas.Text = "Pular Tutorial (Já sei jogar)"
        end
    end
end

function TutorialUI.DefinirTutorialConcluido(concluido)
    tutorialJaConcluido = (concluido == true)
    atualizarTextosBoasVindas()
end

function TutorialUI.MostrarBoasVindas(ehReabertura)
    if not backdropBoasVindas or estaSentado then return end
    if menuTutorial then menuTutorial.Visible = false end

    reaberturaAtual = (ehReabertura == true)
    atualizarTextosBoasVindas()

    backdropBoasVindas.Visible = true
    if retratoBoasVindas then
        retratoBoasVindas:DefinirAtivo(true)
        retratoBoasVindas:PulsarFala()
    end
end

function TutorialUI.FecharBoasVindas(marcarVisto)
    if backdropBoasVindas then
        backdropBoasVindas.Visible = false
    end
    if retratoBoasVindas then
        retratoBoasVindas:DefinirAtivo(false)
    end
    if marcarVisto then
        notificarTutorialVisto()
    end
end

function TutorialUI.DefinirSentado(sentado)
    estaSentado = (sentado == true)
    if estaSentado then
        TutorialUI.FecharBoasVindas(false)
    end
    if menuTutorial and menuTutorial.Visible then
        atualizarSlideTutorial()
    end
end

function TutorialUI.Mostrar(abrir)
    if not menuTutorial then return end
    if abrir then
        TutorialUI.FecharBoasVindas(false)
        slideAtualTutorial = 1
        atualizarSlideTutorial()
        menuTutorial.Visible = true
        if retratoSlide then
            retratoSlide:DefinirAtivo(true)
        end
    else
        menuTutorial.Visible = false
        if retratoSlide then
            retratoSlide:DefinirAtivo(false)
        end
    end
end

function TutorialUI.Alternar()
    if not menuTutorial then return end
    TutorialUI.Mostrar(not menuTutorial.Visible)
end

return TutorialUI
