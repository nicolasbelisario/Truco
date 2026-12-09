import sys

path = r'c:\Users\Pichau\Documents\RobloxStudio\Truco\src\server\Classes\Match.luau'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

target1 = """    if #avatares > 0 then
        for i, bot in ipairs(bots) do
            if avatares[i] then
                local assentoBot = self.Modelo:FindFirstChild("Cadeiras"):FindFirstChild(bot.NomeAssento)
                if assentoBot then
                    local botVisual = assentoBot:FindFirstChild(bot.Nome)
                    if botVisual and botVisual:FindFirstChild("Humanoid") then
                        pcall(function()
                            botVisual.Humanoid:ApplyDescription(avatares[i])
                        end)
                    end
                end
            end
        end
    end"""

replacement1 = """    if #avatares > 0 then
        for i, bot in ipairs(bots) do
            if avatares[i] then
                local assentoBot = self.Modelo:FindFirstChild("Cadeiras"):FindFirstChild(bot.NomeAssento)
                if assentoBot then
                    local botVisual = assentoBot:FindFirstChild(bot.Nome)
                    if botVisual and botVisual:FindFirstChild("Humanoid") then
                        pcall(function()
                            botVisual.Humanoid:ApplyDescription(avatares[i])
                        end)
                        local banco = assentoBot:FindFirstChildWhichIsA("Seat")
                        if banco then
                            task.defer(function()
                                self:SentarBotNoBanco(botVisual, banco)
                            end)
                        end
                    end
                end
            end
        end
    end"""

target2 = """function Partida:GerarBotVisual(nomeAssento, nomeExibicao)
    local modeloAssento = self.Modelo:WaitForChild("Cadeiras"):FindFirstChild(nomeAssento)
    if not modeloAssento then return end
    
    local banco = modeloAssento:FindFirstChildWhichIsA("Seat") or modeloAssento
    local botVisual = BotDummyTemplate:Clone()
    botVisual.Name = nomeExibicao 
    
    local humanoide = botVisual:FindFirstChild("Humanoid")
    if humanoide then
        humanoide.PlatformStand = false 
        humanoide.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer 
        humanoide.DisplayName = nomeExibicao
    end
    
    botVisual.Parent = modeloAssento 
    if banco and humanoide then
        botVisual:SetPrimaryPartCFrame(banco.CFrame + Vector3.new(0, 2, 0))
        banco:Sit(humanoide)
        task.delay(0.2, function()
            for _, parte in ipairs(botVisual:GetDescendants()) do
                if parte:IsA("BasePart") then parte.Anchored = true; parte.CanCollide = false end
            end
        end)
    end
end"""

replacement2 = """--[[
    Senta e anima o avatar 3D do Bot no banco correspondente com a pose de sentar correta.
]]
function Partida:SentarBotNoBanco(botVisual, banco)
    local humanoide = botVisual:FindFirstChild("Humanoid")
    local hrp = botVisual:FindFirstChild("HumanoidRootPart")
    if not (banco and humanoide and hrp) then return end

    -- 1. Garante que os membros NÃO fiquem ancorados para que a animação possa dobrar os joelhos e quadris,
    -- e desativa colisão dos membros para não conflitar com a geometria da cadeira/mesa.
    for _, parte in ipairs(botVisual:GetDescendants()) do
        if parte:IsA("BasePart") then
            parte.Anchored = false
            parte.CanCollide = false
        end
    end

    -- 2. Posiciona na altura do banco virado para a frente da cadeira
    botVisual:PivotTo(banco.CFrame + Vector3.new(0, 0.5, 0))

    -- 3. Senta no banco
    banco:Sit(humanoide)
    humanoide.Sit = true

    -- 4. Toca a animação oficial de Sentar R15 (SitAnim)
    local animator = humanoide:FindFirstChildWhichIsA("Animator") or Instance.new("Animator", humanoide)
    local anim = Instance.new("Animation")
    anim.AnimationId = "http://www.roblox.com/asset/?id=2506281703"
    local track = animator:LoadAnimation(anim)
    track.Priority = Enum.AnimationPriority.Action
    track.Looped = true
    track:Play()

    -- 5. Trava o HumanoidRootPart após o encaixe da física para evitar empurrões ou quedas acidentais
    task.delay(0.25, function()
        if hrp and hrp.Parent then
            hrp.Anchored = true
        end
    end)
end

function Partida:GerarBotVisual(nomeAssento, nomeExibicao)
    local modeloAssento = self.Modelo:WaitForChild("Cadeiras"):FindFirstChild(nomeAssento)
    if not modeloAssento then return end
    
    local banco = modeloAssento:FindFirstChildWhichIsA("Seat") or modeloAssento
    local botVisual = BotDummyTemplate:Clone()
    botVisual.Name = nomeExibicao 
    
    local humanoide = botVisual:FindFirstChild("Humanoid")
    if humanoide then
        humanoide.PlatformStand = false 
        humanoide.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer 
        humanoide.DisplayName = nomeExibicao
    end
    
    botVisual.Parent = modeloAssento 
    if banco and humanoide then
        self:SentarBotNoBanco(botVisual, banco)
    end
end"""

text = text.replace('\r\n', '\n')
target1 = target1.replace('\r\n', '\n')
target2 = target2.replace('\r\n', '\n')

assert target1 in text, "target1 not found"
assert target2 in text, "target2 not found"

text = text.replace(target1, replacement1).replace(target2, replacement2)

with open(path, 'w', encoding='utf-8') as f:
    f.write(text)

print("SUCCESSFULLY APPLIED FIX TO MATCH.LUAU!")
