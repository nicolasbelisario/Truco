local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BotConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Configs"):WaitForChild("BotConfig"))
local BotBrain = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("BotBrain"))

local Bot = {}
Bot.__index = Bot

-- [MÉTODO] Cria uma nova instância de um Bot na cadeira especificada
function Bot.novo(nome, nomeAssento, instanciaPartida, dificuldade, temporario)
    local self = setmetatable({}, Bot)
    self.Nome = nome -- Nome de exibição (ex: "Bot Rival 1")
    self.NomeAssento = nomeAssento -- "Cadeira2", "Cadeira3", etc.
    self.Partida = instanciaPartida -- Referência à mesa/partida atual
    self.Dificuldade = dificuldade or BotConfig.DificuldadeAtiva
    self.Mao = {} -- Cartas do bot
    self.ViraAtual = nil
    self.EBot = true -- Identificador para o sistema saber que não é humano
    self.Temporario = temporario == true -- Bot substituto (drop-in anti-abandono)
    self.Character = nil -- Bots não têm avatar físico complexo no servidor
    return self
end

-- Verifica se este bot ainda ocupa validamente seu assento na partida
function Bot:EstaAtivoNaPartida()
    return self.Partida ~= nil and self.Partida.Assentos[self.NomeAssento] == self
end

-- [MÉTODO] Salva as cartas que o Bot recebeu na rodada
function Bot:ReceberMao(cartas, vira)
    self.Mao = cartas or {}
    self.ViraAtual = vira
end

-- [MÉTODO] Faz o bot cortar o baralho automaticamente quando for a vez dele
function Bot:CortarAutomatico()
    if self.Partida then
        self.Partida:JogadorCortarBaralho(self, BotConfig.CortePadrao)
    end
end

-- [MÉTODO] Lógica principal de turno: O bot avalia a mesa e joga uma carta (ou pede Truco)
function Bot:JogarTurno(numeroQueda, vira, cartasNaMesa, valorMao, valorTruco, turnoToken)
    local cfgDificuldade = BotConfig.Dificuldades[self.Dificuldade] or BotConfig.Dificuldades.Normal
    local tempoMin = BotConfig.TempoPensamento.MinSegundos
    local tempoMax = BotConfig.TempoPensamento.MaxSegundos

    local idPartidaCaptura = self.Partida and self.Partida.IDPartida
    local idRodadaCaptura = self.Partida and self.Partida.RoundManager and self.Partida.RoundManager.IDRodada
    self.ViraAtual = vira or self.ViraAtual

    task.delay(tempoMin + math.random() * (tempoMax - tempoMin), function()
        if not self:EstaAtivoNaPartida() then return end
        if self.Partida.IDPartida ~= idPartidaCaptura or self.Partida.Estado ~= "PLAYING" then return end
        if self.Partida.RoundManager then
            if self.Partida.RoundManager.IDRodada ~= idRodadaCaptura then return end
            if turnoToken and self.Partida.RoundManager.TurnoToken ~= turnoToken then return end
            if self.Partida.RoundManager.AvaliandoQueda then return end
        end
        if self.Partida.TrucoHandler and self.Partida.TrucoHandler.Estado.AguardandoResposta then return end
        if #self.Mao == 0 then return end

        local equipeBot = self.Partida:ObterEquipe(self)
        local historico = self.Partida.RoundManager and self.Partida.RoundManager.HistoricoQuedas or {}
        local th = self.Partida.TrucoHandler
        local podeTruco = th and th.TrucoAtivo and (th.Estado.EquipePediu ~= equipeBot) and (valorMao < 12)

        -- 1. Decisão tática de pedir Truco/Seis/Nove
        if podeTruco and BotBrain.DecidirPedirTruco({
            Mao = self.Mao,
            Vira = self.ViraAtual,
            HistoricoQuedas = historico,
            EquipeBot = equipeBot,
            ValorMao = valorMao,
            PodePedirTruco = podeTruco,
            Dificuldade = self.Dificuldade,
            ChanceTrucoMaoBase = cfgDificuldade.ChanceTrucoMaoBase,
        }) then
            local aceitoPedido = self.Partida:ProcessarAcaoTruco(self, "Request")
            if aceitoPedido then
                return
            end
        end

        -- 2. Escolha tática da carta (sem matar parceiro nem desperdiçar manilha à toa)
        local cartaEscolhida, esconderCarta = BotBrain.EscolherJogada({
            Mao = self.Mao,
            Vira = self.ViraAtual,
            CartasNaMesa = cartasNaMesa or (self.Partida.RoundManager and self.Partida.RoundManager.CartasNaMesa) or {},
            HistoricoQuedas = historico,
            NumRodada = numeroQueda or 1,
            EquipeBot = equipeBot,
            Dificuldade = self.Dificuldade,
            ChanceEsconder = cfgDificuldade.ChanceEsconderCarta,
        })

        if cartaEscolhida then
            self.Partida:JogadorJogarCarta(self, cartaEscolhida.idUnico, esconderCarta == true)
        end
    end)
end

-- [MÉTODO] Decide se aceita, aumenta ou foge quando alguém pede Truco
function Bot:DecidirTruco(valorProposto, valorAtual, idDesafioEsperado)
    local cfgDificuldade = BotConfig.Dificuldades[self.Dificuldade] or BotConfig.Dificuldades.Normal
    local tempoMin = BotConfig.TempoRespostaTruco.MinSegundos
    local tempoMax = BotConfig.TempoRespostaTruco.MaxSegundos
    local idPartidaCaptura = self.Partida and self.Partida.IDPartida

    task.delay(tempoMin + math.random() * (tempoMax - tempoMin), function()
        if not self:EstaAtivoNaPartida() then return end
        if self.Partida.IDPartida ~= idPartidaCaptura then return end
        local th = self.Partida.TrucoHandler
        if not (th and th.Estado.AguardandoResposta) then return end
        if idDesafioEsperado and th.Estado.IDDesafio ~= idDesafioEsperado then return end

        local equipeBot = self.Partida:ObterEquipe(self)
        local historico = self.Partida.RoundManager and self.Partida.RoundManager.HistoricoQuedas or {}
        local decisao = BotBrain.DecidirRespostaTruco({
            Mao = self.Mao,
            Vira = self.ViraAtual,
            HistoricoQuedas = historico,
            EquipeBot = equipeBot,
            ValorProposto = valorProposto,
            ValorAtual = valorAtual,
            ChanceAceitarTruco = cfgDificuldade.ChanceAceitarTruco,
        })
        self.Partida:ProcessarAcaoTruco(self, "Response", decisao)
    end)
end

-- [MÉTODO] Decide se joga ou corre na Mão de Onze
function Bot:DecidirMaoDeOnze(maoParceiro)
    if not self:EstaAtivoNaPartida() then return end
    local cfgDificuldade = BotConfig.Dificuldades[self.Dificuldade] or BotConfig.Dificuldades.Normal
    local decisao = BotBrain.DecidirMaoDeOnze(self.Mao, maoParceiro, self.ViraAtual, cfgDificuldade)
    self.Partida:JogadorDecidirMaoDeOnze(self, decisao)
end

return Bot