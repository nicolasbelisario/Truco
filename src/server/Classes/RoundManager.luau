local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GerenciadorBaralho = require(script.Parent.Parent.Utils:WaitForChild("DeckManager"))
local GerenciadorRegras = require(script.Parent.Parent.Utils:WaitForChild("RuleManager"))
local EventBroadcaster = require(script.Parent:WaitForChild("EventBroadcaster"))
local AnalyticsManager = require(script.Parent.Parent.Analytics:WaitForChild("AnalyticsManager"))
local GameRulesConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Configs"):WaitForChild("GameRulesConfig"))
local BotBrain = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("BotBrain"))

local RoundManager = {}
RoundManager.__index = RoundManager

--[[
    Instancia um novo gerenciador de rodadas (Mãos) de Truco.
    @param ctx table: Contexto da Partida (Match).
    @return table: Nova instância do RoundManager.
]]
function RoundManager.novo(ctx)
    local self = setmetatable({}, RoundManager)
    self.Ctx = ctx 
    self:ResetarEstado()
    return self
end

--[[
    Redefine as variáveis internas da rodada para o estado zero,
    usado no fim da partida ou quando o estado precisa ser limpo completamente.
]]
function RoundManager:ResetarEstado()
    self.IDRodada = (self.IDRodada or 0) + 1
    self.CorteFoiRealizado = false
    self.AvaliandoQueda = false
    self.EhMaoDeFerro = false
    self.EquipeMaoDeOnze = nil
    self.BaralhoAtual = {}
    self.CartasNaMesa = {}
    self.QuedasGanhas = { TeamA = 0, TeamB = 0 }
    self.HistoricoQuedas = {}
    self.ViraAtual = nil
    self.ValorRodada = 1
    self.IndexDistribuidor = 1
    self.IndexTurnoAtual = 1
    self.TurnoToken = (self.TurnoToken or 0) + 1
    self.AfkConsecutivos = {}
    self.MaosJogadores = {} 
    self.MapaTokensMaoDeFerro = {}
end

--[[
    Inicia uma nova "Mão" (rodada valendo pontos no placar).
    Limpa o estado da rodada, gera um novo baralho, embaralha e define
    quem é o responsável por realizar o corte do baralho (Cutting).
]]
function RoundManager:IniciarNovaRodada()
    local ctx = self.Ctx
    self.IDRodada = (self.IDRodada or 0) + 1
    self.CorteFoiRealizado = false
    self.AvaliandoQueda = false
    self.EhMaoDeFerro = false
    self.EquipeMaoDeOnze = nil
    self.QuedasGanhas = { TeamA = 0, TeamB = 0 }
    self.HistoricoQuedas = {}
    self.CartasNaMesa = {}
    self.ValorRodada = 1
    self.MaosJogadores = {}
    self.MapaTokensMaoDeFerro = {}
    
    ctx.TrucoHandler:Resetar()
    
    EventBroadcaster.ParaTodos(ctx.Assentos, "UPDATE_ROUND_VALUE", 1, ctx.VerificarBot)
    EventBroadcaster.ParaTodos(ctx.Assentos, "SHOW_TRUCO_BTN", 0, ctx.VerificarBot)
    
    self.BaralhoAtual = GerenciadorBaralho.CriarBaralho() 
    GerenciadorBaralho.Embaralhar(self.BaralhoAtual)
    
    ctx.Estado = "CUTTING"
    if ctx.AtualizarEstadoVisualMesa then ctx:AtualizarEstadoVisualMesa() end
    EventBroadcaster.ParaTodos(ctx.Assentos, "CUTTING", 0, ctx.VerificarBot) 
    
    local papeis = self:ObterPapeis()
    local jogadorCorte = ctx:ObterJogadorPorCadeira(papeis.Corte)
    local idRodadaAtual = self.IDRodada
    
    if ctx:EBot(jogadorCorte) then 
        task.delay(1.5, function()
            if self.IDRodada == idRodadaAtual and not self.CorteFoiRealizado and ctx.Estado == "CUTTING" then
                self:CortarBaralho(jogadorCorte, 1)
            end
        end)
    elseif jogadorCorte then 
        EventBroadcaster.PedirAcao(jogadorCorte, "EscolhaOCorte", 10) 
    end
    
    task.delay(11, function() 
        if self.IDRodada == idRodadaAtual and not self.CorteFoiRealizado and ctx.Estado == "CUTTING" then
            self.CorteFoiRealizado = true
            self:DistribuirCartas()
        end
    end)
end

--[[
    Aplica o corte no baralho caso o jogador que solicitou o corte seja 
    realmente o jogador definido como "Cortador" na rodada atual.
    @param jogador Player/Bot: Quem enviou a ação de corte.
    @param quantidade number: O tipo de corte escolhido.
]]
function RoundManager:CortarBaralho(jogador, quantidade)
    local ctx = self.Ctx
    if ctx.Estado ~= "CUTTING" or self.CorteFoiRealizado then return end
    if type(quantidade) ~= "number" or quantidade ~= quantidade or math.abs(quantidade) == math.huge then
        return
    end
    local qtdInt = math.floor(quantidade)
    if qtdInt ~= quantidade or qtdInt < 1 or qtdInt > 3 then
        return
    end
    
    local papeis = self:ObterPapeis()
    if ctx:ObterJogadorPorCadeira(papeis.Corte) == jogador then
        self.CorteFoiRealizado = true
        GerenciadorBaralho.Cortar(self.BaralhoAtual, qtdInt)
        self:DistribuirCartas()
    end
end

--[[
    Remove as cartas do topo do baralho e distribui 3 para cada um dos
    4 jogadores na mesa. Em seguida, vira a carta do meio (O Vira)
    e avança para o início das jogadas (PLAYING).
]]
function RoundManager:DistribuirCartas()
    local ctx = self.Ctx
    ctx.Estado = "DEALING"
    EventBroadcaster.ParaTodos(ctx.Assentos, "DEALING", 0, ctx.VerificarBot)
    
    -- Pega a vira e DEFINE AS MANILHAS para o resto do baralho
    self.ViraAtual = table.remove(self.BaralhoAtual, 1)
    GerenciadorBaralho.DefinirManilhas(self.BaralhoAtual, self.ViraAtual)

    for i = 1, 4 do
        local nomeAssento = "Cadeira"..i
        local jogador = ctx.Assentos[nomeAssento]
        
        -- Distribui as 3 cartas completas para a mão do jogador
        local mao = {table.remove(self.BaralhoAtual, 1), table.remove(self.BaralhoAtual, 1), table.remove(self.BaralhoAtual, 1)}
        self.MaosJogadores[jogador] = mao -- Armazena os objetos de carta completos

        local parceiro = ctx:ObterParceiro(jogador)
        local nomeParceiro = ctx:EBot(parceiro) and parceiro.Nome or (parceiro and parceiro.Name or "...")
        
        if ctx:EBot(jogador) then 
            jogador:ReceberMao(mao, self.ViraAtual)
        elseif jogador then 
            EventBroadcaster.DistribuirCartas(jogador, mao, self.ViraAtual, nomeParceiro)
        end
    end
    
    local idRodadaAtual = self.IDRodada
    task.wait(1)
    if self.IDRodada ~= idRodadaAtual or ctx.Estado ~= "DEALING" then return end
    ctx.Estado = "PLAYING"
    if ctx.AtualizarEstadoVisualMesa then ctx:AtualizarEstadoVisualMesa() end
    local papeis = self:ObterPapeis()
    self.IndexTurnoAtual = tonumber(papeis.Mao:match("%d+"))
    self:AvancarTurno()
end

--[[
    Avança a rodada para o próximo jogador (turno), informando aos clientes
    de quem é a vez e engatilhando o bot se for a vez de um.
]]
function RoundManager:AvancarTurno()
    local ctx = self.Ctx
    local jogadorVez = ctx.Assentos["Cadeira"..self.IndexTurnoAtual]
    if not jogadorVez then return end
    
    self.TurnoToken = (self.TurnoToken or 0) + 1
    local meuTurnoToken = self.TurnoToken
    local idRodadaAtual = self.IDRodada
    local nomeVez = ctx:EBot(jogadorVez) and jogadorVez.Nome or jogadorVez.Name
    local numRodada = #self.HistoricoQuedas + 1
    
    EventBroadcaster.AtualizarTurno(ctx:ObterHumanos(), nomeVez, numRodada)
    
    if ctx:EBot(jogadorVez) then 
        jogadorVez:JogarTurno(numRodada, self.ViraAtual, self.CartasNaMesa, self.ValorRodada, ctx.TrucoHandler.Estado.ValorAtual, meuTurnoToken) 
    else
        local limiteTurno = (GameRulesConfig.Tempos and GameRulesConfig.Tempos.LimiteJogadaTurno) or 25
        task.delay(limiteTurno, function()
            if self.IDRodada ~= idRodadaAtual or self.TurnoToken ~= meuTurnoToken then return end
            if ctx.Estado ~= "PLAYING" or self.AvaliandoQueda then return end
            if ctx.TrucoHandler and ctx.TrucoHandler.Estado.AguardandoResposta then return end
            if ctx.Assentos["Cadeira"..self.IndexTurnoAtual] ~= jogadorVez then return end

            local mao = self.MaosJogadores[jogadorVez]
            if not mao or #mao == 0 then return end

            -- Escolhe a carta válida mais fraca para auto-jogada AFK
            local menorCarta = mao[1]
            local menorForca = math.huge
            for _, c in ipairs(mao) do
                local f = BotBrain.CalcularForca(c, self.ViraAtual and self.ViraAtual.Value)
                if f < menorForca then
                    menorForca = f
                    menorCarta = c
                end
            end

            self.AfkConsecutivos[jogadorVez] = (self.AfkConsecutivos[jogadorVez] or 0) + 1
            local qtdAfk = self.AfkConsecutivos[jogadorVez]
            EventBroadcaster.ParaJogador(jogadorVez, "UPDATE_STATUS", "Tempo esgotado! Jogada automática realizada.", ctx.VerificarBot)
            self:JogarCarta(jogadorVez, menorCarta.idUnico, false, "Padrao", true)

            if qtdAfk >= 2 and ctx.TratarJogadorAFK and ctx:ObterNomeAssentoDoJogador(jogadorVez) then
                ctx:TratarJogadorAFK(jogadorVez)
            end
        end)
    end
end

--[[
    Recebe e valida a tentativa de um jogador (ou Bot) de jogar uma carta na mesa.
    Verifica se a carta está realmente na mão do jogador (Anti-Cheat).
    Se for a 4ª carta da mesa, aciona a avaliação de quem venceu a queda.
    @param jogador Player/Bot: O jogador que está jogando a carta.
    @param cardId string: O ID único da carta jogada (ex: "Q_Copas").
    @param escondida boolean: Se o jogador decidiu jogar a carta virada para baixo.
    @param skinUsada string: A skin cosmética equipada pelo jogador.
]]
function RoundManager:JogarCarta(jogador, cardId, escondida, skinUsada, porTimeoutAFK)
    local ctx = self.Ctx
    if ctx.TrucoHandler.Estado.AguardandoResposta or ctx.Estado ~= "PLAYING" then return end
    if self.AvaliandoQueda or #self.CartasNaMesa >= 4 then return end
    if type(cardId) ~= "string" or #cardId == 0 or #cardId > 24 then return end
    local ehEscondida = (escondida == true)
    
    local jogadorVez = ctx.Assentos["Cadeira"..self.IndexTurnoAtual]
    if jogadorVez ~= jogador then return end 
    if not porTimeoutAFK and not ctx:EBot(jogador) then
        self.AfkConsecutivos[jogador] = 0
    end
    self.TurnoToken = (self.TurnoToken or 0) + 1 

    local cartaJogada = nil
    local idReal = cardId
    if self.EhMaoDeFerro and self.MapaTokensMaoDeFerro and self.MapaTokensMaoDeFerro[jogador] then
        local realPorToken = self.MapaTokensMaoDeFerro[jogador][cardId]
        if realPorToken then
            idReal = realPorToken
            self.MapaTokensMaoDeFerro[jogador][cardId] = nil
        end
    end

    local maoServidor = self.MaosJogadores[jogador]
    if maoServidor then
        for i, c in ipairs(maoServidor) do
            if c.idUnico == idReal then
                cartaJogada = table.remove(maoServidor, i)
                break
            end
        end
    end

    if not cartaJogada then
        warn("ANTICHEAT: O jogador " .. tostring(jogador.Name or "Bot") .. " enviou uma carta inválida: " .. tostring(cardId))
        return
    end

    local numRodada = #self.HistoricoQuedas + 1
    if numRodada == 1 or self.EhMaoDeFerro then ehEscondida = false end 
    
    -- Insere o objeto da carta completo na mesa, com informações adicionais
    table.insert(self.CartasNaMesa, {
        Player = jogador, 
        Team = ctx:ObterEquipe(jogador),
        Value = cartaJogada.Value, 
        Suit = cartaJogada.Suit,
        Strength = cartaJogada.Strength,
        ManilhaStrength = cartaJogada.ManilhaStrength,
        IsHidden = ehEscondida, 
        Skin = skinUsada 
    })
    
    local nomeExibicao = ctx:EBot(jogador) and jogador.Nome or jogador.Name 
    -- Segurança: nunca vazar Value/Suit reais ao cliente quando carta é jogada coberta (RN-35)
    local valorTransmitido = ehEscondida and nil or cartaJogada.Value
    local naipeTransmitido = ehEscondida and nil or cartaJogada.Suit
    EventBroadcaster.CartaJogada(ctx:ObterHumanos(), nomeExibicao, valorTransmitido, naipeTransmitido, ehEscondida, skinUsada)

    if not porTimeoutAFK and not ctx:EBot(jogador) then
        AnalyticsManager.RegistrarPassoOnboarding(jogador, 6, "FirstCardPlayed")
        if ctx.FunnelSessaoPorJogador and ctx.FunnelSessaoPorJogador[jogador] then
            AnalyticsManager.RegistrarPassoFunil(jogador, "MatchFlow", ctx.FunnelSessaoPorJogador[jogador], 3, "FirstCardPlayed")
        end
    end
    
    if #self.CartasNaMesa >= 4 then
        self.AvaliandoQueda = true
        local idRodadaAtual = self.IDRodada
        task.wait(1.5)
        if self.IDRodada ~= idRodadaAtual or ctx.Estado ~= "PLAYING" then
            self.AvaliandoQueda = false
            return
        end
        self:AvaliarQueda()
    else
        self.IndexTurnoAtual = (self.IndexTurnoAtual - 2) % 4 + 1
        self:AvancarTurno()
    end
end

--[[
    Analisa as 4 cartas jogadas na mesa em uma queda e determina o vencedor
    baseado na força das cartas. Adiciona o resultado ao histórico e, se
    uma equipe vencer 2 quedas (ou pela regra de desempate da canga), finaliza a mão.
]]
function RoundManager:AvaliarQueda()
    local ctx = self.Ctx
    local vencedorObj = GerenciadorRegras.ObterVencedorRodada(self.CartasNaMesa)
    local equipeVencedora = nil
    
    if vencedorObj == "DRAW" then
        local primeiroJogar = self.CartasNaMesa[1].Player
        equipeVencedora = "DRAW"
        self:DefinirVezParaJogador(primeiroJogar)
    else
        equipeVencedora = ctx:ObterEquipe(vencedorObj)
        self:DefinirVezParaJogador(vencedorObj)
    end
    
    table.insert(self.HistoricoQuedas, equipeVencedora)
    
    if equipeVencedora ~= "DRAW" then
        self.QuedasGanhas["Team"..equipeVencedora] += 1
    end
    
    self.CartasNaMesa = {} 
    self.AvaliandoQueda = false
    
    EventBroadcaster.ParaTodos(ctx.Assentos, "CLEAR_TABLE", {
        TeamA = self.QuedasGanhas.TeamA,
        TeamB = self.QuedasGanhas.TeamB,
        Winner = equipeVencedora,
        Historico = self.HistoricoQuedas,
    }, ctx.VerificarBot)
    
    local vencedorMao = nil
    local q1, q2, q3 = self.HistoricoQuedas[1], self.HistoricoQuedas[2], self.HistoricoQuedas[3]
    
    -- Lógica canônica para determinar o vencedor da mão (RN-20: melhor de 3 quedas + Canga)
    if self.QuedasGanhas.TeamA >= 2 then
        vencedorMao = "A"
    elseif self.QuedasGanhas.TeamB >= 2 then
        vencedorMao = "B"
    elseif q1 == "DRAW" then
        if q2 == "A" or q2 == "B" then
            vencedorMao = q2
        elseif q2 == "DRAW" and q3 ~= nil then
            vencedorMao = q3 -- "A", "B" ou "DRAW"
        end
    elseif q1 == "A" or q1 == "B" then
        -- Quem venceu a 1ª leva se a 2ª empatar (encerra já na 2ª) ou se a 3ª empatar
        if q2 == "DRAW" or q3 == "DRAW" then
            vencedorMao = q1
        end
    end

    if not vencedorMao and #self.HistoricoQuedas >= 3 then
        vencedorMao = (q1 == "A" or q1 == "B") and q1 or "DRAW"
    end
    
    if vencedorMao then 
        ctx:FinalizarMao(vencedorMao, self.ValorRodada)
    else 
        local idRodadaAtual = self.IDRodada
        task.wait(1)
        if self.IDRodada ~= idRodadaAtual or ctx.Estado ~= "PLAYING" then return end
        self:AvancarTurno() 
    end
end

--[[
    Calcula as posições na mesa para determinar quem é o Distribuidor (Dealer),
    quem Corta o baralho (próximo à direita) e quem joga a primeira carta (o Pé/Mão).
    @return table: Dicionário contendo os nomes das cadeiras correspondentes aos papéis.
]]
function RoundManager:ObterPapeis()
    local d = self.IndexDistribuidor
    local c = (d % 4) + 1
    local m = (d - 2) % 4 + 1
    if m <= 0 then m = m + 4 end
    return { Dealer="Cadeira"..d, Corte="Cadeira"..c, Mao="Cadeira"..m }
end

--[[
    Altera o índice de turno para corresponder ao assento (cadeira)
    do jogador especificado, para que ele inicie a próxima rodada/jogada.
    @param jogador Player/Bot: O jogador que deve receber a vez.
]]
function RoundManager:DefinirVezParaJogador(jogador)
    for nomeAssento, jog in pairs(self.Ctx.Assentos) do 
        if jog == jogador then 
            self.IndexTurnoAtual = tonumber(nomeAssento:match("%d+"))
            break 
        end 
    end
end

-------------------------------------------------------------------
-- MÃO DE ONZE / MÃO DE FERRO
-------------------------------------------------------------------

--[[
    Inicia a rodada especial de Mão de Onze.
    A rodada vale 3 pontos e a equipe com 11 pontos deve decidir se joga ou corre.
    @param equipeOnze string: A equipe que está com 11 pontos ("A" ou "B").
]]
function RoundManager:IniciarMaoDeOnze(equipeOnze)
    local ctx = self.Ctx
    self:limparParaNovaRodada(3) -- Limpa o estado e já define que a mão vale 3
    ctx.TrucoHandler:SetTrucoAtivo(false) -- Desativa Truco na Mão de Onze

    -- Prepara o baralho e distribui as cartas para o estado interno
    self:prepararBaralhoEDistribuirInternamente()

    ctx.Estado = "ELEVEN_DECISION"
    self.EquipeMaoDeOnze = equipeOnze
    if ctx.AtualizarEstadoVisualMesa then ctx:AtualizarEstadoVisualMesa() end
    local idRodadaAtual = self.IDRodada
    
    -- Monta a lista de jogadores da equipe que vai decidir
    local equipeDecisao = {}
    local temHumano = false
    for _, p in pairs(ctx.Assentos) do
        if ctx:ObterEquipe(p) == equipeOnze then
            table.insert(equipeDecisao, p)
            if not ctx:EBot(p) then
                temHumano = true
            end
        end
    end

    -- Para cada jogador humano da equipe com 11, envia suas cartas e a vira + tela de decisão;
    -- aos adversários humanos, envia status de espera explícito (ELEVEN_DECISION).
    for _, p in pairs(ctx.Assentos) do
        if not ctx:EBot(p) and ctx:ObterEquipe(p) ~= equipeOnze then
            EventBroadcaster.ParaJogador(p, "ELEVEN_DECISION", 0, ctx.VerificarBot)
        end
    end

    for _, jogador in ipairs(equipeDecisao) do
        local parceiro = ctx:ObterParceiro(jogador)
        local maoParceiro = self.MaosJogadores[parceiro]
        
        if not ctx:EBot(jogador) then
            local nomeParceiro = ctx:EBot(parceiro) and parceiro.Nome or (parceiro and parceiro.Name or "...")
            EventBroadcaster.DistribuirCartas(jogador, self.MaosJogadores[jogador], self.ViraAtual, nomeParceiro)
            EventBroadcaster.ParaJogador(jogador, "SHOW_ELEVEN_DECISION", maoParceiro, ctx.VerificarBot)
        end
    end

    if not temHumano then
        for _, jogador in ipairs(equipeDecisao) do
            if ctx:EBot(jogador) then
                local parceiro = ctx:ObterParceiro(jogador)
                local maoParceiro = self.MaosJogadores[parceiro]
                task.delay(2, function()
                    if self.IDRodada == idRodadaAtual and ctx.Estado == "ELEVEN_DECISION" then
                        jogador:DecidirMaoDeOnze(maoParceiro)
                    end
                end)
                break
            end
        end
    else
        task.delay(20, function()
            if self.IDRodada == idRodadaAtual and ctx.Estado == "ELEVEN_DECISION" then
                local representante = nil
                for _, p in pairs(ctx.Assentos) do
                    if ctx:ObterEquipe(p) == equipeOnze then
                        representante = p
                        if not ctx:EBot(p) then break end
                    end
                end
                if representante then
                    self:DecidirMaoDeOnze(representante, "JOGAR")
                end
            end
        end)
    end
end

--[[
    Processa a decisão de jogar ou correr da Mão de Onze.
    @param jogador Player/Bot: O jogador que fez a decisão.
    @param decisao string: "JOGAR" ou "CORRER".
]]
function RoundManager:DecidirMaoDeOnze(jogador, decisao)
    local ctx = self.Ctx
    if ctx.Estado ~= "ELEVEN_DECISION" then return end
    if self.EquipeMaoDeOnze == nil then return end

    local equipeJogador = ctx:ObterEquipe(jogador)
    if not equipeJogador or equipeJogador ~= self.EquipeMaoDeOnze then return end
    if decisao ~= "CORRER" and decisao ~= "JOGAR" then return end

    self.EquipeMaoDeOnze = nil
    ctx.Estado = (decisao == "CORRER") and "SCORING" or "DEALING"
    EventBroadcaster.ParaTodos(ctx.Assentos, "HIDE_ELEVEN_DECISION", nil, ctx.VerificarBot)

    local equipeOponente = (equipeJogador == "A") and "B" or "A"

    if decisao == "CORRER" then
        -- A equipe correu, oponente ganha 1 ponto.
        ctx:FinalizarMao(equipeOponente, 1)
    elseif decisao == "JOGAR" then
        -- A equipe aceitou jogar, a rodada começa valendo 3 pontos.
        self:iniciarTurnosPosDistribuicao()
    end
end

--[[
    Inicia a Mão de Ferro (ambas as equipes com 11 pontos).
    A rodada é jogada no escuro e vale 3 pontos. Truco é desativado.
]]
function RoundManager:IniciarMaoDeFerro()
    local ctx = self.Ctx
    self:limparParaNovaRodada(3) -- Limpa o estado e já define que a mão vale 3
    self.EhMaoDeFerro = true
    ctx.TrucoHandler:SetTrucoAtivo(false) -- Desativa Truco na Mão de Ferro
    EventBroadcaster.ParaTodos(ctx.Assentos, "IRON_HAND_STARTED", 0, ctx.VerificarBot)

    self:prepararBaralhoEDistribuirInternamente()
    self:iniciarTurnosPosDistribuicao()
end


-------------------------------------------------------------------
-- FUNÇÕES AUXILIARES REATORADAS
-------------------------------------------------------------------

-- Função auxiliar para limpar o estado para uma nova rodada
function RoundManager:limparParaNovaRodada(valor)
    self.IDRodada = (self.IDRodada or 0) + 1
    self.CorteFoiRealizado = false
    self.AvaliandoQueda = false
    self.EhMaoDeFerro = false
    self.EquipeMaoDeOnze = nil
    self.QuedasGanhas = { TeamA = 0, TeamB = 0 }
    self.HistoricoQuedas = {}
    self.CartasNaMesa = {}
    self.ValorRodada = valor or 1
    self.MaosJogadores = {}
    self.MapaTokensMaoDeFerro = {}
    
    self.Ctx.TrucoHandler:Resetar()
    EventBroadcaster.ParaTodos(self.Ctx.Assentos, "UPDATE_ROUND_VALUE", self.ValorRodada, self.Ctx.VerificarBot)
end

-- Função auxiliar para preparar e distribuir as cartas internamente
function RoundManager:prepararBaralhoEDistribuirInternamente()
    local ctx = self.Ctx
    self.BaralhoAtual = GerenciadorBaralho.CriarBaralho() 
    GerenciadorBaralho.Embaralhar(self.BaralhoAtual)
    
    -- Simula o corte para remover cartas se necessário, mas sem interação
    GerenciadorBaralho.Cortar(self.BaralhoAtual, 1)
    
    ctx.Estado = "DEALING"
    EventBroadcaster.ParaTodos(ctx.Assentos, "DEALING", 0, ctx.VerificarBot)
    
    self.ViraAtual = table.remove(self.BaralhoAtual, 1)
    GerenciadorBaralho.DefinirManilhas(self.BaralhoAtual, self.ViraAtual)
    
    for i = 1, 4 do
        local nomeAssento = "Cadeira"..i
        local jogador = ctx.Assentos[nomeAssento]
        local mao = {table.remove(self.BaralhoAtual, 1), table.remove(self.BaralhoAtual, 1), table.remove(self.BaralhoAtual, 1)}
        self.MaosJogadores[jogador] = mao
        if ctx:EBot(jogador) then
            jogador:ReceberMao(mao, self.ViraAtual)
        end
    end
end

-- Função auxiliar para notificar clientes e iniciar os turnos
function RoundManager:iniciarTurnosPosDistribuicao()
    local ctx = self.Ctx
    
    -- Notifica cada jogador de suas cartas
    for i = 1, 4 do
        local nomeAssento = "Cadeira"..i
        local jogador = ctx.Assentos[nomeAssento]
        local mao = self.MaosJogadores[jogador]
        local parceiro = ctx:ObterParceiro(jogador)
        local nomeParceiro = ctx:EBot(parceiro) and parceiro.Nome or (parceiro and parceiro.Name or "...")
        
        if ctx:EBot(jogador) then 
            jogador:ReceberMao(mao, self.ViraAtual)
        elseif jogador then 
            if self.EhMaoDeFerro then
                local tokensCliente = {}
                local mapaJogador = {}
                for idx, cartaReal in ipairs(mao) do
                    local token = "HIDDEN_" .. tostring(idx)
                    mapaJogador[token] = cartaReal.idUnico
                    table.insert(tokensCliente, { idUnico = token, Oculta = true })
                end
                self.MapaTokensMaoDeFerro[jogador] = mapaJogador
                EventBroadcaster.DistribuirCartas(jogador, tokensCliente, self.ViraAtual, nomeParceiro, true)
            else
                EventBroadcaster.DistribuirCartas(jogador, mao, self.ViraAtual, nomeParceiro, false)
            end
        end
    end
    
    local idRodadaAtual = self.IDRodada
    task.wait(1)
    if self.IDRodada ~= idRodadaAtual or ctx.Estado ~= "DEALING" then return end
    ctx.Estado = "PLAYING"
    if ctx.AtualizarEstadoVisualMesa then ctx:AtualizarEstadoVisualMesa() end
    local papeis = self:ObterPapeis()
    self.IndexTurnoAtual = tonumber(papeis.Mao:match("%d+"))
    self:AvancarTurno()
end

--[[
    Transfere a mão e o estado da rodada de um jogador humano que desconectou/saiu
    para o Bot temporário (Drop-in Anti-Abandono), retomando turnos ou decisões pendentes.
    @param jogadorAntigo Player: O jogador humano que deixou a cadeira.
    @param botTemp Bot: O bot temporário que assumiu a cadeira.
    @param nomeAssento string: Nome da cadeira assumida (ex: "Cadeira2").
]]
function RoundManager:SubstituirJogador(jogadorAntigo, botTemp, nomeAssento)
    local ctx = self.Ctx

    -- 1. Transfere as cartas restantes na mão do servidor
    local maoAntiga = self.MaosJogadores[jogadorAntigo]
    self.MaosJogadores[jogadorAntigo] = nil
    if maoAntiga then
        self.MaosJogadores[botTemp] = maoAntiga
        botTemp:ReceberMao(maoAntiga, self.ViraAtual)
    end

    -- 2. Atualiza referência nas cartas já jogadas na queda atual
    for _, jogada in ipairs(self.CartasNaMesa) do
        if jogada.Player == jogadorAntigo then
            jogada.Player = botTemp
        end
    end

    local idRodadaAtual = self.IDRodada

    -- 3. Retoma ações pendentes conforme o estado atual da partida
    if ctx.Estado == "CUTTING" then
        local papeis = self:ObterPapeis()
        if papeis.Corte == nomeAssento and not self.CorteFoiRealizado then
            task.delay(1.2, function()
                if self.IDRodada == idRodadaAtual and not self.CorteFoiRealizado and ctx.Estado == "CUTTING" then
                    self:CortarBaralho(botTemp, 1)
                end
            end)
        end
    elseif ctx.Estado == "ELEVEN_DECISION" then
        local equipeBot = ctx:ObterEquipe(botTemp)
        if self.EquipeMaoDeOnze == equipeBot then
            local temHumanoNaEquipe = false
            for _, p in pairs(ctx.Assentos) do
                if ctx:ObterEquipe(p) == equipeBot and not ctx:EBot(p) then
                    temHumanoNaEquipe = true
                    break
                end
            end
            if not temHumanoNaEquipe then
                local parceiro = ctx:ObterParceiro(botTemp)
                local maoParceiro = self.MaosJogadores[parceiro] or {}
                task.delay(1.5, function()
                    if self.IDRodada == idRodadaAtual and ctx.Estado == "ELEVEN_DECISION" then
                        botTemp:DecidirMaoDeOnze(maoParceiro)
                    end
                end)
            end
        end
    elseif ctx.Estado == "PLAYING" then
        if not ctx.TrucoHandler.Estado.AguardandoResposta and ("Cadeira" .. self.IndexTurnoAtual) == nomeAssento then
            self:AvancarTurno()
        end
    end
end

return RoundManager