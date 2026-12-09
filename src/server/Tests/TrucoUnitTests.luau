--!strict
--[[
    TrucoUnitTests.luau
    Suíte de testes unitários reais executados diretamente sobre os ModuleScripts
    de produção em ReplicatedStorage e ServerScriptService (sem tocar em DataStore real).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ServerRoot = script.Parent.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CardSettings = require(Shared:WaitForChild("CardSettings"))
local EconomyConfig = require(Shared:WaitForChild("Configs"):WaitForChild("EconomyConfig"))
local BotBrain = require(Shared:WaitForChild("Utils"):WaitForChild("BotBrain"))

local RuleManager = require(ServerRoot:WaitForChild("Utils"):WaitForChild("RuleManager"))
local DeckManager = require(ServerRoot:WaitForChild("Utils"):WaitForChild("DeckManager"))
local TokenBucket = require(ServerRoot:WaitForChild("Utils"):WaitForChild("TokenBucket"))
local DataManager = require(ServerRoot:WaitForChild("DataManager"))
local ProgressionManager = require(ServerRoot:WaitForChild("ProgressionManager"))
local RoundManager = require(ServerRoot:WaitForChild("Classes"):WaitForChild("RoundManager"))
local TrucoHandler = require(ServerRoot:WaitForChild("Classes"):WaitForChild("TrucoHandler"))

local TrucoUnitTests = {}

local function assertEqual(atual: any, esperado: any, msg: string?)
    if atual ~= esperado then
        error(string.format("%s | esperado=%s, atual=%s", msg or "assertEqual falhou", tostring(esperado), tostring(atual)), 2)
    end
end

local function assertTrue(cond: boolean, msg: string?)
    if not cond then
        error(msg or "assertTrue falhou", 2)
    end
end

local function criarCtxStub()
    local j1 = { Name = "P1", UserId = 101 }
    local j2 = { Name = "P2", UserId = 102 }
    local j3 = { Name = "P3", UserId = 103 }
    local j4 = { Name = "P4", UserId = 104 }

    local ctx: any = {
        Estado = "PLAYING",
        IDPartida = 1,
        Assentos = {
            Cadeira1 = j1,
            Cadeira2 = j2,
            Cadeira3 = j3,
            Cadeira4 = j4,
        },
        Placar = { TeamA = 0, TeamB = 0 },
        Finalizacoes = {},
        TrucoAceitos = {},
        TrucoCorreuLogs = {},
    }

    ctx.VerificarBot = function(_jog)
        return true -- Evita disparo real de RemoteEvent:FireClient durante testes unitários
    end

    function ctx:EBot(_jog)
        return false
    end

    function ctx:ObterEquipe(jog)
        if jog == j1 or jog == j3 then return "A" end
        if jog == j2 or jog == j4 then return "B" end
        return nil
    end

    function ctx:ObterParceiro(jog)
        if jog == j1 then return j3 end
        if jog == j3 then return j1 end
        if jog == j2 then return j4 end
        if jog == j4 then return j2 end
        return nil
    end

    function ctx:ObterJogadorPorCadeira(nome)
        return self.Assentos[nome]
    end

    function ctx:ObterHumanos()
        return {} -- Evita FireClient nos testes isolados
    end

    function ctx:ObterNomesEquipe(eq)
        return eq == "A" and "P1 e P3" or "P2 e P4"
    end

    function ctx:FinalizarMao(venc, valor)
        self.Estado = "SCORING"
        table.insert(self.Finalizacoes, { vencedor = venc, valor = valor })
    end

    function ctx:OnValorAtualizado(v)
        self.RoundManager.ValorRodada = v
    end

    function ctx:OnObterValorRodada()
        return self.RoundManager.ValorRodada
    end

    function ctx:OnTrucoAceito(valor, equipePediu)
        self.RoundManager.ValorRodada = valor
        table.insert(self.TrucoAceitos, { valor = valor, equipe = equipePediu })
    end

    function ctx:OnTrucoCorreu(venc, valorAnterior)
        table.insert(self.TrucoCorreuLogs, { vencedor = venc, valor = valorAnterior })
        self:FinalizarMao(venc, valorAnterior)
    end

    ctx.TrucoHandler = TrucoHandler.novo(ctx)
    ctx.RoundManager = RoundManager.novo(ctx)

    return ctx, j1, j2, j3, j4
end

function TrucoUnitTests.ExecutarTodos()
    local resultados = {
        passados = 0,
        falhos = 0,
        detalhes = {},
    }

    local function rodarTeste(nome: string, fn: () -> ())
        local ok, err = pcall(fn)
        if ok then
            resultados.passados += 1
        else
            resultados.falhos += 1
            table.insert(resultados.detalhes, string.format("FALHA [%s]: %s", nome, tostring(err)))
        end
    end

    -- 1. RuleManager
    rodarTeste("RuleManager_OrdemEManilhas", function()
        assertEqual(RuleManager.CalcularForcaCarta({ Strength = 10, ManilhaStrength = 0, IsHidden = false }), 10)
        assertEqual(RuleManager.CalcularForcaCarta({ Strength = 1, ManilhaStrength = 4, IsHidden = false }), 104)
        assertEqual(RuleManager.CalcularForcaCarta({ Strength = 10, ManilhaStrength = 4, IsHidden = true }), 0)

        local zap = { Player = "P1", Team = "A", Strength = 1, ManilhaStrength = 4, IsHidden = false }
        local copas = { Player = "P2", Team = "B", Strength = 1, ManilhaStrength = 3, IsHidden = false }
        local espadas = { Player = "P3", Team = "A", Strength = 1, ManilhaStrength = 2, IsHidden = false }
        local ouros = { Player = "P4", Team = "B", Strength = 1, ManilhaStrength = 1, IsHidden = false }
        assertEqual(RuleManager.ObterVencedorRodada({ ouros, espadas, copas, zap }), "P1")
    end)

    rodarTeste("RuleManager_EmpatesCangaEParceiros", function()
        local c1 = { Player = "P1", Team = "A", Strength = 10, ManilhaStrength = 0, IsHidden = false }
        local c2 = { Player = "P2", Team = "B", Strength = 10, ManilhaStrength = 0, IsHidden = false }
        local c3 = { Player = "P3", Team = "A", Strength = 2, ManilhaStrength = 0, IsHidden = false }
        local c4 = { Player = "P4", Team = "B", Strength = 3, ManilhaStrength = 0, IsHidden = false }
        assertEqual(RuleManager.ObterVencedorRodada({ c1, c2, c3, c4 }), "DRAW", "Empate adversário deve retornar DRAW")

        -- Empate entre parceiros da mesma equipe NÃO é canga
        local p1 = { Player = "P1", Team = "A", Strength = 9, ManilhaStrength = 0, IsHidden = false }
        local p3 = { Player = "P3", Team = "A", Strength = 9, ManilhaStrength = 0, IsHidden = false }
        local p2 = { Player = "P2", Team = "B", Strength = 5, ManilhaStrength = 0, IsHidden = false }
        local p4 = { Player = "P4", Team = "B", Strength = 4, ManilhaStrength = 0, IsHidden = false }
        assertEqual(RuleManager.ObterVencedorRodada({ p1, p2, p3, p4 }), "P1", "Empate entre parceiros deve manter primeiro parceiro")

        -- 4 cartas cobertas = DRAW
        local h1 = { Player = "P1", Team = "A", Strength = 10, ManilhaStrength = 4, IsHidden = true }
        local h2 = { Player = "P2", Team = "B", Strength = 10, ManilhaStrength = 3, IsHidden = true }
        assertEqual(RuleManager.ObterVencedorRodada({ h1, h2 }), "DRAW", "Todas cobertas deve dar DRAW")
    end)

    -- 2. DeckManager
    rodarTeste("DeckManager_40Cartas_Wrap3Para4_ECortesInvalidos", function()
        local baralho = DeckManager.CriarBaralho()
        assertEqual(#baralho, 40, "Baralho limpo deve ter 40 cartas")

        local vistos = {}
        for _, c in ipairs(baralho) do
            assertTrue(c.Value ~= "8" and c.Value ~= "9" and c.Value ~= "10", "Sem 8/9/10")
            assertTrue(not vistos[c.idUnico], "Carta duplicada: " .. c.idUnico)
            vistos[c.idUnico] = true
        end

        -- Vira = 3 -> Manilha = 4
        DeckManager.DefinirManilhas(baralho, { Value = "3", Suit = "Ouros" })
        local qtdManilhas = 0
        for _, c in ipairs(baralho) do
            if c.Value == "4" then
                assertTrue(c.ManilhaStrength > 0, "4 deve ser manilha quando Vira = 3")
                qtdManilhas += 1
            else
                assertEqual(c.ManilhaStrength, 0, "Carta não-4 não pode ser manilha")
            end
        end
        assertEqual(qtdManilhas, 4, "Exatamente 4 manilhas")

        -- Cortar com payloads inválidos não deve quebrar nem alterar contagem
        DeckManager.Cortar(baralho, 0)
        DeckManager.Cortar(baralho, 99)
        DeckManager.Cortar(baralho, 0/0)
        DeckManager.Cortar(baralho, "abc" :: any)
        DeckManager.Cortar(baralho, nil :: any)
        assertEqual(#baralho, 40, "Baralho deve continuar com 40 cartas após cortes inválidos")
    end)

    -- 3. RoundManager matriz completa Canga (P0-1)
    rodarTeste("RoundManager_MatrizCompletaCangaRN20", function()
        local casos = {
            { seq = { "A", "A" }, esperado = "A" },
            { seq = { "B", "B" }, esperado = "B" },
            { seq = { "A", "B", "A" }, esperado = "A" },
            { seq = { "B", "A", "B" }, esperado = "B" },
            { seq = { "A", "DRAW" }, esperado = "A" },
            { seq = { "B", "DRAW" }, esperado = "B" },
            { seq = { "DRAW", "A" }, esperado = "A" },
            { seq = { "DRAW", "B" }, esperado = "B" },
            { seq = { "DRAW", "DRAW", "A" }, esperado = "A" },
            { seq = { "DRAW", "DRAW", "B" }, esperado = "B" },
            { seq = { "DRAW", "DRAW", "DRAW" }, esperado = "DRAW" },
            { seq = { "A", "B", "DRAW" }, esperado = "A" },
            { seq = { "B", "A", "DRAW" }, esperado = "B" },
        }

        for _, caso in ipairs(casos) do
            local ctx, j1, j2, j3, j4 = criarCtxStub()
            local rm = ctx.RoundManager
            rm:limparParaNovaRodada(1)
            ctx.Estado = "PLAYING"

            for idxQueda, vencedorEsperadoQueda in ipairs(caso.seq) do
                if vencedorEsperadoQueda == "A" then
                    rm.CartasNaMesa = {
                        { Player = j1, Team = "A", Strength = 10, ManilhaStrength = 0, IsHidden = false },
                        { Player = j2, Team = "B", Strength = 1, ManilhaStrength = 0, IsHidden = false },
                        { Player = j3, Team = "A", Strength = 2, ManilhaStrength = 0, IsHidden = false },
                        { Player = j4, Team = "B", Strength = 3, ManilhaStrength = 0, IsHidden = false },
                    }
                elseif vencedorEsperadoQueda == "B" then
                    rm.CartasNaMesa = {
                        { Player = j1, Team = "A", Strength = 1, ManilhaStrength = 0, IsHidden = false },
                        { Player = j2, Team = "B", Strength = 10, ManilhaStrength = 0, IsHidden = false },
                        { Player = j3, Team = "A", Strength = 2, ManilhaStrength = 0, IsHidden = false },
                        { Player = j4, Team = "B", Strength = 3, ManilhaStrength = 0, IsHidden = false },
                    }
                else
                    rm.CartasNaMesa = {
                        { Player = j1, Team = "A", Strength = 10, ManilhaStrength = 0, IsHidden = false },
                        { Player = j2, Team = "B", Strength = 10, ManilhaStrength = 0, IsHidden = false },
                        { Player = j3, Team = "A", Strength = 2, ManilhaStrength = 0, IsHidden = false },
                        { Player = j4, Team = "B", Strength = 3, ManilhaStrength = 0, IsHidden = false },
                    }
                end

                rm:AvaliarQueda()
                if idxQueda < #caso.seq then
                    assertEqual(#ctx.Finalizacoes, 0, "Não deveria finalizar antes da queda " .. idxQueda)
                end
            end

            assertEqual(#ctx.Finalizacoes, 1, "Deveria finalizar exatamente 1 vez para seq: " .. table.concat(caso.seq, ","))
            assertEqual(ctx.Finalizacoes[1].vencedor, caso.esperado, "Vencedor errado para seq: " .. table.concat(caso.seq, ","))
        end
    end)

    -- 4. RoundManager Anti-Cheat e Mão de Onze (P0-4, P0-5)
    rodarTeste("RoundManager_AntiCheat_CutAction_E_MaoDeOnze", function()
        local ctx, j1, j2 = criarCtxStub()
        local rm = ctx.RoundManager
        rm:limparParaNovaRodada(1)
        rm.BaralhoAtual = DeckManager.CriarBaralho()
        ctx.Estado = "CUTTING"
        rm.IndexDistribuidor = 1 -- Corte = Cadeira2 (j2)

        -- CutAction inválido não pode marcar CorteFoiRealizado
        rm:CortarBaralho(j2, nil :: any)
        assertEqual(rm.CorteFoiRealizado, false, "nil não pode marcar CorteFoiRealizado")
        rm:CortarBaralho(j2, 0/0)
        assertEqual(rm.CorteFoiRealizado, false, "NaN não pode marcar CorteFoiRealizado")
        rm:CortarBaralho(j2, 99)
        assertEqual(rm.CorteFoiRealizado, false, "99 não pode marcar CorteFoiRealizado")

        -- Escondida com number (1) deve ser normalizada como false (P0-4)
        ctx.Estado = "PLAYING"
        rm.IndexTurnoAtual = 1
        rm.HistoricoQuedas = { "A" } -- 2ª queda (coberta permitida apenas se boolean == true)
        rm.MaosJogadores[j1] = { { idUnico = "3_Paus", Value = "3", Suit = "Paus", Strength = 10, ManilhaStrength = 0 } }
        rm:JogarCarta(j1, "3_Paus", 1 :: any, "Padrao")
        assertEqual(#rm.CartasNaMesa, 1)
        assertEqual(rm.CartasNaMesa[1].IsHidden, false, "escondida=1 não deve ser aceita como true")

        -- Mão de Onze: adversário não pode decidir, e pós-decisão muda Estado sincronamente
        ctx.Estado = "ELEVEN_DECISION"
        rm.EquipeMaoDeOnze = "A"
        rm:DecidirMaoDeOnze(j2, "CORRER")
        assertEqual(ctx.Estado, "ELEVEN_DECISION", "Adversário B não pode decidir Mão de Onze da equipe A")
        rm:DecidirMaoDeOnze(j1, "CORRER")
        assertEqual(ctx.Estado, "SCORING", "Decidir CORRER deve sair de ELEVEN_DECISION sincronamente")
    end)

    -- 5. TrucoHandler (P0-3)
    rodarTeste("TrucoHandler_BloqueiosEstadoTurnoE12", function()
        local ctx, j1, j2, j3, j4 = criarCtxStub()
        local th = ctx.TrucoHandler

        -- Não pode pedir Truco em WAITING (bloqueia farm solo)
        ctx.Estado = "WAITING"
        assertEqual(th:ProcessarRequest(j1), false, "Não deve permitir Truco em WAITING")

        -- Não pode pedir fora de turno
        ctx.Estado = "PLAYING"
        ctx.RoundManager.IndexTurnoAtual = 1 -- vez de j1
        assertEqual(th:ProcessarRequest(j2), false, "j2 fora do turno não pode pedir Truco")

        -- Pedido válido de j1
        assertEqual(th:ProcessarRequest(j1), true, "j1 no turno deve conseguir pedir Truco")
        assertEqual(th.Estado.ValorPendente, 3)

        -- SubAcao inválida ignorada
        th:ProcessarResponse(j2, { bad = true } :: any)
        assertEqual(th.Estado.AguardandoResposta, true, "subAcao inválida deve ser ignorada")

        -- Escalada até 12 e bloqueio de Aumentar no 12
        th:ProcessarResponse(j2, "Aumentar")
        th:ProcessarResponse(j4, "Aumentar") -- Vira 6
        assertEqual(th.Estado.ValorPendente, 6)

        th:ProcessarResponse(j1, "Aumentar")
        th:ProcessarResponse(j3, "Aumentar") -- Vira 9
        assertEqual(th.Estado.ValorPendente, 9)

        th:ProcessarResponse(j2, "Aumentar")
        th:ProcessarResponse(j4, "Aumentar") -- Vira 12
        assertEqual(th.Estado.ValorPendente, 12)

        -- Tentativa de Aumentar no 12 não pode criar loop 12 -> 12
        th:ProcessarResponse(j1, "Aumentar")
        th:ProcessarResponse(j3, "Aumentar")
        assertEqual(th.Estado.EquipePediu, "B", "Não deve inverter equipe ao tentar aumentar no 12")
        assertEqual(th.Estado.ValorPendente, 12)
    end)

    -- 6. DataManager Retrocompatibilidade & Idempotência (P0-8 + Requisito do usuário)
    rodarTeste("DataManager_PreservacaoLegadoEIdempotencia", function()
        local legadoV0 = {
            Pontos = 420,
            Vitorias = 15,
            Derrotas = 7,
            PartidasJogadas = 22,
            RobuxGasto = 40,
            SkinsCompradas = { "Padrao", "Rosa" },
            SkinEquipada = "Rosa",
            CampoExtraLegado = "preservar_sempre",
        }
        local sessaoAtual = {
            Pontos = 470,
            Vitorias = 16,
            Derrotas = 7,
            PartidasJogadas = 23,
            RobuxGasto = 40,
            SkinsCompradas = { "Padrao", "Nacional" },
            SkinEquipada = "Nacional",
            TutorialVisto = true,
        }

        local mesclado = DataManager._MesclarDocumento(legadoV0, sessaoAtual, {
            DeltaPontos = 500,
            DeltaRobux = 40,
            NovoPurchaseId = "purchase_abc_123",
        })

        assertEqual(mesclado.Pontos, 970, "Pontos somados corretamente")
        assertEqual(mesclado.Vitorias, 16)
        assertEqual(mesclado.RobuxGasto, 80)
        assertEqual(mesclado.CampoExtraLegado, "preservar_sempre", "Campos extras preservados")
        assertTrue(table.find(mesclado.SkinsCompradas, "Rosa") ~= nil, "Skin Rosa antiga preservada via união")
        assertTrue(table.find(mesclado.SkinsCompradas, "Nacional") ~= nil, "Skin Nacional preservada via união")
        assertEqual(mesclado.SkinEquipada, "Nacional")
        assertTrue(table.find(mesclado.RecibosProcessados, "purchase_abc_123") ~= nil, "PurchaseId gravado")
        assertTrue(mesclado.DataVersion >= 1)
    end)

    -- 7. TokenBucket & Contratos
    rodarTeste("TokenBucket_E_ContratosEconomyCardSettings", function()
        local tabelaCooldown = {}
        local ok1 = TokenBucket.VerificarCooldown(tabelaCooldown, 999, 60)
        local ok2, rem = TokenBucket.VerificarCooldown(tabelaCooldown, 999, 60)
        assertEqual(ok1, true)
        assertEqual(ok2, false)
        assertTrue(rem > 0)

        for _, skin in ipairs(EconomyConfig.Skins) do
            assertTrue(CardSettings.Skins[skin.Id] ~= nil, "Skin faltando em CardSettings: " .. tostring(skin.Id))
        end
        assertEqual(EconomyConfig.PrecosSkins[EconomyConfig.SkinPadraoId], 0, "Skin padrão deve custar 0")
    end)

    -- 8. BotBrain: jogada tática (sem fogo amigo + menor carta vencedora)
    rodarTeste("BotBrain_EscolherJogada_ParceiroVencendoECartaMinima", function()
        local mao = {
            { idUnico = "4_Ouros", Value = "4", Suit = "Ouros", Strength = 1, ManilhaStrength = 0 },
            { idUnico = "A_Paus", Value = "A", Suit = "Paus", Strength = 8, ManilhaStrength = 0 },
            { idUnico = "3_Copas", Value = "3", Suit = "Copas", Strength = 10, ManilhaStrength = 0 },
        }

        -- Parceiro da equipe A já está vencendo limpo com 3 (Strength 10) -> economiza jogando 4_Ouros
        local escolhida1, esconder1 = BotBrain.EscolherJogada({
            Mao = mao,
            CartasNaMesa = {
                { Team = "A", Strength = 10, ManilhaStrength = 0, IsHidden = false },
                { Team = "B", Strength = 5, ManilhaStrength = 0, IsHidden = false },
            },
            EquipeBot = "A",
            NumeroRodada = 1,
            Vira = { Value = "5", Suit = "Copas" },
            Rng = function() return 0.99 end,
        })
        assertEqual(escolhida1.idUnico, "4_Ouros", "Parceiro vencendo com 3 deve fazer bot economizar jogando menor carta")
        assertEqual(esconder1, false)

        -- Adversário B vencendo com Strength 7 (Rei) -> deve escolher A_Paus (Strength 8), não queimar 3_Copas
        local escolhida2 = BotBrain.EscolherJogada({
            Mao = mao,
            CartasNaMesa = {
                { Team = "B", Strength = 7, ManilhaStrength = 0, IsHidden = false },
            },
            EquipeBot = "A",
            NumeroRodada = 1,
            Vira = { Value = "5", Suit = "Copas" },
            Rng = function() return 0.99 end,
        })
        assertEqual(escolhida2.idUnico, "A_Paus", "Bot deve vencer com a menor carta possível que supera a mesa")
    end)

    -- 9. BotBrain: pedido de Truco, resposta (Aumentar/Aceitar/Correr + bloqueio <12) e Mão de Onze
    rodarTeste("BotBrain_TrucoRespostaEMaoDeOnze", function()
        local maoForte = {
            { idUnico = "6_Paus", Value = "6", Suit = "Paus", Strength = 3, ManilhaStrength = 4 },
            { idUnico = "6_Copas", Value = "6", Suit = "Copas", Strength = 3, ManilhaStrength = 3 },
            { idUnico = "3_Ouros", Value = "3", Suit = "Ouros", Strength = 10, ManilhaStrength = 0 },
        }
        local maoFraca = {
            { idUnico = "4_Ouros", Value = "4", Suit = "Ouros", Strength = 1, ManilhaStrength = 0 },
            { idUnico = "5_Espadas", Value = "5", Suit = "Espadas", Strength = 2, ManilhaStrength = 0 },
            { idUnico = "7_Ouros", Value = "7", Suit = "Ouros", Strength = 4, ManilhaStrength = 0 },
        }

        assertEqual(BotBrain.DecidirPedirTruco({
            Mao = maoForte, ValorMao = 1, Vira = { Value = "5", Suit = "Copas" }, Rng = function() return 0.1 end,
        }), true, "Mão com 2 manilhas deve pedir Truco")

        assertEqual(BotBrain.DecidirPedirTruco({
            Mao = maoForte, ValorMao = 12, Vira = { Value = "5", Suit = "Copas" }, Rng = function() return 0.1 end,
        }), false, "Nunca deve pedir Truco quando ValorMao == 12")

        assertEqual(BotBrain.DecidirRespostaTruco({
            Mao = maoForte, ValorProposto = 3, EquipeBot = "A", Vira = { Value = "5", Suit = "Copas" }, Rng = function() return 0.1 end,
        }), "Aumentar", "Mão monstruosa deve poder Aumentar no 3")

        assertEqual(BotBrain.DecidirRespostaTruco({
            Mao = maoForte, ValorProposto = 12, EquipeBot = "A", Vira = { Value = "5", Suit = "Copas" }, Rng = function() return 0.1 end,
        }), "Aceitar", "No valor 12 nunca pode retornar Aumentar")

        assertEqual(BotBrain.DecidirRespostaTruco({
            Mao = maoFraca, ValorProposto = 6, EquipeBot = "A", Vira = { Value = "5", Suit = "Copas" }, Rng = function() return 0.9 end,
        }), "Correr", "Mão fraca contra Seis deve correr")

        assertEqual(BotBrain.DecidirMaoDeOnze(maoForte, maoFraca, { Value = "5", Suit = "Copas" }, { MinManilhaStrengthMaoDeOnze = 3 }), "JOGAR")
        assertEqual(BotBrain.DecidirMaoDeOnze(maoFraca, maoFraca, { Value = "5", Suit = "Copas" }, { MinManilhaStrengthMaoDeOnze = 3 }), "CORRER")
    end)

    -- 10. DataManager Audio Prefs e SessionLock
    rodarTeste("DataManager_AudioPrefsESessionLock", function()
        local oldDoc = {
            Pontos = 100,
            Audio = { BGM = 0.25, SFX = 0.8, Mutado = false },
            TutorialVisto = true,
        }
        local locDoc = {
            Pontos = 120,
            Audio = { BGM = 2.5, SFX = -1, Mutado = true },
        }

        local locked = DataManager._MesclarDocumento(oldDoc, locDoc, { ManterSessionLock = true })
        assertEqual(locked.Audio.BGM, 1, "BGM deve sofrer clamp [0,1]")
        assertEqual(locked.Audio.SFX, 0, "SFX deve sofrer clamp [0,1]")
        assertEqual(locked.Audio.Mutado, true)
        assertEqual(locked.TutorialVisto, true)
        assertTrue(type(locked._SessionLock) == "table" and type(locked._SessionLock.UpdatedAt) == "number", "ManterSessionLock deve gravar _SessionLock")

        local unlocked = DataManager._MesclarDocumento(locked, locDoc, { LiberarSessionLock = true })
        assertEqual(unlocked._SessionLock, nil, "LiberarSessionLock deve limpar _SessionLock")
    end)

    -- 11. P3 DataManager Campos Aditivos + Preservação de Legado
    rodarTeste("DataManager_PreservacaoLegadoEP3Aditivo", function()
        local legadoV0 = {
            Pontos = 300,
            Vitorias = 9,
            Derrotas = 4,
            PartidasJogadas = 13,
            SkinsCompradas = { "Padrao" },
            SkinEquipada = "Padrao",
            TutorialVisto = true,
        }
        local mesclado = DataManager._MesclarDocumento(legadoV0, {
            Pontos = 350,
            SequenciaLogin = 3,
            UltimoDiaLoginUTC = "2026-12-08",
            SequenciaVitorias = 2,
            MelhorSequenciaVitorias = 4,
            TutorialRecompensado = true,
            MissoesDiaUTC = "2026-12-08",
            MissoesDiarias = ProgressionManager._CriarMissoesDoDia(),
        }, {})

        assertEqual(mesclado.Pontos, 350)
        assertEqual(mesclado.Vitorias, 9)
        assertEqual(mesclado.SequenciaLogin, 3)
        assertEqual(mesclado.UltimoDiaLoginUTC, "2026-12-08")
        assertEqual(mesclado.MelhorSequenciaVitorias, 4)
        assertEqual(mesclado.TutorialRecompensado, true)
        assertEqual(#mesclado.MissoesDiarias, 3)

        -- Jogador antigo que já concluiu tutorial antes de P3 não pode ganhar +60 novamente
        local legadoSemFlag = DataManager._MesclarDocumento({
            Pontos = 200,
            TutorialVisto = true,
        }, nil, { UsarOldComoBase = true })
        assertEqual(legadoSemFlag.TutorialRecompensado, true, "Legado com TutorialVisto=true deve bloquear nova recompensa de tutorial")

        -- Jogador novo que ainda não viu tutorial pode ganhar +60
        local novoJogador = DataManager._MesclarDocumento({
            Pontos = 0,
            TutorialVisto = false,
        }, nil, { UsarOldComoBase = true })
        assertEqual(novoJogador.TutorialRecompensado, false, "Jogador sem tutorial visto deve poder receber +60 na primeira conclusão")
    end)

    -- 12. ProgressionManager Login Diário e Missões
    rodarTeste("ProgressionManager_LoginDiarioEMissoes", function()
        local ganha1, seq1, rec1, dia1 = ProgressionManager._CalcularEstadoLoginDiario("", 0, "2026-12-07")
        assertEqual(ganha1, true)
        assertEqual(seq1, 1)
        assertEqual(rec1, 15)
        assertEqual(dia1, "2026-12-07")

        -- Mesmo dia não recompensa duplicado
        local ganhaMesmo, seqMesmo, recMesmo = ProgressionManager._CalcularEstadoLoginDiario("2026-12-07", 1, "2026-12-07")
        assertEqual(ganhaMesmo, false)
        assertEqual(seqMesmo, 1)
        assertEqual(recMesmo, 0)

        -- Dia seguinte incrementa sequência
        local ganha2, seq2, rec2 = ProgressionManager._CalcularEstadoLoginDiario("2026-12-07", 1, "2026-12-08")
        assertEqual(ganha2, true)
        assertEqual(seq2, 2)
        assertEqual(rec2, 20)

        -- Missões diárias avançam e concedem recompensa uma única vez
        local missoes = ProgressionManager._CriarMissoesDoDia()
        local pts1 = ProgressionManager._AvancarMissoes(missoes, "PARTIDA", 1)
        assertEqual(pts1, 25, "Completar jogar_1 deve conceder +25")
        local ptsRep = ProgressionManager._AvancarMissoes(missoes, "PARTIDA", 1)
        assertEqual(ptsRep, 0, "Missão concluída não deve pagar duas vezes")
    end)

    -- 13. Configs congeladas (table.freeze) e Skin Praca
    rodarTeste("ConfigFreeze_ESkinPraca", function()
        assertTrue(CardSettings.Skins["Praca"] ~= nil, "Skin Praca deve existir em CardSettings")
        assertEqual(EconomyConfig.PrecosSkins["Praca"], 80, "Skin Praca deve custar 80 Pontos")
        assertTrue(table.isfrozen(EconomyConfig), "EconomyConfig deve estar congelado em runtime")
        assertTrue(table.isfrozen(CardSettings.Skins), "CardSettings.Skins deve estar congelado em runtime")
    end)

    return resultados
end

return TrucoUnitTests
