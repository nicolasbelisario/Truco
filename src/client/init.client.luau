local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ContentProvider = game:GetService("ContentProvider")
local ExperienceNotificationService = game:GetService("ExperienceNotificationService")
local Players = game:GetService("Players")
local jogadorLocal = Players.LocalPlayer

-- Módulos do Cliente
local GerenciadorUI = require(script:WaitForChild("UI"):WaitForChild("UIManager"))
local SoundManager = require(script:WaitForChild("UI"):WaitForChild("SoundManager"))
local VisuaisMesa = require(script:WaitForChild("TableVisuals"))
local CardSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CardSettings"))
local Eventos = ReplicatedStorage:WaitForChild("Events")

-- Variáveis de Estado do Jogador
local parceiroAtual = "Ninguém"
local minhaEquipe = "A"
local ultimoTempoEmote = 0
local TEMPO_ESPERA_EMOTE = 3
local trucoPendente = false
local placarAtual = { meus = 0, inimigos = 0 }
local quedasAnteriores = { nossas = 0, inimigas = 0 }
local historicoQuedasAtual = {}
local skinEquipadaLocal = "Padrao"
local valorManilhaAtual = nil
local ultimoSomResultado = 0
local ultimaMesaRegistrada = nil
local ultimoAssentoRegistrado = nil
local baloesMesasVisiveis = true
local ultimoPlacarRaw = nil
local modoMesaAtual = "PvP"
local conexaoSit = nil
local conexaoSeatPart = nil
local notificacaoOptInSolicitada = false

-- Oculta ou restaura localmente todos os BillboardStatusMesa das mesas para manter a visão limpa durante a partida
local function definirVisibilidadeBaloesMesas(visivel)
    if baloesMesasVisiveis == visivel then return end
    baloesMesasVisiveis = visivel
    local pastaMesas = workspace:FindFirstChild("MesasFolder")
    if not pastaMesas then return end
    for _, desc in ipairs(pastaMesas:GetDescendants()) do
        if desc:IsA("BillboardGui") and desc.Name == "BillboardStatusMesa" then
            desc.Enabled = visivel
        end
    end
end

task.spawn(function()
    local pastaMesas = workspace:WaitForChild("MesasFolder", 10)
    if not pastaMesas then return end
    pastaMesas.DescendantAdded:Connect(function(desc)
        if desc:IsA("BillboardGui") and desc.Name == "BillboardStatusMesa" then
            desc.Enabled = baloesMesasVisiveis
        end
    end)
end)

-- Inicializa a Interface de Usuário e Áudio Centralizado (D-04)
GerenciadorUI.Inicializar()
SoundManager.Inicializar()
GerenciadorUI.AoMudarModoCamera(function(cameraLivre)
    VisuaisMesa.DefinirOcultarMaoLocal(not cameraLivre)
end)

-- [MÉTODO] Atualiza o status de sentar do jogador para registrar em qual mesa ele está
local function atualizarStatusAssento(estaSentado)
    if estaSentado then
        local personagem = jogadorLocal.Character
        local humanoide = personagem and personagem:FindFirstChild("Humanoid")
        local assento = humanoide and humanoide.SeatPart
        local pastaMesas = workspace:FindFirstChild("MesasFolder")
        -- Ignora assentos decorativos da praça (ex.: bancos sentáveis) que não pertencem a MesasFolder
        if not (assento and pastaMesas and assento:IsDescendantOf(pastaMesas)) then
            return
        end
        if assento.Parent and assento.Parent.Parent then
            local nomeAssento = assento.Parent.Name -- Ex: Cadeira1
            local modeloMesa = assento.Parent.Parent.Parent
            if ultimaMesaRegistrada == modeloMesa and ultimoAssentoRegistrado == nomeAssento then
                return
            end
            ultimaMesaRegistrada = modeloMesa
            ultimoAssentoRegistrado = nomeAssento

            local numAssento = tonumber(nomeAssento:match("%d+"))
            if numAssento then
                minhaEquipe = (numAssento % 2 == 1) and "A" or "B"
            end

            VisuaisMesa.DefinirMesaAtual(modeloMesa, nomeAssento)
            GerenciadorUI.DefinirMesaAtual(modeloMesa)
            GerenciadorUI.DefinirMeuAssento(nomeAssento)
            GerenciadorUI.DefinirSentado(true)
            ProximityPromptService.Enabled = false
        end
    else
        if ultimaMesaRegistrada == nil and ultimoAssentoRegistrado == nil then
            return
        end
        ultimaMesaRegistrada = nil
        ultimoAssentoRegistrado = nil
        ultimoPlacarRaw = nil
        modoMesaAtual = "PvP"
        VisuaisMesa.DefinirMesaAtual(nil)
        GerenciadorUI.DefinirMesaAtual(nil)
        GerenciadorUI.DefinirSentado(false)
        ProximityPromptService.Enabled = true
        definirVisibilidadeBaloesMesas(true)
    end
end

local function monitorarPersonagemAssento(personagem)
    if conexaoSit then
        conexaoSit:Disconnect()
        conexaoSit = nil
    end
    if conexaoSeatPart then
        conexaoSeatPart:Disconnect()
        conexaoSeatPart = nil
    end

    local humanoide = personagem:WaitForChild("Humanoid")
    conexaoSit = humanoide:GetPropertyChangedSignal("Sit"):Connect(function()
        atualizarStatusAssento(humanoide.Sit)
    end)
    conexaoSeatPart = humanoide:GetPropertyChangedSignal("SeatPart"):Connect(function()
        if humanoide.Sit and humanoide.SeatPart then
            atualizarStatusAssento(true)
        end
    end)
    if humanoide.Sit and humanoide.SeatPart then
        atualizarStatusAssento(true)
    end
end

-- Monitora quando o personagem é criado para checar quando ele senta
jogadorLocal.CharacterAdded:Connect(monitorarPersonagemAssento)

if jogadorLocal.Character then
    task.spawn(monitorarPersonagemAssento, jogadorLocal.Character)
end

-- ==========================================
-- EVENTOS DE AÇÕES SOLICITADAS PELO SERVIDOR
-- ==========================================
Eventos.RequestAction.OnClientEvent:Connect(function(tipoAcao, dados)
    if tipoAcao == "EscolhaOCorte" then 
        GerenciadorUI.MostrarOpcoesCorte(dados) 
    elseif tipoAcao == "TrucoChallenge" then
        GerenciadorUI.MostrarDesafioTruco(dados.Value, dados.Caller, dados.TimeLimit)
    end
end)

-- ==========================================
-- EVENTOS DE STATUS GERAL DO JOGO
-- ==========================================
Eventos.GameStatusEvent.OnClientEvent:Connect(function(mensagem, dados)
    
    -- --- BLOCO DE TRUCO ---
    if mensagem == "TRUCO_CALLED" then
        trucoPendente = true 
        GerenciadorUI.DefinirTrucoPendente(true)
        GerenciadorUI.OcultarDesafioTruco() 
        GerenciadorUI.AtualizarStatus("TRUCO! Vale " .. tostring(dados), 0)
        GerenciadorUI.TocarSom("Truco", { ValorTruco = tonumber(dados) })
        GerenciadorUI.TremerCamera(0.26, 0.24)

    elseif mensagem == "TRUCO_TIMEOUT" then
        trucoPendente = false
        GerenciadorUI.DefinirTrucoPendente(false)
        GerenciadorUI.OcultarDesafioTruco()
        GerenciadorUI.AtualizarStatus("Tempo esgotado!", 0)

    elseif mensagem == "TRUCO_ACEITO" then
        trucoPendente = false
        GerenciadorUI.DefinirTrucoPendente(false)
        GerenciadorUI.OcultarDesafioTruco()
        GerenciadorUI.ResetarCamera()
        GerenciadorUI.AtualizarStatus("TRUCO ACEITO! Vale " .. tostring(dados), 0)
        GerenciadorUI.TocarSom("TrucoAccept")

    elseif mensagem == "TRUCO_FUGIU" then
        trucoPendente = false
        GerenciadorUI.DefinirTrucoPendente(false)
        GerenciadorUI.OcultarDesafioTruco()
        GerenciadorUI.ResetarCamera()
        
        -- O servidor nos enviou os nomes de quem fugiu na variável "dados"
        GerenciadorUI.MostrarAvisoFuga(tostring(dados) .. " correram!")
        GerenciadorUI.TocarSom("TrucoFlee")
        ultimoSomResultado = os.clock()

    elseif mensagem == "PARTNER_VOTED" then
        if type(dados) == "string" then
            GerenciadorUI.AtualizarStatusDesafio("Parceiro quer: " .. string.upper(dados))
        end
    
    elseif mensagem == "WAITING_PARTNER" then
        GerenciadorUI.AtualizarStatusDesafio("Aguardando seu parceiro...")
        
    elseif mensagem == "HIDE_TRUCO_BTN" then
        GerenciadorUI.PermitirTruco(false)
        GerenciadorUI.OcultarDesafioTruco()
        
    elseif mensagem == "SHOW_TRUCO_BTN" then
        GerenciadorUI.PermitirTruco(true)

    -- --- BLOCO DE RODADA E RESULTADOS ---
    elseif mensagem == "DEALING" then
        definirVisibilidadeBaloesMesas(false)
        GerenciadorUI.LobbyUI.DefinirEstadoEsperaMesa(false)
        GerenciadorUI.OcultarMenuCorte()
        GerenciadorUI.FocarCameraMesa()
        GerenciadorUI.TocarSom("Shuffle")
        local emMaoEspecial = (placarAtual.meus == 11 or placarAtual.inimigos == 11)
            and placarAtual.meus < 12 and placarAtual.inimigos < 12
        GerenciadorUI.DefinirModoTensao(emMaoEspecial)

    elseif mensagem == "WAITING" then
        GerenciadorUI.AtualizarStatus("Aguardando jogadores...", dados or 0)
        GerenciadorUI.LobbyUI.DefinirEstadoEsperaMesa(true, modoMesaAtual ~= "PvE")

    elseif mensagem == "SEAT_SYNC" and type(dados) == "table" then
        if dados.Equipe == "A" or dados.Equipe == "B" then
            minhaEquipe = dados.Equipe
        end
        if type(dados.Modo) == "string" then
            modoMesaAtual = dados.Modo
        end
        if type(dados.Assento) == "string" then
            ultimoAssentoRegistrado = dados.Assento
            GerenciadorUI.DefinirMeuAssento(dados.Assento)
        end
        if type(ultimoPlacarRaw) == "table" then
            local meusPontos = (minhaEquipe == "A") and ultimoPlacarRaw.TeamA or ultimoPlacarRaw.TeamB
            local pontosInimigos = (minhaEquipe == "A") and ultimoPlacarRaw.TeamB or ultimoPlacarRaw.TeamA
            placarAtual.meus = meusPontos
            placarAtual.inimigos = pontosInimigos
            GerenciadorUI.AtualizarPlacar(meusPontos, pontosInimigos)
        end

    elseif mensagem == "IRON_HAND_STARTED" then
        GerenciadorUI.AtualizarStatus("MÃO DE FERRO! Cartas ocultas!", 0)
        GerenciadorUI.MostrarVencedorRodada("MÃO DE FERRO! CARTAS OCULTAS", "ferro")
        GerenciadorUI.DefinirModoTensao(true)

    elseif mensagem == "TEAM_A_WON_HAND" or mensagem == "TEAM_B_WON_HAND" or mensagem == "DRAW_HAND" then
        trucoPendente = false 
        GerenciadorUI.DefinirTrucoPendente(false)
        GerenciadorUI.OcultarDesafioTruco()
        GerenciadorUI.ResetarCamera()
        GerenciadorUI.LimparMao()
        VisuaisMesa.LimparPartida()
        
        local textoVencedor = ""
        if mensagem == "DRAW_HAND" then
            textoVencedor = "Mão Empatada! Ninguém pontuou."
        elseif type(dados) == "table" and dados.Names then
            textoVencedor = dados.Names .. " ganharam a mão!"
        else
            textoVencedor = (mensagem == "TEAM_A_WON_HAND") and "DUPLA A" or "DUPLA B"
        end
        
        if mensagem ~= "DRAW_HAND" and (os.clock() - ultimoSomResultado) > 0.5 then
            local equipeVencedoraMao = (mensagem == "TEAM_A_WON_HAND") and "A" or "B"
            GerenciadorUI.TocarSom((equipeVencedoraMao == minhaEquipe) and "RoundWin" or "RoundLose")
            ultimoSomResultado = os.clock()
        end

        GerenciadorUI.MostrarVencedorRodada(textoVencedor)

    -- --- BLOCO DE ATUALIZAÇÃO DE MESA ---
    elseif mensagem == "CLEAR_TABLE" then
        local minhasQuedas = (minhaEquipe == "A") and dados.TeamA or dados.TeamB
        local quedasInimigas = (minhaEquipe == "A") and dados.TeamB or dados.TeamA

        local vencedorQueda = dados.Winner
        if not vencedorQueda then
            if minhasQuedas > quedasAnteriores.nossas then
                vencedorQueda = minhaEquipe
            elseif quedasInimigas > quedasAnteriores.inimigas then
                vencedorQueda = (minhaEquipe == "A") and "B" or "A"
            end
        end

        if vencedorQueda == minhaEquipe then
            GerenciadorUI.TocarSom("RoundWin")
            ultimoSomResultado = os.clock()
        elseif vencedorQueda == "DRAW" then
            GerenciadorUI.MostrarVencedorRodada("CANGA! EMPATE NA QUEDA", "canga")
        elseif vencedorQueda == "A" or vencedorQueda == "B" then
            GerenciadorUI.TocarSom("RoundLose")
            ultimoSomResultado = os.clock()
        end

        quedasAnteriores.nossas = minhasQuedas
        quedasAnteriores.inimigas = quedasInimigas

        if type(dados.Historico) == "table" then
            historicoQuedasAtual = {}
            for _, eq in ipairs(dados.Historico) do
                if eq == "DRAW" then
                    table.insert(historicoQuedasAtual, "CANGA")
                elseif eq == minhaEquipe then
                    table.insert(historicoQuedasAtual, "NOS")
                else
                    table.insert(historicoQuedasAtual, "ELES")
                end
            end
        else
            if vencedorQueda == "DRAW" then
                table.insert(historicoQuedasAtual, "CANGA")
            elseif vencedorQueda == minhaEquipe then
                table.insert(historicoQuedasAtual, "NOS")
            elseif vencedorQueda == "A" or vencedorQueda == "B" then
                table.insert(historicoQuedasAtual, "ELES")
            end
        end

        GerenciadorUI.AtualizarEstatisticasRodada(parceiroAtual, minhasQuedas, quedasInimigas, historicoQuedasAtual)
        
        GerenciadorUI.LimparMesa()
        VisuaisMesa.LimparMesa()

    elseif mensagem == "UPDATE_SCORE" then
        ultimoPlacarRaw = dados
        local meusPontos = (minhaEquipe == "A") and dados.TeamA or dados.TeamB
        local pontosInimigos = (minhaEquipe == "A") and dados.TeamB or dados.TeamA
        placarAtual.meus = meusPontos
        placarAtual.inimigos = pontosInimigos
        if meusPontos == 0 and pontosInimigos == 0 then
            GerenciadorUI.DefinirModoTensao(false)
        end
        GerenciadorUI.AtualizarPlacar(meusPontos, pontosInimigos)
        
    elseif mensagem == "UPDATE_ROUND_VALUE" then
        GerenciadorUI.AtualizarValorRodada(dados)

    elseif mensagem == "SHOW_SCOREBOARD" then
        GerenciadorUI.MostrarPlacar()

    elseif mensagem == "HIDE_SCOREBOARD" then
        GerenciadorUI.OcultarPlacar()
        
    elseif mensagem == "HIDE_GAME_UI" then
        trucoPendente = false
        ultimoPlacarRaw = nil
        GerenciadorUI.DefinirTrucoPendente(false)
        definirVisibilidadeBaloesMesas(true)
        quedasAnteriores = { nossas = 0, inimigas = 0 }
        historicoQuedasAtual = {}
        valorManilhaAtual = nil
        GerenciadorUI.DefinirModoTensao(false)
        VisuaisMesa.LimparPartida()
        GerenciadorUI.ResetTotal()

    elseif mensagem == "SHOW_GAME_UI" then
        definirVisibilidadeBaloesMesas(false)
        GerenciadorUI.LobbyUI.DefinirEstadoEsperaMesa(false)
        GerenciadorUI.DefinirVisibilidadeUIJogo(true)

    elseif mensagem == "MATCH_WON" then
        GerenciadorUI.DefinirModoTensao(false)
        local venceuLocal = (placarAtual.meus >= placarAtual.inimigos)
        if type(dados) == "table" and (dados.EquipeVencedora == "A" or dados.EquipeVencedora == "B") then
            venceuLocal = (dados.EquipeVencedora == minhaEquipe)
        end
        GerenciadorUI.MostrarVencedorPartida(dados, venceuLocal)
        if venceuLocal then
            GerenciadorUI.TocarSom("Victory")
            if not notificacaoOptInSolicitada then
                notificacaoOptInSolicitada = true
                task.delay(2.5, function()
                    local okCan, pode = pcall(function()
                        return ExperienceNotificationService:CanPromptOptInAsync()
                    end)
                    if okCan and pode then
                        pcall(function()
                            ExperienceNotificationService:PromptOptIn()
                        end)
                    end
                end)
            end
        else
            GerenciadorUI.TocarSom("Defeat")
        end
        
    elseif mensagem == "CUTTING" then
        definirVisibilidadeBaloesMesas(false)
        GerenciadorUI.LobbyUI.DefinirEstadoEsperaMesa(false)
        historicoQuedasAtual = {}
        GerenciadorUI.LimparMao()
        VisuaisMesa.LimparPartida()
        GerenciadorUI.AtualizarEstatisticasRodada(parceiroAtual, 0, 0, historicoQuedasAtual)
        GerenciadorUI.AtualizarStatus("Aguardando corte...", 0)
        
    elseif mensagem == "SHOW_ELEVEN_DECISION" then
        definirVisibilidadeBaloesMesas(false)
        GerenciadorUI.MostrarVencedorRodada("MÃO DE ONZE!", "onze")
        GerenciadorUI.MostrarDecisaoMaoDeOnze(dados)
        GerenciadorUI.DefinirModoTensao(true)

    elseif mensagem == "HIDE_ELEVEN_DECISION" then
        GerenciadorUI.OcultarDecisaoMaoDeOnze()
        
    else
        GerenciadorUI.AtualizarStatus(mensagem, dados)
    end
end)

-- ==========================================
-- EVENTOS DE CARTAS (MÃO, TURNO, JOGADA)
-- ==========================================
Eventos.DealCards.OnClientEvent:Connect(function(mao, vira, nomeParceiro, ehMaoDeFerro)
    if nomeParceiro then parceiroAtual = nomeParceiro end
    quedasAnteriores = { nossas = 0, inimigas = 0 }
    historicoQuedasAtual = {}

    local idxVira = vira and table.find(CardSettings.Values, vira.Value)
    if idxVira then
        valorManilhaAtual = CardSettings.Values[(idxVira % #CardSettings.Values) + 1]
    else
        valorManilhaAtual = nil
    end

    local emMaoEspecial = (placarAtual.meus == 11 or placarAtual.inimigos == 11)
        and placarAtual.meus < 12 and placarAtual.inimigos < 12
    GerenciadorUI.DefinirModoTensao(emMaoEspecial or ehMaoDeFerro == true)
    
    GerenciadorUI.LimparMao() 
    GerenciadorUI.LimparMesa()
    VisuaisMesa.LimparMesa()
    
    GerenciadorUI.DefinirVira(vira.Value, vira.Suit)
    VisuaisMesa.DefinirMonteEVira(vira.Value, vira.Suit, skinEquipadaLocal)
    VisuaisMesa.InicializarMaosAvatares()
    GerenciadorUI.FocarCameraMesa()
    GerenciadorUI.AtualizarEstatisticasRodada(parceiroAtual, 0, 0, historicoQuedasAtual)
    
    for _, carta in ipairs(mao) do
        GerenciadorUI.AdicionarCartaMao(carta)
    end
end)

Eventos.UpdateTurnEvent.OnClientEvent:Connect(function(nomeJogador, numeroQueda)
    VisuaisMesa.AtualizarTurno(nomeJogador)
    GerenciadorUI.AtualizarTurno(nomeJogador, numeroQueda)
end)

Eventos.CardPlayedOnTable.OnClientEvent:Connect(function(nomeJogador, valor, naipe, estaEscondida, nomeSkin)
    if nomeJogador == jogadorLocal.Name then
        if valor and naipe then
            GerenciadorUI.ConfirmarCartaJogadaLocal(tostring(valor) .. "_" .. tostring(naipe))
        else
            -- Carta coberta ou Mão de Ferro confirmada pelo servidor
            local HandUI = require(script:WaitForChild("UI"):WaitForChild("HandUI"))
            HandUI.ConfirmarPrimeiraCartaPendente()
        end
    end
    -- Passa a skin e equipe pra UI 2D e Mesa 3D
    local jogador = Players:FindFirstChild(nomeJogador)
    local equipeJog = VisuaisMesa.ObterEquipeJogador(jogador or nomeJogador)
    GerenciadorUI.AdicionarCartaJogadaUI(nomeJogador, valor, naipe, estaEscondida, nomeSkin, equipeJog)
    if not estaEscondida and valorManilhaAtual and valor == valorManilhaAtual then
        GerenciadorUI.TocarSom("ZapImpact")
    else
        GerenciadorUI.TocarSom("CardPlay")
    end
    
    if jogador then
        VisuaisMesa.GerarCarta(jogador, valor, naipe, estaEscondida, nomeSkin)
    else
        VisuaisMesa.GerarCarta(nomeJogador, valor, naipe, estaEscondida, nomeSkin)
    end
end)

-- Sincroniza os dados do Banco de Dados com a Interface Visual
Eventos.SyncDataEvent.OnClientEvent:Connect(function(dados)
    skinEquipadaLocal = (dados and dados.SkinEquipada) or "Padrao"
    VisuaisMesa.AtualizarSkinVira(skinEquipadaLocal)
    if dados and type(dados.Audio) == "table" then
        SoundManager.AplicarPreferenciasServidor(dados.Audio)
    end
    GerenciadorUI.AtualizarDadosJogador(dados)
end)

-- Pré-carrega skins e slides de regras em segundo plano para eliminar flashes
task.spawn(function()
    local listaPreload = {}
    for _, skinInfo in pairs(CardSettings.Skins) do
        if type(skinInfo) == "table" and type(skinInfo.SpriteSheetId) == "string" then
            local img = Instance.new("ImageLabel")
            img.Image = skinInfo.SpriteSheetId
            table.insert(listaPreload, img)
        end
    end
    for _, assetId in ipairs({
        "rbxassetid://94577408525560",
        "rbxassetid://117539543208859",
        "rbxassetid://73972302411191",
        "rbxassetid://109233300765686",
        "rbxassetid://86983343730484",
        "rbxassetid://75845041324394",
    }) do
        local img = Instance.new("ImageLabel")
        img.Image = assetId
        table.insert(listaPreload, img)
    end
    pcall(function()
        ContentProvider:PreloadAsync(listaPreload)
    end)
    for _, inst in ipairs(listaPreload) do
        inst:Destroy()
    end
end)
-- Garante sincronização inicial mesmo se o servidor tiver disparado antes do cliente conectar
task.spawn(function()
    local tutorialEv = Eventos:WaitForChild("TutorialEvent", 10)
    if tutorialEv then
        tutorialEv:FireServer("SolicitarSync")
    end
end)

-- ==========================================
-- SINAIS (EMOTES) E INPUTS
-- ==========================================
local function tentarEnviarSinal(tipoSinal)
    local agora = os.clock()
    if agora - ultimoTempoEmote >= TEMPO_ESPERA_EMOTE then
        ultimoTempoEmote = agora
        Eventos.SignalEvent:FireServer(tipoSinal)
    end
end

GerenciadorUI.DefinirCallbackEmote(tentarEnviarSinal)

Eventos.SignalEvent.OnClientEvent:Connect(function(remetente, tipoSinal)
    if typeof(remetente) == "Instance" and remetente:IsA("Player") then
        GerenciadorUI.TocarSom("Signal")
        GerenciadorUI.MostrarSinal(remetente, tipoSinal)
        VisuaisMesa.AnimarSinal(remetente, tipoSinal)
    end
end)

UserInputService.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    if not ultimaMesaRegistrada then return end
    if input.KeyCode == Enum.KeyCode.Q then 
        tentarEnviarSinal("Sinal_Mao")
    elseif input.KeyCode == Enum.KeyCode.E then 
        tentarEnviarSinal("Sinal_Olhar") 
    end
end)

-- BGM e SFX centralizados e gerenciados por SoundManager (D-04 / RN-16)

-- ==========================================
-- SISTEMA DE QUIOSQUE DO TUTORIAL (APENAS PROXIMITYPROMPT)
-- ==========================================
local pastaTutorial = workspace:WaitForChild("Tutorial", 10)
local promptsConectados = {}

local function conectarPromptTutorial(inst)
    if inst:IsA("ProximityPrompt") and inst.Name == "PromptTutorial" and not promptsConectados[inst] then
        promptsConectados[inst] = true
        inst.Triggered:Connect(function(quemAtivou)
            if quemAtivou == jogadorLocal then
                GerenciadorUI.MostrarBoasVindasTutorial(true)
            end
        end)
    end
end

if pastaTutorial then
    for _, desc in ipairs(pastaTutorial:GetDescendants()) do
        conectarPromptTutorial(desc)
    end
    pastaTutorial.DescendantAdded:Connect(conectarPromptTutorial)
end