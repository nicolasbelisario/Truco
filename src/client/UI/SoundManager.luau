local SoundService    = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local TweenService    = game:GetService("TweenService")
local Players         = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SoundManager = {}

-- Registro de SFX (RN-16)
local SONS = {
    ["Shuffle"]     = "rbxassetid://128706455708345",
    ["Truco"]       = "rbxassetid://7152989885",
    ["TrucoAccept"] = "rbxassetid://84617122458494",
    ["TrucoFlee"]   = "rbxassetid://85843458426701",
    ["CardPlay"]    = "rbxassetid://3456145589",
    ["ZapImpact"]   = "rbxassetid://9113535048",
    ["RoundWin"]    = "rbxassetid://103516326607012",
    ["RoundLose"]   = "rbxassetid://1327132588",
    ["Victory"]     = "rbxassetid://12222253",
    ["Defeat"]      = "rbxassetid://190705984",
    ["Tension"]     = "rbxassetid://9043365842",
}

local ID_AUDIO_FONTE = "rbxassetid://9120557577"

local CUES_META = {
    ["Shuffle"]     = { baseKey = "Shuffle",     baseVol = 0.75, grupo = "SFX", jitterPitch = true },
    ["CardPlay"]    = { baseKey = "CardPlay",    baseVol = 0.70, grupo = "SFX", jitterPitch = true },
    ["Draw"]        = { baseKey = "CardPlay",    baseVol = 0.45, grupo = "SFX", pitch = 1.24 },
    ["UIClick"]     = { baseKey = "CardPlay",    baseVol = 0.30, grupo = "UI",  pitch = 1.58 },
    ["Signal"]      = { baseKey = "TrucoAccept", baseVol = 0.45, grupo = "SFX", pitch = 1.25 },
    ["ZapImpact"]   = { baseKey = "ZapImpact",   baseVol = 0.88, grupo = "SFX", duck = 1.3 },
    ["Truco"]       = { baseKey = "Truco",       baseVol = 0.90, grupo = "SFX", duck = 1.6 },
    ["TrucoAccept"] = { baseKey = "TrucoAccept", baseVol = 0.80, grupo = "SFX" },
    ["TrucoFlee"]   = { baseKey = "TrucoFlee",   baseVol = 0.78, grupo = "SFX" },
    ["RoundWin"]    = { baseKey = "RoundWin",    baseVol = 0.78, grupo = "SFX" },
    ["RoundLose"]   = { baseKey = "RoundLose",   baseVol = 0.72, grupo = "SFX" },
    ["Victory"]     = { baseKey = "Victory",     baseVol = 0.85, grupo = "SFX", duck = 2.4 },
    ["Defeat"]      = { baseKey = "Defeat",      baseVol = 0.80, grupo = "SFX", duck = 2.0 },
    ["Tension"]     = { baseKey = "Tension",     baseVol = 0.40, grupo = "SFX" },
}

local ESCALA_PITCH_TRUCO = {
    [3] = 1.00,
    [6] = 1.06,
    [9] = 1.12,
    [12] = 1.18,
}

-- Playlist de música de fundo (BGM) centralizada (D-04)
local PLAYLIST_BGM = {
    "rbxassetid://1845341094",
    "rbxassetid://1848354536",
    "rbxassetid://1837429944",
    "rbxassetid://9043887091",
    "rbxassetid://1838457617",
}

local ATTR_VOLUME_BGM = "AudioVolumeBGM"
local ATTR_VOLUME_SFX = "AudioVolumeSFX"
local ATTR_MUTADO     = "AudioMutado"

local DEFAULT_VOLUME_BGM = 0.3
local DEFAULT_VOLUME_SFX = 1.0
local DEFAULT_MUTADO     = false

local FATOR_VOLUME_TENSAO_BGM = 1.15
local VELOCIDADE_NORMAL_BGM   = 1.0
local VELOCIDADE_TENSAO_BGM   = 1.15
local FATOR_VOLUME_SFX_TENSAO = 0.40
local MAX_VOZES_POR_CUE       = 3

local inicializado     = false
local prefsCarregadas  = false
local mutado           = DEFAULT_MUTADO
local volumeBGM        = DEFAULT_VOLUME_BGM
local volumeSFX        = DEFAULT_VOLUME_SFX
local modoTensao       = false
local fatorDuckBGM     = 1.0

local objetoMusica: Sound? = nil
local somTensao: Sound?    = nil
local indiceMusicaAtual    = 0
local tweenVelocidadeBGM: Tween? = nil
local tweenTensaoVol: Tween? = nil
local tweenDuckAtual: Tween? = nil
local valorDuckObj: NumberValue? = nil
local tokenDuck = 0

local grupoBGM: SoundGroup? = nil
local grupoSFX: SoundGroup? = nil
local grupoUI: SoundGroup?  = nil
local fadersFontes3D: { AudioFader } = {}

-- Rastreia SFX ativos para aplicar mute/volume imediatamente ([Sound] = multiplicadorCalibrado)
local sonsAtivos: { [Sound]: number } = {}
local vozesPorCue: { [string]: { Sound } } = {}
local listenersEstado: { () -> () }   = {}

local aplicarVolumesAtuais: () -> ()

local function obterJogadorLocal(): Player?
    return Players.LocalPlayer
end

local function notificarListeners()
    for _, cb in ipairs(listenersEstado) do
        task.spawn(cb)
    end
end

local function carregarPreferencias()
    if prefsCarregadas then return end
    prefsCarregadas = true

    local jogador = obterJogadorLocal()
    if not jogador then return end

    local attrBGM = jogador:GetAttribute(ATTR_VOLUME_BGM)
    local attrSFX = jogador:GetAttribute(ATTR_VOLUME_SFX)
    local attrMut = jogador:GetAttribute(ATTR_MUTADO)

    if type(attrBGM) == "number" then
        volumeBGM = math.clamp(attrBGM, 0, 1)
    else
        jogador:SetAttribute(ATTR_VOLUME_BGM, volumeBGM)
    end

    if type(attrSFX) == "number" then
        volumeSFX = math.clamp(attrSFX, 0, 1)
    else
        jogador:SetAttribute(ATTR_VOLUME_SFX, volumeSFX)
    end

    if type(attrMut) == "boolean" then
        mutado = attrMut
    else
        jogador:SetAttribute(ATTR_MUTADO, mutado)
    end
end

local tokenSavePrefs = 0

local function salvarPreferencias()
    local jogador = obterJogadorLocal()
    if jogador then
        jogador:SetAttribute(ATTR_VOLUME_BGM, volumeBGM)
        jogador:SetAttribute(ATTR_VOLUME_SFX, volumeSFX)
        jogador:SetAttribute(ATTR_MUTADO, mutado)
    end

    tokenSavePrefs += 1
    local meuToken = tokenSavePrefs
    task.delay(1.5, function()
        if tokenSavePrefs ~= meuToken then return end
        local eventos = ReplicatedStorage:FindFirstChild("Events")
        local tutEv = eventos and eventos:FindFirstChild("TutorialEvent")
        if tutEv and tutEv:IsA("RemoteEvent") then
            tutEv:FireServer("SalvarAudioPrefs", {
                BGM = volumeBGM,
                SFX = volumeSFX,
                Mutado = mutado,
            })
        end
    end)
end

function SoundManager.AplicarPreferenciasServidor(audioDados)
    if type(audioDados) ~= "table" then return end
    if type(audioDados.BGM) == "number" then
        volumeBGM = math.clamp(audioDados.BGM, 0, 1)
    end
    if type(audioDados.SFX) == "number" then
        volumeSFX = math.clamp(audioDados.SFX, 0, 1)
    end
    if type(audioDados.Mutado) == "boolean" then
        mutado = audioDados.Mutado
    end
    prefsCarregadas = true

    local jogador = obterJogadorLocal()
    if jogador then
        jogador:SetAttribute(ATTR_VOLUME_BGM, volumeBGM)
        jogador:SetAttribute(ATTR_VOLUME_SFX, volumeSFX)
        jogador:SetAttribute(ATTR_MUTADO, mutado)
    end

    aplicarVolumesAtuais()
    notificarListeners()
end

local function calcularVolumeBGMReal(): number
    if mutado then return 0 end
    local fator = modoTensao and FATOR_VOLUME_TENSAO_BGM or 1
    return math.clamp(volumeBGM * fator * fatorDuckBGM, 0, 1)
end

local function calcularVolumeSFXReal(multiplicador: number?): number
    if mutado then return 0 end
    return math.clamp(volumeSFX * (multiplicador or 1), 0, 1)
end

aplicarVolumesAtuais = function()
    if objetoMusica then
        objetoMusica.Volume = calcularVolumeBGMReal()
    end

    if somTensao and not tweenTensaoVol then
        somTensao.Volume = calcularVolumeSFXReal(FATOR_VOLUME_SFX_TENSAO)
    end

    for som, mult in pairs(sonsAtivos) do
        if som and som.Parent then
            som.Volume = calcularVolumeSFXReal(mult)
        else
            sonsAtivos[som] = nil
        end
    end

    local volFonte = mutado and 0 or math.clamp(volumeSFX, 0, 1)
    for _, fader in ipairs(fadersFontes3D) do
        if fader and fader.Parent then
            fader.Volume = volFonte
        end
    end
end

local function garantirSoundGroups()
    local function obterOuCriar(nome: string): SoundGroup
        local g = SoundService:FindFirstChild(nome)
        if g and g:IsA("SoundGroup") then
            return g
        end
        local novo = Instance.new("SoundGroup")
        novo.Name = nome
        novo.Volume = 1
        novo.Parent = SoundService
        return novo
    end

    grupoBGM = obterOuCriar("BGMGroup")
    grupoSFX = obterOuCriar("SFXGroup")
    grupoUI  = obterOuCriar("UIGroup")

    if grupoSFX and not grupoSFX:FindFirstChild("SFXCompressor") then
        local comp = Instance.new("CompressorSoundEffect")
        comp.Name = "SFXCompressor"
        comp.Threshold = -10
        comp.Ratio = 4
        comp.GainMakeup = 0
        comp.Parent = grupoSFX
    end
end

local function duckBGM(alvoFator: number, duracaoManter: number)
    if not valorDuckObj then
        local nv = Instance.new("NumberValue")
        nv.Name = "BGM_DuckFactor"
        nv.Value = 1
        nv.Parent = SoundService
        nv.Changed:Connect(function(v)
            fatorDuckBGM = v
            if objetoMusica then
                objetoMusica.Volume = calcularVolumeBGMReal()
            end
        end)
        valorDuckObj = nv
    end

    tokenDuck += 1
    local meuToken = tokenDuck
    if tweenDuckAtual then
        tweenDuckAtual:Cancel()
        tweenDuckAtual = nil
    end

    tweenDuckAtual = TweenService:Create(valorDuckObj :: NumberValue, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Value = math.clamp(alvoFator, 0.2, 1),
    })
    tweenDuckAtual:Play()

    task.delay(duracaoManter, function()
        if tokenDuck ~= meuToken or not valorDuckObj then return end
        tweenDuckAtual = TweenService:Create(valorDuckObj, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
            Value = 1.0,
        })
        tweenDuckAtual:Play()
    end)
end

local function anexarAudioBacia(bacia: Instance)
    if not bacia:IsA("BasePart") or bacia.Name ~= "AguaBaciaPrincipal" then return end
    if bacia:FindFirstChild("FountainAudioAttachment") then return end

    local ok, err = pcall(function()
        local att = Instance.new("Attachment")
        att.Name = "FountainAudioAttachment"
        att.Position = Vector3.new(0, 0.6, 0)
        att.Parent = bacia

        local player = Instance.new("AudioPlayer")
        player.Name = "FountainPlayer"
        player.Asset = ID_AUDIO_FONTE
        player.Looping = true
        player.Volume = 0.28
        player.Parent = att

        local fader = Instance.new("AudioFader")
        fader.Name = "FountainFader"
        fader.Volume = mutado and 0 or math.clamp(volumeSFX, 0, 1)
        fader.Parent = att

        local emitter = Instance.new("AudioEmitter")
        emitter.Name = "FountainEmitter"
        emitter.AcousticSimulationEnabled = true
        pcall(function()
            emitter:SetDistanceAttenuation({
                [6] = 1,
                [26] = 0.25,
                [48] = 0,
            })
        end)
        emitter.Parent = att

        local wire1 = Instance.new("Wire")
        wire1.Name = "WirePlayerToFader"
        wire1.SourceInstance = player
        wire1.TargetInstance = fader
        wire1.Parent = att

        local wire2 = Instance.new("Wire")
        wire2.Name = "WireFaderToEmitter"
        wire2.SourceInstance = fader
        wire2.TargetInstance = emitter
        wire2.Parent = att

        table.insert(fadersFontes3D, fader)
        player:Play()
    end)
    if not ok then
        warn("[SoundManager] Falha ao anexar áudio 3D da fonte:", tostring(err))
    end
end

local function inicializarAudioFontes()
    task.spawn(function()
        local cenario = workspace:FindFirstChild("Cenário") or workspace:WaitForChild("Cenário", 15)
        if not cenario then return end
        local fontes = cenario:FindFirstChild("FontesBrasileiras") or cenario:WaitForChild("FontesBrasileiras", 15)
        if not fontes then return end

        for _, desc in ipairs(fontes:GetDescendants()) do
            anexarAudioBacia(desc)
        end
        fontes.DescendantAdded:Connect(anexarAudioBacia)
    end)
end

local function precarregarAudios()
    task.spawn(function()
        local instancias: { Instance } = {}

        for nome, id in pairs(SONS) do
            local s = Instance.new("Sound")
            s.Name    = "Preload_SFX_" .. nome
            s.SoundId = id
            table.insert(instancias, s)
        end

        for i, id in ipairs(PLAYLIST_BGM) do
            local s = Instance.new("Sound")
            s.Name    = "Preload_BGM_" .. tostring(i)
            s.SoundId = id
            table.insert(instancias, s)
        end

        pcall(function()
            ContentProvider:PreloadAsync(instancias, function(assetId, status)
                if status ~= Enum.AssetFetchStatus.Success then
                    warn("[SoundManager] Falha ao pré-carregar áudio:", tostring(assetId), tostring(status))
                end
            end)
        end)

        for _, s in ipairs(instancias) do
            s:Destroy()
        end
    end)
end

local function escolherProximoIndiceBGM(): number
    if #PLAYLIST_BGM <= 1 then return 1 end
    local novoIndice = math.random(1, #PLAYLIST_BGM)
    if novoIndice == indiceMusicaAtual then
        novoIndice = (novoIndice % #PLAYLIST_BGM) + 1
    end
    return novoIndice
end

local sequenciaBGM = 0

local function tocarProximaMusica(tentativasRestantes: number?)
    if not objetoMusica or #PLAYLIST_BGM == 0 then return end
    local restantes = tentativasRestantes or #PLAYLIST_BGM
    if restantes <= 0 then
        warn("[SoundManager] Nenhuma faixa BGM carregou dentro do timeout; pausando ciclo de tentativas.")
        return
    end

    sequenciaBGM += 1
    local minhaSeq = sequenciaBGM

    indiceMusicaAtual = escolherProximoIndiceBGM()
    local idEscolhido = PLAYLIST_BGM[indiceMusicaAtual]

    objetoMusica.SoundId = idEscolhido
    objetoMusica.Volume  = calcularVolumeBGMReal()
    objetoMusica.PlaybackSpeed = modoTensao and VELOCIDADE_TENSAO_BGM or VELOCIDADE_NORMAL_BGM

    if not objetoMusica.IsLoaded then
        local inicio = os.clock()
        while objetoMusica and not objetoMusica.IsLoaded and (os.clock() - inicio) < 5 do
            if sequenciaBGM ~= minhaSeq or objetoMusica.SoundId ~= idEscolhido then
                return
            end
            task.wait(0.1)
        end
    end

    if not objetoMusica or sequenciaBGM ~= minhaSeq or objetoMusica.SoundId ~= idEscolhido then
        return
    end

    if not objetoMusica.IsLoaded then
        warn("[SoundManager] Timeout ao carregar BGM:", idEscolhido)
        task.spawn(tocarProximaMusica, restantes - 1)
        return
    end

    objetoMusica.Volume = calcularVolumeBGMReal()
    objetoMusica:Play()
end

local function garantirBGMInstanciada()
    if objetoMusica and objetoMusica.Parent then return end

    -- Reaproveita se já existir uma instância prévia no SoundService
    local existente = SoundService:FindFirstChild("BackgroundMusic")
    if existente and existente:IsA("Sound") then
        objetoMusica = existente
    else
        local musica = Instance.new("Sound")
        musica.Name   = "BackgroundMusic"
        musica.Looped = false
        musica.Parent = SoundService
        objetoMusica  = musica
    end

    if objetoMusica then
        objetoMusica.SoundGroup    = grupoBGM
        objetoMusica.Volume        = calcularVolumeBGMReal()
        objetoMusica.PlaybackSpeed = modoTensao and VELOCIDADE_TENSAO_BGM or VELOCIDADE_NORMAL_BGM
        objetoMusica.Ended:Connect(function()
            task.spawn(tocarProximaMusica)
        end)
    end
end

function SoundManager.Inicializar()
    if inicializado then return end
    inicializado = true

    garantirSoundGroups()
    carregarPreferencias()
    precarregarAudios()
    garantirBGMInstanciada()
    inicializarAudioFontes()
    task.spawn(tocarProximaMusica)
end

function SoundManager.Tocar(nomeSom: string, opcoes: any?)
    carregarPreferencias()
    garantirSoundGroups()

    local meta = CUES_META[nomeSom]
    local baseKey = (meta and meta.baseKey) or nomeSom
    local id = SONS[baseKey]
    if not id then return end

    local multExtra = 1
    local valorTruco: number? = nil
    local pitchOverride: number? = nil
    if type(opcoes) == "number" then
        multExtra = opcoes
    elseif type(opcoes) == "table" then
        if type(opcoes.Multiplicador) == "number" then
            multExtra = opcoes.Multiplicador
        end
        if type(opcoes.ValorTruco) == "number" then
            valorTruco = opcoes.ValorTruco
        end
        if type(opcoes.Pitch) == "number" then
            pitchOverride = opcoes.Pitch
        end
    end

    local listaVozes = vozesPorCue[nomeSom]
    if not listaVozes then
        listaVozes = {}
        vozesPorCue[nomeSom] = listaVozes
    end
    for i = #listaVozes, 1, -1 do
        if not listaVozes[i] or not listaVozes[i].Parent then
            table.remove(listaVozes, i)
        end
    end
    if #listaVozes >= MAX_VOZES_POR_CUE then
        local maisAntigo = table.remove(listaVozes, 1)
        if maisAntigo and maisAntigo.Parent then
            maisAntigo:Stop()
            maisAntigo:Destroy()
        end
    end

    local baseVol = (meta and meta.baseVol) or 0.80
    local multCalibrado = math.clamp(baseVol * multExtra, 0, 1)

    local som = Instance.new("Sound")
    som.Name       = "SFX_" .. nomeSom
    som.SoundId    = id
    som.SoundGroup = (meta and meta.grupo == "UI") and grupoUI or grupoSFX
    som.Volume     = calcularVolumeSFXReal(multCalibrado)

    local velocidade = (meta and meta.pitch) or 1.0
    if pitchOverride then
        velocidade = pitchOverride
    elseif nomeSom == "Truco" and valorTruco and ESCALA_PITCH_TRUCO[valorTruco] then
        velocidade = ESCALA_PITCH_TRUCO[valorTruco]
    elseif meta and meta.jitterPitch then
        velocidade = 0.96 + (math.random() * 0.08)
    end
    som.PlaybackSpeed = velocidade
    som.Parent = SoundService

    sonsAtivos[som] = multCalibrado
    table.insert(listaVozes, som)

    local destruido = false
    local function limparSom()
        if destruido then return end
        destruido = true
        sonsAtivos[som] = nil
        local idx = table.find(listaVozes, som)
        if idx then table.remove(listaVozes, idx) end
        if som and som.Parent then
            som:Destroy()
        end
    end

    som.Ended:Connect(limparSom)
    som.Stopped:Connect(limparSom)
    task.delay(8, limparSom)
    som:Play()

    if meta and meta.duck and not mutado then
        duckBGM(0.35, meta.duck)
    end
end

-- Alterna o estado de mudo global (BGM + SFX) e retorna o novo estado (true = mutado)
function SoundManager.AlternarMute(): boolean
    carregarPreferencias()
    mutado = not mutado
    aplicarVolumesAtuais()
    salvarPreferencias()
    notificarListeners()
    return mutado
end

function SoundManager.DefinirMute(novoEstado: boolean): boolean
    carregarPreferencias()
    mutado = (novoEstado == true)
    aplicarVolumesAtuais()
    salvarPreferencias()
    notificarListeners()
    return mutado
end

-- Retorna se o áudio global está mutado
function SoundManager.EstaMutado(): boolean
    carregarPreferencias()
    return mutado
end

function SoundManager.DefinirVolumeBGM(novoVolume: number)
    carregarPreferencias()
    volumeBGM = math.clamp(tonumber(novoVolume) or DEFAULT_VOLUME_BGM, 0, 1)
    aplicarVolumesAtuais()
    salvarPreferencias()
    notificarListeners()
end

function SoundManager.ObterVolumeBGM(): number
    carregarPreferencias()
    return volumeBGM
end

function SoundManager.DefinirVolumeSFX(novoVolume: number)
    carregarPreferencias()
    volumeSFX = math.clamp(tonumber(novoVolume) or DEFAULT_VOLUME_SFX, 0, 1)
    aplicarVolumesAtuais()
    salvarPreferencias()
    notificarListeners()
end

function SoundManager.ObterVolumeSFX(): number
    carregarPreferencias()
    return volumeSFX
end

-- Ajusta trilha dinâmica e som de tensão para Mão de Onze / Mão de Ferro
function SoundManager.DefinirModoTensao(ativo: boolean)
    carregarPreferencias()
    local novoEstado = (ativo == true)
    if modoTensao == novoEstado then return end
    modoTensao = novoEstado

    if tweenVelocidadeBGM then
        tweenVelocidadeBGM:Cancel()
        tweenVelocidadeBGM = nil
    end

    if objetoMusica then
        local velocidadeAlvo = modoTensao and VELOCIDADE_TENSAO_BGM or VELOCIDADE_NORMAL_BGM
        tweenVelocidadeBGM = TweenService:Create(
            objetoMusica,
            TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
            { PlaybackSpeed = velocidadeAlvo }
        )
        tweenVelocidadeBGM:Play()
    end

    aplicarVolumesAtuais()

    if tweenTensaoVol then
        tweenTensaoVol:Cancel()
        tweenTensaoVol = nil
    end

    if modoTensao then
        local idTensao = SONS["Tension"]
        if idTensao then
            if not somTensao then
                local s = Instance.new("Sound")
                s.Name       = "SFX_TensionLoop"
                s.SoundId    = idTensao
                s.SoundGroup = grupoSFX
                s.Looped     = true
                s.Volume     = 0
                s.Parent     = SoundService
                somTensao    = s
            end
            if somTensao then
                local volAlvo = calcularVolumeSFXReal(FATOR_VOLUME_SFX_TENSAO)
                if not somTensao.IsPlaying then
                    somTensao.Volume = 0
                    somTensao:Play()
                end
                tweenTensaoVol = TweenService:Create(somTensao, TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
                    Volume = volAlvo,
                })
                tweenTensaoVol.Completed:Connect(function()
                    tweenTensaoVol = nil
                end)
                tweenTensaoVol:Play()
            end
        end
    else
        if somTensao and somTensao.IsPlaying then
            local alvoSom = somTensao
            tweenTensaoVol = TweenService:Create(alvoSom, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
                Volume = 0,
            })
            tweenTensaoVol.Completed:Connect(function(status)
                tweenTensaoVol = nil
                if status == Enum.PlaybackState.Completed and not modoTensao and alvoSom then
                    alvoSom:Stop()
                end
            end)
            tweenTensaoVol:Play()
        end
    end
end

function SoundManager.EstaEmModoTensao(): boolean
    return modoTensao
end

function SoundManager.AoMudarEstadoAudio(callback: () -> ())
    table.insert(listenersEstado, callback)
end

function SoundManager.ObterSonsRegistrados(): { [string]: string }
    local copia = {}
    for k, v in pairs(SONS) do
        copia[k] = v
    end
    return copia
end

return SoundManager
