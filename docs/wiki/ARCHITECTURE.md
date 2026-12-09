# 🏗️ Arquitetura do Sistema

## Visão Geral

O Truco Paulista segue o modelo **Client-Server autoritativo do Roblox**, onde o servidor é a única fonte de verdade (estado canônico). Clientes apenas exibem informações (2D ScreenGui + 3D SurfaceGui na mesa) e enviam intenções ao servidor. Todo o código-fonte é versionado externamente via **Rojo** (`default.project.json`).

```mermaid
flowchart TD
    subgraph CLIENT["🖥️ Cliente (StarterPlayerScripts.Client)"]
        IC[init.client.luau]
        TV[TableVisuals.luau]
        UIM[UIManager]
        HandUI
        TableUI
        TrucoUI
        ScoreUI
        ShopUI
        LeaderboardUI
        LobbyUI
        TutorialUI
        SoundManager
        CameraManager
    end

    subgraph SERVER["⚙️ Servidor (ServerScriptService)"]
        MS[Main.server.luau]
        TM[TableManager]
        DM[DataManager]
        LM[LeaderboardManager]
        RM[RobuxManager]
        SM[ShopManager]
        AM[AdminManager]

        subgraph CLASSES["Classes de Jogo"]
            Match
            RoundManager
            TrucoHandler
            Bot
            EventBroadcaster
        end

        subgraph UTILS["Utilitários"]
            DeckManager
            RuleManager
            AvatarManager
        end
    end

    subgraph SHARED["📦 Shared (ReplicatedStorage.Shared)"]
        CardSettings
        GameConfig
        BotDummy
        subgraph CONFIGS["Configs (Single Source of Truth)"]
            EconomyConfig
            BotConfig
            GameRulesConfig
        end
    end

    subgraph EVENTS["🔗 ReplicatedStorage.Events"]
        PlayCardEvent
        TrucoEvent
        GameStatusEvent
        RequestAction
        DealCards
        UpdateTurnEvent
        CardPlayedOnTable
        SignalEvent
        ShopActionEvent
        SyncDataEvent
        AdminActionEvent
        MatchmakingEvent
        GetLeaderboardData
        GetRoomsData
    end

    IC --> UIM & TV
    UIM --> HandUI & TableUI & TrucoUI & ScoreUI & ShopUI & LeaderboardUI & LobbyUI & TutorialUI & SoundManager & CameraManager

    MS --> TM & DM & SM & RM & AM & LM
    DM -. OnStatChanged .-> LM
    TM --> Match
    Match --> RoundManager & TrucoHandler & Bot & EventBroadcaster & AvatarManager
    RoundManager --> DeckManager & RuleManager

    CLIENT -- FireServer / InvokeServer --> EVENTS
    EVENTS -- OnServerEvent / OnServerInvoke --> SERVER
    EventBroadcaster -- FireClient --> CLIENT

    SERVER --> SHARED
    CLIENT --> SHARED
```

---

## Módulos e Responsabilidades

### Servidor (`src/server/`)

| Arquivo | Responsabilidade |
|---------|-----------------|
| `Main.server.luau` | Entry point: inicializa `LiveConfigManager`, `PolicyManager`, `AnalyticsManager`, `ProgressionManager`, serviços de loja/ranking/admin, carimbos `BuildStamp`, listener `ServerRestartScheduled`, `TableManager` e `LobbyNPCManager` |
| `TableManager.luau` | Cria instâncias de `Partida` (`Match`), valida payloads com `TokenBucket`, sanitiza nomes com `TextService`, gerencia QuickPlay/Salas Privadas, `TrocarDupla`, `CompletarComBots` e `SairMesa` |
| `DataManager.luau` | Persistência segura em `TrucoData_v1` via `UpdateAsync` com `_SessionLock`, auto-save (`100s`), `BindToClose`, `ProcessarReciboAtomico` e mesclagem aditiva `_MesclarDocumento` preservando 100% dos registros legados |
| `LeaderboardManager.luau` | Gerencia 3 `OrderedDataStore` (`Leaderboard_Vitorias_v1`, `Leaderboard_Pontos_v1`, `Leaderboard_Robux_v1`) com fila debounced (30s) e atualiza quadro/pódio 3D |
| `ShopManager.luau` | Processa `ShopActionEvent` (`"Comprar"` e `"Equipar"`), validando preços de `EconomyConfig` com `TokenBucket` e registrando funis no `AnalyticsManager` |
| `RobuxManager.luau` | Processa Developer Products via `MarketplaceService.ProcessReceipt` priorizando `CurrencySpent` e commit atômico antes de retornar `PurchaseGranted` |
| `AdminManager.luau` | Processa `AdminActionEvent` validando `UserId` fixo (`164867918`) e limites `[1, 100000]` sem poluir ODS/Analytics |
| `LobbyNPCManager.luau` | Controla NPCs do lobby (`Nick0369me` com animação R15 e `copinhodecocacola` com estados otimizados) |
| `Analytics/AnalyticsManager.luau` | Encapsula `AnalyticsService` no servidor: Onboarding (8 passos), funis `MatchFlow`/`ShopCheckout`, Economia Source/Sink e Custom Events |
| `ProgressionManager.luau` | Sequência diária UTC (7 dias), 3 missões diárias, recompensa única de tutorial (`+60` Pontos) e bônus por sequência de vitórias |
| `PolicyManager.luau` | Consulta `PolicyService` por jogador e posse de GamePass VIP com suporte a Free Trial via `GetPassOwnershipAsync` |
| `LiveConfigManager.luau` | Wrapper seguro sobre `ConfigService` com fallbacks locais para ajustes ao vivo sem republicar |
| `Classes/Match.luau` | Orquestra partida completa: reservas atômicas, bots temporários drop-in, contagem, bônus de amigos e recompensas |
| `Classes/RoundManager.luau` | Gerencia cada Mão: corte anti-NaN, árvore completa de Canga (RN-20), turnos com timeout AFK (25s), Mão de Onze e tokens opacos na Mão de Ferro |
| `Classes/TrucoHandler.luau` | Gerencia desafios de Truco com trava de `PLAYING`/`AvaliandoQueda`, bloqueio de `12->12` e verificação de geração pós-wait |
| `Classes/Bot.luau` | IA dos bots delegando decisões táticas para `BotBrain` sem race conditions (`TurnoToken`/`IDDesafio`) |
| `Classes/EventBroadcaster.luau` | Centraliza emissão segura de RemoteEvents para jogadores humanos válidos |
| `Utils/DeckManager.luau` | `--!strict`: cria baralho limpo de 40 cartas, embaralha (`Random.new()`), corta com clamp `[1, 3]` e define manilhas |
| `Utils/RuleManager.luau` | `--!strict`: calcula força e determina vencedor da Queda tratando corretamente empates entre parceiros |
| `Utils/AvatarManager.luau` | Busca avatares de amigos via `Players:GetFriendsAsync()` com `pcall`, cache de 5 min e limpeza em `PlayerRemoving` |
| `Utils/TokenBucket.luau` | Rate-limiter token bucket + verificação de cooldown por `UserId` com limpeza em `PlayerRemoving` |
| `Tests/TrucoUnitTests.luau` | Suíte de testes unitários Luau (13 suítes cobrindo regras, Canga, anti-cheat, Truco, `BotBrain`, `DataManager`, `ProgressionManager` e configs) |

### Cliente (`src/client/`)

| Arquivo | Responsabilidade |
|---------|-----------------|
| `init.client.luau` | Entry point do cliente: inicializa UI/Áudio, pré-carrega skins e slides, escuta RemoteEvents (`SEAT_SYNC`, `IRON_HAND_STARTED`, etc.) e prompt de notificações pós-vitória |
| `TableVisuals.luau` | Renderiza cartas 3D em arco parabólico, burst/shake em manilhas, `ViraCard3D` reutilizável, gestos R15 e leques 3D com `WeldConstraint` |
| `UI/UIManager.luau` | Orquestrador responsivo da `ScreenGui` (`TrucoGui`) com safe areas `TopbarInset`, banners de Canga/especiais, modal de Vitória/Derrota com confete e `ResetTotal()` |
| `UI/HandUI.luau` | Renderiza leque de cartas com estado pendente otimista, suporte à Mão de Ferro oculta e tweens `TweenService` |
| `UI/TableUI.luau` | Grade 2D opcional (`2D: OFF` por padrão) responsiva no centro/lateral |
| `UI/TrucoUI.luau` | Modal animado de desafio de Truco com cores progressivas (3/6/9/12), suporte gamepad (`SelectedObject`) e barra regressiva |
| `UI/ScoreUI.luau` | HUD de cronômetro, placar com punch-scale, valor da mão, histórico de quedas e display da Vira |
| `UI/ShopUI.luau` | Modal de Loja sincronizado com `GetProductInfoAsync` e renderização dirty-flagged |
| `UI/LeaderboardUI.luau` | Modal de Ranking Global com `rbxthumb://` e abas (`Vitórias`, `Pontos`, `Apoiadores`) |
| `UI/LobbyUI.luau` | Barra de lobby (`JOGAR AGORA`, `SALAS`, `CONVIDAR`), controles de espera na mesa e modo Espectador (`ASSISTIR`) |
| `UI/TutorialUI.luau` | Modal de boas-vindas e carrossel de 6 slides de regras integrado ao `GuideAvatar` |
| `UI/CameraManager.luau` | Câmera tabletop com `Spherecast` anti-oclusão, câmera de tensão, tremor (`Tremer`) e modo Espectador |
| `UI/SoundManager.luau` | Áudio mixado com `SoundGroup`s (`BGMGroup`, `SFXGroup` + compressor, `UIGroup`), ducking de BGM, fade de tensão, cap de 3 vozes e fontes 3D (`AudioPlayer`->`AudioFader`->`AudioEmitter` + `Wire`) |

### Shared (`src/shared/`)

| Arquivo | Responsabilidade |
|---------|-----------------|
| `Configs/EconomyConfig.luau` | **Single Source of Truth**: recompensas PvP/PvE, catálogo de skins (`Padrao`, `Praca`, `Rosa`, `Nacional`, `Estrela`) e produtos Robux (`ProdutosPontosMap`, `DoacoesMap`, `ProdutosPrecoRobuxMap`) |
| `Configs/BotConfig.luau` | **Single Source of Truth**: tempos de pensamento/resposta e calibração de dificuldades (`Facil`, `Normal`, `Dificil`) |
| `Configs/GameRulesConfig.luau` | **Single Source of Truth**: `MAX_PLAYERS`, `PONTOS_VITORIA_PARTIDA`, tempos limite, valores de Mão, parâmetros de Mão de Onze/Ferro, `States`, `StateDisplayNames` e `TEAMS` |
| `Utils/BotBrain.luau` | Módulo puro de decisão tática para os Bots (escolha de menor carta vencedora, Truco/escalada e Mão de Onze) |
| `CardSettings.luau` | Naipes, valores, coordenadas de spritesheet (`93x133`), skins (incluindo tint para `Praca`) e `AplicarSkinCarta()` |
| `GameConfig.luau` | Módulo de retrocompatibilidade que reexporta constantes de `GameRulesConfig` |
| `src/server/Assets/BotDummy.rbxm` | Modelo R15 base mapeado em `ServerScriptService.Assets.BotDummy` e clonado pelo servidor para bots |

---

## Fluxo de Estados de uma Partida

```mermaid
stateDiagram-v2
    [*] --> WAITING: Mesa inicializada
    WAITING --> COUNTDOWN: 4 cadeiras ocupadas (Humanos + Bots)
    COUNTDOWN --> WAITING: Jogador humano levanta
    COUNTDOWN --> CUTTING: Contagem (5s) encerra (Mão normal)
    COUNTDOWN --> DEALING: Placar 11x11 (Mão de Ferro)
    COUNTDOWN --> ELEVEN_DECISION: Placar 11x<11 (Mão de Onze)
    CUTTING --> DEALING: Corte realizado ou timeout (11s)
    DEALING --> PLAYING: Cartas distribuídas + 1s
    PLAYING --> PLAYING: Carta jogada (< 4 cartas na queda)
    PLAYING --> PLAYING: Queda avaliada (sem vencedor da Mão ainda)
    PLAYING --> SCORING: Mão encerrada (2 quedas / Canga / Fuga no Truco)
    SCORING --> CUTTING: Próxima Mão (ambos < 11 pts)
    SCORING --> ELEVEN_DECISION: Próxima Mão com 1 equipe em 11 pts
    SCORING --> DEALING: Próxima Mão com ambas equipes em 11 pts
    ELEVEN_DECISION --> PLAYING: Equipe com 11 decide JOGAR (vale 3)
    ELEVEN_DECISION --> SCORING: Equipe com 11 decide CORRER (+1 p/ oponente)
    SCORING --> WAITING: Partida encerrada (placar >= 12) e reset após 8s
```

---

## Protocolo de Rede (`ReplicatedStorage.Events`)

### Cliente → Servidor

| Evento / Função | Tipo | Payload | Handler Servidor |
|-----------------|------|---------|------------------|
| `PlayCardEvent` | `RemoteEvent` | `(cardId: string, escondida: boolean)` | `TableManager` → `Match:JogadorJogarCarta` |
| `TrucoEvent` | `RemoteEvent` | `(acao: "Request"\|"Response", subAcao?: "Aceitar"\|"Correr"\|"Aumentar")` | `TableManager` → `Match:ProcessarAcaoTruco` |
| `GameStatusEvent` | `RemoteEvent` | `(acao: "CutAction"\|"HandOfElevenDecision", valor: number\|string)` | `TableManager` → `Match` |
| `SignalEvent` | `RemoteEvent` | `(tipoSinal: "Sinal_Mao"\|"Sinal_Olhar")` | `TableManager` → `Match:TransmitirSinal` |
| `ShopActionEvent` | `RemoteEvent` | `(acao: "Comprar"\|"Equipar", skinId: string)` | `ShopManager` |
| `AdminActionEvent` | `RemoteEvent` | `(acao: "Adicionar"\|"Remover", alvoNome: string, quantidadeStr: string)` | `AdminManager` |
| `MatchmakingEvent` | `RemoteEvent` | `("QuickPlay"\|"EntrarMesa"\|"EntrarPorCodigo"\|"CriarSala", arg1?, arg2?)` | `TableManager` (UC-15) |
| `GetLeaderboardData` | `RemoteFunction` | `(categoria: "Vitorias"\|"Pontos"\|"Robux")` | `LeaderboardManager` |
| `GetRoomsData` | `RemoteFunction` | `()` → `SalaResumo[]` | `TableManager` (UC-15) |

### Servidor → Cliente

#### RemoteEvents Dedicados

| Evento | Payload | Descrição |
|--------|---------|-----------|
| `DealCards` | `(mao: Card[], vira: Card, nomeParceiro: string)` | Entrega as 3 cartas da mão do jogador e a Vira |
| `UpdateTurnEvent` | `(nomeVez: string, numRodada: number)` | Informa de quem é a vez e qual queda está ativa (1..3) |
| `CardPlayedOnTable` | `(nomeExibicao: string, valor: string, naipe: string, escondida: boolean, skin: string)` | Renderiza carta na UI 2D e na mesa 3D |
| `RequestAction` | `(tipo: "EscolhaOCorte"\|"TrucoChallenge", dados: any)` | Abre menu de corte (`10s`) ou modal de desafio de Truco |
| `SignalEvent` | `(remetente: Player, tipoSinal: string)` | Exibe `BillboardGui` e `Highlight` sobre o remetente |
| `SyncDataEvent` | `(dados: table)` | Atualiza pontos, vitórias e skins em `ShopUI` e `HandUI` |

#### Mensagens via `GameStatusEvent` (emitidas por `EventBroadcaster`)

| Mensagem | Payload (`dados`) | Descrição |
|----------|-------------------|-----------|
| `WAITING` / `COUNTDOWN` / `CUTTING` / `DEALING` | `0` ou segundos | Atualiza status/cronômetro na tela |
| `SHOW_SCOREBOARD` / `HIDE_SCOREBOARD` | `nil` / `0` | Exibe ou oculta placar ao sentar/resetar |
| `SHOW_GAME_UI` / `HIDE_GAME_UI` | `nil` / `0` | Mostra ou reseta toda a HUD da partida |
| `UPDATE_SCORE` | `{TeamA: number, TeamB: number}` | Atualiza placar da partida |
| `UPDATE_ROUND_VALUE` | `number` (`1\|3\|6\|9\|12`) | Atualiza indicador de quanto vale a mão atual |
| `CLEAR_TABLE` | `{TeamA: number, TeamB: number, Winner: string}` | Limpa mesa 2D/3D, atualiza placar de quedas e dispara SFX de vitória/derrota da queda |
| `TEAM_A_WON_HAND` / `TEAM_B_WON_HAND` / `DRAW_HAND` | `{Value, Names}` | Exibe resultado da Mão encerrada |
| `MATCH_WON` | `string` (ex: `"X e Y Venceram!"`) | Exibe overlay de vitória da partida |
| `TRUCO_CALLED` | `number` (`3\|6\|9\|12`) | Toca som de Truco e anuncia pedido |
| `TRUCO_ACEITO` / `TRUCO_FUGIU` / `TRUCO_TIMEOUT` | `number` / `string` / `0` | Resposta ou expiração do desafio |
| `PARTNER_VOTED` / `WAITING_PARTNER` | `string` / `0` | Feedback de votação em dupla humana |
| `SHOW_TRUCO_BTN` / `HIDE_TRUCO_BTN` | `nil` / `0` | Habilita ou oculta botão de Truco |
| `SHOW_ELEVEN_DECISION` / `HIDE_ELEVEN_DECISION` | `maoParceiro: Card[]` / `nil` | Envia cartas do parceiro na Mão de Onze *(handler pendente no cliente)* |
| `UPDATE_STATUS` | `string` | Mensagem genérica de status (ex: motivo de reset ou pontos ganhos) |

---

## Contrato do Mapa 3D (`Workspace`)

Os scripts do projeto dependem diretamente da seguinte estrutura no **Roblox Studio**:

```
Workspace
├── Cenário/                           (Praça Paulista: calçada de pedra portuguesa, decks, pergolados, luminárias, fontes, casario brasileiro e vegetação)
├── MesasFolder/
│   ├── Mesa1 .. Mesa6                 (6 Mesas PvP — 4 humanos; Attribute TipoMesa = "PvP"; feltro verde esmeralda)
│   ├── MesaPvE_Solo_1 .. MesaPvE_Solo_2   (Bots nas cadeiras 2, 3, 4; Attribute TipoMesa = "MesaPvE_Solo"; feltro azul)
│   ├── MesaPvE_Dupla_1 .. MesaPvE_Dupla_2 (Bots nas cadeiras 2, 4; Attribute TipoMesa = "MesaPvE_Dupla"; feltro azul)
│   └── MesaPvE_Trio_1 .. MesaPvE_Trio_2   (Bot na cadeira 4; Attribute TipoMesa = "MesaPvE_Trio"; feltro azul)
│       ├── Mesa/Topo                  (BasePart — referência de altura/centro 3D)
│       ├── Cadeiras/Cadeira1..4       (Cada uma contendo um Seat)
│       └── CartasNaMesa/              (Folder para Parts das cartas jogadas)
├── LeaderboardBoard                   (Part ou Model para SurfaceGui do Top 10)
├── PodioTop3/                         (Palco/Pódio 3D ao lado do LeaderboardBoard populado por LeaderboardManager)
│   ├── Pedestal1..3/                  (Contendo Base, Topo, PontoAvatar e Placa/PlacaPodioGui)
│   └── AvataresTop3/                  (Folder onde os avatares reais do Top 3 de Vitórias são instanciados)
└── Tutorial/
    ├── Barraquinha                    (Quiosque temático de praça)
    └── copinhodecocacola              (NPC guia com ProximityPrompt `PromptTutorial` para abrir TutorialUI)
```

---

## Ecossistema SDD: Skills Automatizadas e MCP

- **Skills (`.gemini/skills/` e espelho `skills/`)**:
  - `truco-core-rules`: Invariantes de força, manilhas, cartas cobertas e canga + `tests/test_rules.py`.
  - `truco-match-flow`: Máquina de estados, escalonamento `1->3->6->9->12` e anti-cheat + `tests/test_match_flow.py`.
  - `game-balance-economy`: Validação de `src/shared/Configs/` e compliance `RN-09` + `tests/validate_configs.py`.
- **Servidores MCP**:
  - `Roblox_Studio`: Inspeção e manipulação da hierarquia, propriedades, scripts e capturas de tela em tempo real no Studio.
  - `roblox-studio-logs` (`tools/mcp_roblox_logs/server.py`): Leitura de output, erros e warnings de execução do Roblox Studio.
