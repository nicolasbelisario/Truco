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
                            self:SentarBotNoBanco(botVisual, banco)
                        end
                    end
                end
            end
        end
    end"""

target2 = """--[[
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
end"""

replacement2 = """--[[
    Senta e anima o avatar 3D do Bot no banco correspondente com a pose de sentar correta.
    Garante que o bot fique fixado na cadeira, com animação ativa e sem colidir com acessórios/cenário.
]]
function Partida:SentarBotNoBanco(botVisual, banco)
    local humanoide = botVisual:FindFirstChild("Humanoid")
    local hrp = botVisual:FindFirstChild("HumanoidRootPart")
    if not (banco and humanoide and hrp) then return end

    -- 1. Remove qualquer SeatWeld ou Weld antigo para evitar acúmulo de transformações
    for _, filho in ipairs(banco:GetChildren()) do
        if filho.Name == "SeatWeld" or filho:IsA("WeldConstraint") then
            filho:Destroy()
        end
    end

    -- 2. Desativa colisão e massa de todas as partes e acessórios (impede que chapéus/halos empurrem o bot pro ar)
    for _, parte in ipairs(botVisual:GetDescendants()) do
        if parte:IsA("BasePart") then
            parte.Anchored = false
            parte.CanCollide = false
            parte.Massless = true
        end
    end

    -- 3. Posiciona o HumanoidRootPart exatamente onde ele deve sentar (0.65 studs acima da superfície da cadeira)
    local alturaSuperficie = banco.Size.Y / 2
    local offsetSentado = 0.65
    local seatTopCFrame = banco.CFrame * CFrame.new(0, alturaSuperficie, 0)
    local hrpCFrameAlvo = seatTopCFrame * CFrame.new(0, offsetSentado, 0)
    
    botVisual:PivotTo(hrpCFrameAlvo)

    -- 4. Cria a fixação rígida (Weld) direta entre o banco e o HumanoidRootPart
    local weld = Instance.new("Weld")
    weld.Name = "SeatWeld"
    weld.Part0 = banco
    weld.Part1 = hrp
    weld.C0 = CFrame.new(0, alturaSuperficie, 0)
    weld.C1 = CFrame.new(0, -offsetSentado, 0)
    weld.Parent = banco

    -- 5. Atualiza o estado do Humanoid
    humanoide.Sit = true
    humanoide:ChangeState(Enum.HumanoidStateType.Seated)

    -- 6. Toca a animação oficial de Sentar R15 (SitAnim)
    local animator = humanoide:FindFirstChildWhichIsA("Animator") or Instance.new("Animator", humanoide)
    local anim = Instance.new("Animation")
    anim.AnimationId = "http://www.roblox.com/asset/?id=2506281703"
    local track = animator:LoadAnimation(anim)
    track.Priority = Enum.AnimationPriority.Action4
    track.Looped = true
    track:Play()
end"""

text = text.replace('\r\n', '\n')
target1 = target1.replace('\r\n', '\n')
target2 = target2.replace('\r\n', '\n')

assert target1 in text, "target1 not found"
assert target2 in text, "target2 not found"

text = text.replace(target1, replacement1).replace(target2, replacement2)

with open(path, 'w', encoding='utf-8') as f:
    f.write(text)

print("SUCCESSFULLY APPLIED SITTING FIX V2!")
