local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Eventos = ReplicatedStorage:WaitForChild("Events")
local TokenBucket = require(script.Parent.Utils:WaitForChild("TokenBucket"))
local AnalyticsManager = require(script.Parent.Analytics:WaitForChild("AnalyticsManager"))

local DataManager = {}
local TrucoDataStore = DataStoreService:GetDataStore("TrucoData_v1")
local sessao = {}
local carregando = {}
local salvando = {}
local naoSalvar = {}

local MAX_RECIBOS_HISTORICO = 100
local SESSION_LOCK_TTL_SEG = 120
local AUTO_SAVE_INTERVALO_SEG = 100

local bucketSync = TokenBucket.novo(2, 0.25) -- máx ~1 req / 4-5s
local bucketAudioPrefs = TokenBucket.novo(4, 1)

local PADRAO = {
    Pontos = 0,
    Vitorias = 0,
    Derrotas = 0,
    PartidasJogadas = 0,
    RobuxGasto = 0,
    SkinsCompradas = {"Padrao"},
    SkinEquipada = "Padrao",
    TutorialVisto = false,
    TutorialRecompensado = false,
    SequenciaLogin = 0,
    UltimoDiaLoginUTC = "",
    SequenciaVitorias = 0,
    MelhorSequenciaVitorias = 0,
    MissoesDiaUTC = "",
    MissoesDiarias = {},
    Audio = { BGM = 0.3, SFX = 1.0, Mutado = false },
}

local function copiarMissoes(lista)
    local res = {}
    if type(lista) ~= "table" then return res end
    for _, item in ipairs(lista) do
        if type(item) == "table" and type(item.Id) == "string" then
            table.insert(res, {
                Id = item.Id,
                Desc = tostring(item.Desc or item.Id),
                Alvo = math.max(1, math.floor(tonumber(item.Alvo) or 1)),
                Progresso = math.max(0, math.floor(tonumber(item.Progresso) or 0)),
                Recompensa = math.max(0, math.floor(tonumber(item.Recompensa) or 0)),
                Concluida = (item.Concluida == true),
                Evento = tostring(item.Evento or "PARTIDA"),
            })
        end
    end
    return res
end

local function copiarArray(lista)
    local res = {}
    if type(lista) == "table" then
        for _, v in ipairs(lista) do
            table.insert(res, v)
        end
    end
    return res
end

local function uniaoArrays(a, b, limite)
    local vistos = {}
    local res = {}
    local function adicionar(origem)
        if type(origem) ~= "table" then return end
        for _, item in ipairs(origem) do
            if item ~= nil and not vistos[item] then
                vistos[item] = true
                table.insert(res, item)
            end
        end
    end
    adicionar(a)
    adicionar(b)
    if limite and #res > limite then
        local inicio = #res - limite + 1
        local cortado = {}
        for i = inicio, #res do
            table.insert(cortado, res[i])
        end
        return cortado
    end
    return res
end

-- Mescla um documento salvo no DataStore com o estado de sessão preservando 100% dos dados legados
function DataManager._MesclarDocumento(oldData, localData, opcoes)
    local old = (type(oldData) == "table") and oldData or {}
    local loc = (type(localData) == "table") and localData or {}
    local opts = (type(opcoes) == "table") and opcoes or {}

    local resultado = {}
    -- Preserva quaisquer campos desconhecidos preexistentes no registro salvo
    for k, v in pairs(old) do
        resultado[k] = v
    end

    local deltaPontos = (type(opts.DeltaPontos) == "number") and opts.DeltaPontos or 0
    local deltaRobux = (type(opts.DeltaRobux) == "number") and opts.DeltaRobux or 0

    local pontosBase = (type(loc.Pontos) == "number" and not opts.UsarOldComoBase) and loc.Pontos
        or ((type(old.Pontos) == "number") and old.Pontos or PADRAO.Pontos)
    local vitoriasBase = (type(loc.Vitorias) == "number" and not opts.UsarOldComoBase) and loc.Vitorias
        or ((type(old.Vitorias) == "number") and old.Vitorias or PADRAO.Vitorias)
    local derrotasBase = (type(loc.Derrotas) == "number" and not opts.UsarOldComoBase) and loc.Derrotas
        or ((type(old.Derrotas) == "number") and old.Derrotas or PADRAO.Derrotas)
    local partidasBase = (type(loc.PartidasJogadas) == "number" and not opts.UsarOldComoBase) and loc.PartidasJogadas
        or ((type(old.PartidasJogadas) == "number") and old.PartidasJogadas or PADRAO.PartidasJogadas)
    local robuxBase = (type(loc.RobuxGasto) == "number" and not opts.UsarOldComoBase) and loc.RobuxGasto
        or ((type(old.RobuxGasto) == "number") and old.RobuxGasto or PADRAO.RobuxGasto)

    -- Garante que nunca regridam estatísticas monotônicas em relação ao disco
    if type(old.Vitorias) == "number" then vitoriasBase = math.max(vitoriasBase, old.Vitorias) end
    if type(old.Derrotas) == "number" then derrotasBase = math.max(derrotasBase, old.Derrotas) end
    if type(old.PartidasJogadas) == "number" then partidasBase = math.max(partidasBase, old.PartidasJogadas) end
    if type(old.RobuxGasto) == "number" then robuxBase = math.max(robuxBase, old.RobuxGasto) end

    resultado.Pontos = math.max(0, pontosBase + deltaPontos)
    resultado.Vitorias = vitoriasBase
    resultado.Derrotas = derrotasBase
    resultado.PartidasJogadas = partidasBase
    resultado.RobuxGasto = math.max(0, robuxBase + deltaRobux)

    local skins = uniaoArrays(
        uniaoArrays(PADRAO.SkinsCompradas, old.SkinsCompradas),
        loc.SkinsCompradas
    )
    resultado.SkinsCompradas = skins

    local skinEq = loc.SkinEquipada or old.SkinEquipada or PADRAO.SkinEquipada
    if not table.find(skins, skinEq) then
        skinEq = PADRAO.SkinEquipada
    end
    resultado.SkinEquipada = skinEq

    local tutVisto = (loc.TutorialVisto == true) or (old.TutorialVisto == true)
        or (old.TutorialVisto == nil and loc.TutorialVisto == nil and resultado.PartidasJogadas > 0)
    resultado.TutorialVisto = tutVisto
    resultado.TutorialRecompensado = (loc.TutorialRecompensado == true)
        or (old.TutorialRecompensado == true)
        or (old.TutorialRecompensado == nil and old.TutorialVisto == true)

    local diaLoginSrc = (type(loc.UltimoDiaLoginUTC) == "string" and #loc.UltimoDiaLoginUTC > 0 and not opts.UsarOldComoBase)
        and loc.UltimoDiaLoginUTC
        or ((type(old.UltimoDiaLoginUTC) == "string") and old.UltimoDiaLoginUTC or PADRAO.UltimoDiaLoginUTC)
    resultado.UltimoDiaLoginUTC = diaLoginSrc

    local seqLoginSrc = (type(loc.SequenciaLogin) == "number" and not opts.UsarOldComoBase) and loc.SequenciaLogin
        or ((type(old.SequenciaLogin) == "number") and old.SequenciaLogin or PADRAO.SequenciaLogin)
    resultado.SequenciaLogin = math.max(0, math.floor(seqLoginSrc))

    local seqVitSrc = (type(loc.SequenciaVitorias) == "number" and not opts.UsarOldComoBase) and loc.SequenciaVitorias
        or ((type(old.SequenciaVitorias) == "number") and old.SequenciaVitorias or PADRAO.SequenciaVitorias)
    resultado.SequenciaVitorias = math.max(0, math.floor(seqVitSrc))

    local melhorSeqVit = math.max(
        tonumber(old.MelhorSequenciaVitorias) or 0,
        (not opts.UsarOldComoBase and tonumber(loc.MelhorSequenciaVitorias)) or 0,
        resultado.SequenciaVitorias
    )
    resultado.MelhorSequenciaVitorias = math.max(0, math.floor(melhorSeqVit))

    local diaMissoesSrc = (type(loc.MissoesDiaUTC) == "string" and #loc.MissoesDiaUTC > 0 and not opts.UsarOldComoBase)
        and loc.MissoesDiaUTC
        or ((type(old.MissoesDiaUTC) == "string") and old.MissoesDiaUTC or PADRAO.MissoesDiaUTC)
    resultado.MissoesDiaUTC = diaMissoesSrc

    local missoesSrc = (type(loc.MissoesDiarias) == "table" and not opts.UsarOldComoBase) and loc.MissoesDiarias
        or ((type(old.MissoesDiarias) == "table") and old.MissoesDiarias or PADRAO.MissoesDiarias)
    resultado.MissoesDiarias = copiarMissoes(missoesSrc)

    local recibos = uniaoArrays(old.RecibosProcessados, loc.RecibosProcessados, MAX_RECIBOS_HISTORICO)
    if type(opts.NovoPurchaseId) == "string" and opts.NovoPurchaseId ~= "" then
        if not table.find(recibos, opts.NovoPurchaseId) then
            table.insert(recibos, opts.NovoPurchaseId)
            if #recibos > MAX_RECIBOS_HISTORICO then
                table.remove(recibos, 1)
            end
        end
    end
    resultado.RecibosProcessados = recibos
    resultado.DataVersion = math.max(tonumber(old.DataVersion) or 0, tonumber(loc.DataVersion) or 0, 1)

    local audioSrc = (type(loc.Audio) == "table" and not opts.UsarOldComoBase) and loc.Audio
        or ((type(old.Audio) == "table") and old.Audio or PADRAO.Audio)
    resultado.Audio = {
        BGM = math.clamp(tonumber(audioSrc.BGM) or PADRAO.Audio.BGM, 0, 1),
        SFX = math.clamp(tonumber(audioSrc.SFX) or PADRAO.Audio.SFX, 0, 1),
        Mutado = (audioSrc.Mutado == true),
    }

    if opts.LiberarSessionLock then
        resultado._SessionLock = nil
    elseif opts.ManterSessionLock then
        resultado._SessionLock = { JobId = game.JobId, UpdatedAt = os.time() }
    end

    return resultado
end

local function executarUpdateComRetry(chave: string, transformFn)
    local ultimoErro = nil
    local resultadoFinal = nil
    for tentativa = 1, 3 do
        local ok, res = pcall(function()
            return TrucoDataStore:UpdateAsync(chave, transformFn)
        end)
        if ok then
            return true, res
        end
        ultimoErro = res
        if tentativa < 3 then
            task.wait(2 ^ (tentativa - 1)) -- 1s, 2s
        end
    end
    return false, ultimoErro
end

local function garantirTutorialEvent()
    local existente = Eventos:FindFirstChild("TutorialEvent")
    if existente then return existente end
    local novo = Instance.new("RemoteEvent")
    novo.Name = "TutorialEvent"
    novo.Parent = Eventos
    return novo
end

local tutorialEvent = garantirTutorialEvent()

-- Callback opcional para LeaderboardManager registrar estatísticas
DataManager.OnStatChanged = nil

local listenersCarregado = {}
local listenersTutorial = {}

function DataManager.AoCarregarJogador(cb)
    if type(cb) == "function" then
        table.insert(listenersCarregado, cb)
    end
end

function DataManager.AoConcluirTutorial(cb)
    if type(cb) == "function" then
        table.insert(listenersTutorial, cb)
    end
end

function DataManager.CarregarDados(jogador)
    if sessao[jogador] or carregando[jogador] then return end
    carregando[jogador] = true
    jogador:SetAttribute("SkinEquipada", PADRAO.SkinEquipada)

    local chave = tostring(jogador.UserId)
    local bloqueadoPorOutroServidor = false
    local ok, dados = false, nil

    for tentativa = 1, 3 do
        bloqueadoPorOutroServidor = false
        ok, dados = pcall(function()
            return TrucoDataStore:UpdateAsync(chave, function(oldData)
                local d = (type(oldData) == "table") and oldData or {}
                local lock = d._SessionLock
                if type(lock) == "table"
                    and lock.JobId ~= nil
                    and lock.JobId ~= ""
                    and lock.JobId ~= game.JobId
                    and type(lock.UpdatedAt) == "number"
                    and (os.time() - lock.UpdatedAt) < SESSION_LOCK_TTL_SEG then
                    bloqueadoPorOutroServidor = true
                    return nil
                end

                local mesclado = DataManager._MesclarDocumento(d, nil, {
                    UsarOldComoBase = true,
                    ManterSessionLock = true,
                })
                return mesclado
            end)
        end)

        if ok and not bloqueadoPorOutroServidor then
            break
        end
        if tentativa < 3 then
            task.wait(2 ^ (tentativa - 1)) -- 1s, 2s
        end
    end

    carregando[jogador] = nil
    if not jogador.Parent then return end

    if ok and not bloqueadoPorOutroServidor and type(dados) == "table" then
        sessao[jogador] = dados
        naoSalvar[jogador] = nil
        DataManager._CriarLeaderstats(jogador)
        DataManager.Sincronizar(jogador)
        AnalyticsManager.RegistrarPassoOnboarding(jogador, 1, "Joined")

        if DataManager.OnStatChanged then
            DataManager.OnStatChanged(jogador, sessao[jogador])
        end
        for _, cb in ipairs(listenersCarregado) do
            task.spawn(cb, jogador, sessao[jogador])
        end
    else
        warn("[DataManager] Erro/lock ao carregar dados de " .. jogador.Name .. ":", tostring(dados))
        naoSalvar[jogador] = true
        if RunService:IsStudio() then
            -- Fallback somente-leitura em ambiente local no Studio (nunca sobrescreve DataStore)
            sessao[jogador] = DataManager._MesclarDocumento({}, nil, {})
            DataManager._CriarLeaderstats(jogador)
            DataManager.Sincronizar(jogador)
        else
            jogador:Kick("Não foi possível carregar seus dados com segurança. Tente entrar novamente em alguns segundos.")
        end
    end
end

local function persistirSessao(jogador, liberarLock)
    local dados = sessao[jogador]
    if not dados or naoSalvar[jogador] then return true end

    local chave = tostring(jogador.UserId)
    local ok, res = executarUpdateComRetry(chave, function(oldData)
        return DataManager._MesclarDocumento(oldData, dados, {
            LiberarSessionLock = liberarLock == true,
            ManterSessionLock = not liberarLock,
        })
    end)

    if not ok then
        warn("[DataManager] Falha ao salvar dados de " .. jogador.Name .. ":", tostring(res))
        return false
    end
    if type(res) == "table" and sessao[jogador] then
        -- Atualiza em memória sem sobrescrever pontos/vitórias ganhos durante o yield do UpdateAsync
        local atual = sessao[jogador]
        atual.SkinsCompradas = uniaoArrays(atual.SkinsCompradas, res.SkinsCompradas)
        atual.RecibosProcessados = uniaoArrays(atual.RecibosProcessados, res.RecibosProcessados, MAX_RECIBOS_HISTORICO)
        atual.DataVersion = math.max(tonumber(atual.DataVersion) or 1, tonumber(res.DataVersion) or 1)
    end
    return true
end

function DataManager.SalvarDadosSemDescarregar(jogador)
    if salvando[jogador] or not sessao[jogador] or naoSalvar[jogador] then return end
    salvando[jogador] = true
    persistirSessao(jogador, false)
    salvando[jogador] = nil
end

function DataManager.SalvarDados(jogador)
    if salvando[jogador] then return end
    salvando[jogador] = true
    local dados = sessao[jogador]
    if dados then
        if not naoSalvar[jogador] then
            persistirSessao(jogador, true)
            if DataManager.OnStatChanged then
                DataManager.OnStatChanged(jogador, dados)
            end
        end
        sessao[jogador] = nil
        naoSalvar[jogador] = nil
    end
    salvando[jogador] = nil
end

function DataManager.MarcarTutorialVisto(jogador, visto)
    local dados = sessao[jogador]
    if not dados then return end
    local novoEstado = (visto ~= false)
    if dados.TutorialVisto ~= novoEstado then
        dados.TutorialVisto = novoEstado
        DataManager.Sincronizar(jogador)
    end
end

function DataManager.ConcluirTutorial(jogador)
    local dados = sessao[jogador]
    if not dados then return end
    if not dados.TutorialVisto then
        dados.TutorialVisto = true
        DataManager.Sincronizar(jogador)
    end
    for _, cb in ipairs(listenersTutorial) do
        task.spawn(cb, jogador)
    end
end

function DataManager.AtualizarPreferenciasAudio(jogador, payload)
    local dados = sessao[jogador]
    if not dados or type(payload) ~= "table" then return end

    local bgm = tonumber(payload.BGM)
    local sfx = tonumber(payload.SFX)
    local mutado = payload.Mutado
    if bgm == nil or bgm ~= bgm or sfx == nil or sfx ~= sfx or type(mutado) ~= "boolean" then
        return
    end

    dados.Audio = {
        BGM = math.clamp(bgm, 0, 1),
        SFX = math.clamp(sfx, 0, 1),
        Mutado = mutado,
    }
end

tutorialEvent.OnServerEvent:Connect(function(jogador, acao, payload)
    if typeof(acao) ~= "string" then return end
    if acao == "MarcarVisto" then
        DataManager.MarcarTutorialVisto(jogador, true)
    elseif acao == "ConcluirTutorial" then
        DataManager.ConcluirTutorial(jogador)
    elseif acao == "BoasVindasExibida" then
        AnalyticsManager.RegistrarPassoOnboarding(jogador, 2, "WelcomeShown")
    elseif acao == "TutorialIniciado" then
        AnalyticsManager.RegistrarPassoOnboarding(jogador, 3, "TutorialStarted")
    elseif acao == "LojaAberta" then
        AnalyticsManager.RegistrarPassoOnboarding(jogador, 8, "ShopOpened")
    elseif acao == "SolicitarSync" then
        if not bucketSync:Consumir(jogador) then return end
        if sessao[jogador] then
            DataManager.Sincronizar(jogador)
        else
            DataManager.CarregarDados(jogador)
        end
    elseif acao == "SalvarAudioPrefs" then
        if not bucketAudioPrefs:Consumir(jogador) then return end
        DataManager.AtualizarPreferenciasAudio(jogador, payload)
    end
end)

function DataManager.Sincronizar(jogador)
    local dados = sessao[jogador]
    if dados then
        jogador:SetAttribute("SkinEquipada", dados.SkinEquipada or PADRAO.SkinEquipada)
        Eventos.SyncDataEvent:FireClient(jogador, dados)
    end
end

function DataManager.AdicionarPontos(jogador, qtd, opcoes)
    local dados = sessao[jogador]
    if not dados then return end
    if type(qtd) ~= "number" or qtd ~= qtd or math.abs(qtd) == math.huge then return end
    local delta = math.floor(qtd)
    dados.Pontos = math.max(0, dados.Pontos + delta)
    local ls = jogador:FindFirstChild("leaderstats")
    if ls and ls:FindFirstChild("Pontos") then ls.Pontos.Value = dados.Pontos end
    if not (opcoes and opcoes.IgnorarSync) then
        DataManager.Sincronizar(jogador)
    end
    if not (opcoes and opcoes.IgnorarAnalytics) and delta ~= 0 then
        local flow = (delta > 0) and Enum.AnalyticsEconomyFlowType.Source or Enum.AnalyticsEconomyFlowType.Sink
        local tipoTx = (opcoes and type(opcoes.TipoTransacao) == "string") and opcoes.TipoTransacao or "GameplayPoints"
        AnalyticsManager.RegistrarEconomia(jogador, flow, math.abs(delta), dados.Pontos, tipoTx, opcoes and opcoes.ItemSku)
    end
    if DataManager.OnStatChanged and not (opcoes and opcoes.IgnorarODS) then
        DataManager.OnStatChanged(jogador, dados)
    end
end

function DataManager.RegistrarResultadoPartida(jogador, venceu)
    local dados = sessao[jogador]
    if not dados then return end
    dados.PartidasJogadas += 1
    if venceu then
        dados.Vitorias += 1
        local ls = jogador:FindFirstChild("leaderstats")
        if ls and ls:FindFirstChild("Vitórias") then ls["Vitórias"].Value = dados.Vitorias end
    else
        dados.Derrotas += 1
    end
    DataManager.Sincronizar(jogador)
    if DataManager.OnStatChanged then
        DataManager.OnStatChanged(jogador, dados)
    end
end

function DataManager.RegistrarGastoRobux(jogador, quantia)
    local dados = sessao[jogador]
    if not dados then return end
    dados.RobuxGasto += (quantia or 0)
    DataManager.Sincronizar(jogador)
    if DataManager.OnStatChanged then
        DataManager.OnStatChanged(jogador, dados)
    end
end

-- Processamento atômico e idempotente de Developer Product (ProcessReceipt - P0-8)
function DataManager.ProcessarReciboAtomico(jogador, purchaseId, deltaPontos, deltaRobux)
    if not jogador or typeof(purchaseId) ~= "string" or purchaseId == "" then
        return false, false
    end
    local dadosSessao = sessao[jogador]
    if not dadosSessao or naoSalvar[jogador] then
        return false, false
    end

    local jaProcessado = false
    if type(dadosSessao.RecibosProcessados) == "table" and table.find(dadosSessao.RecibosProcessados, purchaseId) then
        return true, true
    end

    local documentoAtualizado = nil
    local chave = tostring(jogador.UserId)
    local ok, err = pcall(function()
        documentoAtualizado = TrucoDataStore:UpdateAsync(chave, function(oldData)
            local antigo = (type(oldData) == "table") and oldData or {}
            if type(antigo.RecibosProcessados) == "table" and table.find(antigo.RecibosProcessados, purchaseId) then
                jaProcessado = true
                return nil -- Sem necessidade de reescrever no DataStore
            end

            local mesclado = DataManager._MesclarDocumento(antigo, dadosSessao, {
                DeltaPontos = deltaPontos or 0,
                DeltaRobux = deltaRobux or 0,
                NovoPurchaseId = purchaseId,
                ManterSessionLock = true,
            })
            return mesclado
        end)
    end)

    if not ok then
        warn("[DataManager] Falha ao persistir recibo Robux (" .. purchaseId .. "):", tostring(err))
        return false, false
    end

    if jaProcessado then
        dadosSessao.RecibosProcessados = dadosSessao.RecibosProcessados or {}
        if not table.find(dadosSessao.RecibosProcessados, purchaseId) then
            table.insert(dadosSessao.RecibosProcessados, purchaseId)
        end
        return true, true
    end

    -- Aplica in-place sobre dadosSessao para preservar ganhos de partida ocorridos durante o yield
    dadosSessao.Pontos = math.max(0, (dadosSessao.Pontos or 0) + (deltaPontos or 0))
    dadosSessao.RobuxGasto = math.max(0, (dadosSessao.RobuxGasto or 0) + (deltaRobux or 0))
    dadosSessao.RecibosProcessados = uniaoArrays(
        dadosSessao.RecibosProcessados,
        type(documentoAtualizado) == "table" and documentoAtualizado.RecibosProcessados or { purchaseId },
        MAX_RECIBOS_HISTORICO
    )
    if type(documentoAtualizado) == "table" and type(documentoAtualizado.SkinsCompradas) == "table" then
        dadosSessao.SkinsCompradas = uniaoArrays(dadosSessao.SkinsCompradas, documentoAtualizado.SkinsCompradas)
    end

    local dadosAtuais = sessao[jogador]
    local ls = jogador:FindFirstChild("leaderstats")
    if ls then
        if ls:FindFirstChild("Pontos") then ls.Pontos.Value = dadosAtuais.Pontos end
        if ls:FindFirstChild("Vitórias") then ls["Vitórias"].Value = dadosAtuais.Vitorias end
    end
    DataManager.Sincronizar(jogador)
    if DataManager.OnStatChanged then
        DataManager.OnStatChanged(jogador, dadosAtuais)
    end

    return true, false
end

function DataManager.ObterDados(jogador) return sessao[jogador] end
function DataManager.ObterSkinEquipada(jogador)
    return sessao[jogador] and sessao[jogador].SkinEquipada or "Padrao"
end

function DataManager._CriarLeaderstats(jogador)
    local dados = sessao[jogador]
    if not dados then return end
    local ls = jogador:FindFirstChild("leaderstats") or Instance.new("Folder")
    ls.Name = "leaderstats"
    ls.Parent = jogador
    
    local pts = ls:FindFirstChild("Pontos") or Instance.new("IntValue")
    pts.Name = "Pontos"
    pts.Value = dados.Pontos
    pts.Parent = ls

    local vits = ls:FindFirstChild("Vitórias") or Instance.new("IntValue")
    vits.Name = "Vitórias"
    vits.Value = dados.Vitorias
    vits.Parent = ls
end

if RunService:IsRunning() then
    Players.PlayerAdded:Connect(DataManager.CarregarDados)
    for _, j in ipairs(Players:GetPlayers()) do
        task.spawn(DataManager.CarregarDados, j)
    end
    Players.PlayerRemoving:Connect(DataManager.SalvarDados)

    -- Auto-save periódico (a cada 100s) para proteger progresso e renovar _SessionLock
    task.spawn(function()
        while true do
            task.wait(AUTO_SAVE_INTERVALO_SEG)
            for _, j in ipairs(Players:GetPlayers()) do
                if sessao[j] and not naoSalvar[j] then
                    task.spawn(DataManager.SalvarDadosSemDescarregar, j)
                    task.wait(0.25)
                end
            end
        end
    end)

    game:BindToClose(function()
        if RunService:IsStudio() then return end
        local pendentes = 0
        for _, j in ipairs(Players:GetPlayers()) do
            if sessao[j] and not salvando[j] then
                pendentes += 1
                task.spawn(function()
                    DataManager.SalvarDados(j)
                    pendentes -= 1
                end)
            end
        end

        local inicio = os.clock()
        while (pendentes > 0 or next(salvando) ~= nil) and (os.clock() - inicio) < 24 do
            task.wait(0.1)
        end
    end)
end

return DataManager