--!strict
--[[
    ProgressionManager.luau
    Retenção e progressão aditiva do jogador:
    - Sequência diária de login UTC (7 dias em ciclo)
    - 3 missões diárias renovadas por dia UTC
    - Recompensa única ao concluir o tutorial (+60 Pontos)
    - Sequência de vitórias com bônus em 3+ seguidas
]]

local AnalyticsManager = require(script.Parent:WaitForChild("Analytics"):WaitForChild("AnalyticsManager"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local LiveConfigManager = require(script.Parent:WaitForChild("LiveConfigManager"))

local ProgressionManager = {}

local RECOMPENSAS_LOGIN_DIARIO = { 15, 20, 25, 30, 40, 50, 75 }

local function obterDiaUTC(timestamp: number?): string
    return os.date("!%Y-%m-%d", timestamp or os.time())
end

local function converterDiaParaTimestamp(diaUTC: string?): number?
    if type(diaUTC) ~= "string" then return nil end
    local ano, mes, dia = diaUTC:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if not ano or not mes or not dia then return nil end
    return os.time({
        year = tonumber(ano) :: number,
        month = tonumber(mes) :: number,
        day = tonumber(dia) :: number,
        hour = 0,
        min = 0,
        sec = 0,
    })
end

function ProgressionManager._CalcularEstadoLoginDiario(
    ultimoDiaUTC: string?,
    sequenciaAtual: number?,
    hojeUTC: string?
): (boolean, number, number, string)
    local hoje = hojeUTC or obterDiaUTC()
    local seqAtual = math.max(0, math.floor(tonumber(sequenciaAtual) or 0))

    if type(ultimoDiaUTC) == "string" and ultimoDiaUTC == hoje then
        return false, math.max(1, seqAtual), 0, hoje
    end

    local tsHoje = converterDiaParaTimestamp(hoje)
    local tsUltimo = converterDiaParaTimestamp(ultimoDiaUTC)
    local novaSequencia = 1
    if tsHoje and tsUltimo then
        local diffSeg = tsHoje - tsUltimo
        if diffSeg >= 82800 and diffSeg <= 90000 then
            novaSequencia = seqAtual + 1
        end
    end

    local idxCiclo = ((novaSequencia - 1) % #RECOMPENSAS_LOGIN_DIARIO) + 1
    local recompensa = RECOMPENSAS_LOGIN_DIARIO[idxCiclo]
    return true, novaSequencia, recompensa, hoje
end

function ProgressionManager._CriarMissoesDoDia(): { any }
    return {
        {
            Id = "jogar_1",
            Desc = "Jogar 1 partida",
            Alvo = 1,
            Progresso = 0,
            Recompensa = 25,
            Concluida = false,
            Evento = "PARTIDA",
        },
        {
            Id = "vencer_1",
            Desc = "Vencer 1 partida",
            Alvo = 1,
            Progresso = 0,
            Recompensa = 40,
            Concluida = false,
            Evento = "VITORIA",
        },
        {
            Id = "truco_2",
            Desc = "Participar de 2 desafios de Truco",
            Alvo = 2,
            Progresso = 0,
            Recompensa = 30,
            Concluida = false,
            Evento = "TRUCO",
        },
    }
end

function ProgressionManager._AvancarMissoes(missoes: any, tipoEvento: string, delta: number?): (number, { string })
    if type(missoes) ~= "table" then
        return 0, {}
    end
    local inc = math.max(1, math.floor(tonumber(delta) or 1))
    local pontosGanhos = 0
    local concluidasAgora: { string } = {}

    for _, m in ipairs(missoes) do
        if type(m) == "table" and m.Evento == tipoEvento and m.Concluida ~= true then
            local alvo = math.max(1, math.floor(tonumber(m.Alvo) or 1))
            local prog = math.max(0, math.floor(tonumber(m.Progresso) or 0)) + inc
            m.Progresso = math.min(alvo, prog)
            if m.Progresso >= alvo then
                m.Concluida = true
                local rec = math.max(0, math.floor(tonumber(m.Recompensa) or 0))
                pontosGanhos += rec
                table.insert(concluidasAgora, tostring(m.Desc or m.Id))
            end
        end
    end

    return pontosGanhos, concluidasAgora
end

local function garantirMissoesAtualizadas(dados: any, hojeUTC: string): boolean
    if dados.MissoesDiaUTC ~= hojeUTC or type(dados.MissoesDiarias) ~= "table" or #dados.MissoesDiarias == 0 then
        dados.MissoesDiaUTC = hojeUTC
        dados.MissoesDiarias = ProgressionManager._CriarMissoesDoDia()
        return true
    end
    return false
end

function ProgressionManager.AoCarregarDados(jogador: Player, dados: any)
    local hoje = obterDiaUTC()
    local alterou = garantirMissoesAtualizadas(dados, hoje)

    local ganhaHoje, novaSeq, recompensa, novoDia = ProgressionManager._CalcularEstadoLoginDiario(
        dados.UltimoDiaLoginUTC,
        dados.SequenciaLogin,
        hoje
    )

    if ganhaHoje and recompensa > 0 then
        dados.UltimoDiaLoginUTC = novoDia
        dados.SequenciaLogin = novaSeq
        DataManager.AdicionarPontos(jogador, recompensa, {
            IgnorarAnalytics = true,
            IgnorarSync = true,
        })
        AnalyticsManager.RegistrarEconomia(
            jogador,
            Enum.AnalyticsEconomyFlowType.Source,
            recompensa,
            dados.Pontos,
            "DailyLogin",
            "Day_" .. tostring(((novaSeq - 1) % 7) + 1)
        )
        alterou = true
    end

    if alterou then
        DataManager.Sincronizar(jogador)
    end
end

function ProgressionManager.ConcederRecompensaTutorial(jogador: Player): boolean
    local dados = DataManager.ObterDados(jogador)
    if not dados then return false end

    if dados.TutorialRecompensado == true then
        return false
    end

    dados.TutorialRecompensado = true
    local recompensa = math.max(0, math.floor(LiveConfigManager.ObterNumero("TutorialRecompensaPontos", jogador)))
    if recompensa > 0 then
        DataManager.AdicionarPontos(jogador, recompensa, {
            IgnorarAnalytics = true,
            IgnorarSync = true,
        })
        AnalyticsManager.RegistrarEconomia(
            jogador,
            Enum.AnalyticsEconomyFlowType.Source,
            recompensa,
            dados.Pontos,
            "TutorialReward",
            "TutorialConcluido"
        )
    end

    AnalyticsManager.RegistrarPassoOnboarding(jogador, 4, "TutorialCompleted")
    AnalyticsManager.RegistrarEventoCustom(jogador, "TutorialOutcome", 1, { "Completed" })
    DataManager.Sincronizar(jogador)
    task.spawn(DataManager.SalvarDadosSemDescarregar, jogador)
    return true
end

function ProgressionManager.RegistrarPartidaConcluida(jogador: Player, venceu: boolean, modo: string?)
    if typeof(jogador) ~= "Instance" or not jogador:IsA("Player") then return end
    local dados = DataManager.ObterDados(jogador)
    if not dados then return end

    local hoje = obterDiaUTC()
    garantirMissoesAtualizadas(dados, hoje)

    if venceu then
        dados.SequenciaVitorias = (tonumber(dados.SequenciaVitorias) or 0) + 1
        dados.MelhorSequenciaVitorias = math.max(tonumber(dados.MelhorSequenciaVitorias) or 0, dados.SequenciaVitorias)
        if dados.SequenciaVitorias >= 3 then
            DataManager.AdicionarPontos(jogador, 10, {
                IgnorarAnalytics = true,
                IgnorarSync = true,
            })
            AnalyticsManager.RegistrarEconomia(
                jogador,
                Enum.AnalyticsEconomyFlowType.Source,
                10,
                dados.Pontos,
                "WinStreakBonus",
                "Streak_" .. tostring(math.min(dados.SequenciaVitorias, 10)),
                { modo or "PvP" }
            )
        end
    else
        dados.SequenciaVitorias = 0
    end

    local ptsMissao, concluidas = ProgressionManager._AvancarMissoes(dados.MissoesDiarias, "PARTIDA", 1)
    if venceu then
        local ptsVit, conclVit = ProgressionManager._AvancarMissoes(dados.MissoesDiarias, "VITORIA", 1)
        ptsMissao += ptsVit
        for _, desc in ipairs(conclVit) do
            table.insert(concluidas, desc)
        end
    end

    if ptsMissao > 0 then
        DataManager.AdicionarPontos(jogador, ptsMissao, {
            IgnorarAnalytics = true,
            IgnorarSync = true,
        })
        AnalyticsManager.RegistrarEconomia(
            jogador,
            Enum.AnalyticsEconomyFlowType.Source,
            ptsMissao,
            dados.Pontos,
            "DailyMission",
            concluidas[1] or "MissaoDiaria"
        )
    end

    DataManager.Sincronizar(jogador)
end

function ProgressionManager.RegistrarInteracaoTruco(jogador: Player)
    if typeof(jogador) ~= "Instance" or not jogador:IsA("Player") then return end
    local dados = DataManager.ObterDados(jogador)
    if not dados then return end

    local hoje = obterDiaUTC()
    garantirMissoesAtualizadas(dados, hoje)

    local ptsMissao, concluidas = ProgressionManager._AvancarMissoes(dados.MissoesDiarias, "TRUCO", 1)
    if ptsMissao > 0 then
        DataManager.AdicionarPontos(jogador, ptsMissao, {
            IgnorarAnalytics = true,
            IgnorarSync = true,
        })
        AnalyticsManager.RegistrarEconomia(
            jogador,
            Enum.AnalyticsEconomyFlowType.Source,
            ptsMissao,
            dados.Pontos,
            "DailyMission",
            concluidas[1] or "TrucoMissao"
        )
        DataManager.Sincronizar(jogador)
    end
end

local inicializado = false

function ProgressionManager.Inicializar()
    if inicializado then return end
    inicializado = true
    DataManager.AoCarregarJogador(ProgressionManager.AoCarregarDados)
    DataManager.AoConcluirTutorial(ProgressionManager.ConcederRecompensaTutorial)
end

return ProgressionManager
