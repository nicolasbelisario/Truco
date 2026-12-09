--!strict
--[[
    LobbyNPCManager.luau
    Gerencia animações R15 e otimização de Humanoid (EvaluateStateMachine = false)
    dos NPCs decorativos da Praça Paulista (Nick0369me e copinhodecocacola) via Rojo.
]]

local LobbyNPCManager = {}

local ESTADOS_DESATIVAR = {
    Enum.HumanoidStateType.Climbing,
    Enum.HumanoidStateType.Swimming,
    Enum.HumanoidStateType.FallingDown,
    Enum.HumanoidStateType.Ragdoll,
    Enum.HumanoidStateType.GettingUp,
    Enum.HumanoidStateType.Running,
    Enum.HumanoidStateType.Jumping,
    Enum.HumanoidStateType.Freefall,
    Enum.HumanoidStateType.Flying,
    Enum.HumanoidStateType.StrafingNoPhysics,
}

local function otimizarNPC(modelo: Model, animId: string?, prioridade: Enum.AnimationPriority?)
    local humanoide = modelo:FindFirstChildOfClass("Humanoid")
    if not humanoide then return end

    modelo.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
    for _, desc in ipairs(modelo:GetDescendants()) do
        if desc:IsA("BaseScript") then
            desc:Destroy()
        elseif desc:IsA("BasePart") then
            desc.CanTouch = false
            desc.CanQuery = false
        end
    end

    for _, st in ipairs(ESTADOS_DESATIVAR) do
        pcall(function()
            humanoide:SetStateEnabled(st, false)
        end)
    end
    pcall(function()
        humanoide.EvaluateStateMachine = false
    end)

    if animId and animId ~= "" then
        local animator = humanoide:FindFirstChildOfClass("Animator")
        if not animator then
            animator = Instance.new("Animator")
            animator.Parent = humanoide
        end

        local anim = modelo:FindFirstChild("LobbyIdleAnim") :: Animation?
        if not anim or not anim:IsA("Animation") then
            local novo = Instance.new("Animation")
            novo.Name = "LobbyIdleAnim"
            novo.AnimationId = animId
            novo.Parent = modelo
            anim = novo
        end

        for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
            t:Stop(0)
            t:Destroy()
        end

        local ok, track = pcall(function()
            return animator:LoadAnimation(anim :: Animation)
        end)
        if ok and track then
            track.Priority = prioridade or Enum.AnimationPriority.Idle
            track.Looped = true
            track:Play()
        end
    end
end

function LobbyNPCManager.Inicializar()
    task.spawn(function()
        local nickPedestal = workspace:FindFirstChild("NickPedestal")
        local npcNick = nickPedestal and nickPedestal:FindFirstChild("Nick0369me")
        if npcNick and npcNick:IsA("Model") then
            local animLegado = npcNick:FindFirstChild("Animation")
            local animId = "rbxassetid://507766388"
            if animLegado and animLegado:IsA("Animation") and animLegado.AnimationId ~= "" then
                animId = animLegado.AnimationId
            elseif animLegado then
                local subAnim = animLegado:FindFirstChildWhichIsA("Animation")
                if subAnim and subAnim.AnimationId ~= "" then
                    animId = subAnim.AnimationId
                end
            end
            otimizarNPC(npcNick, animId, Enum.AnimationPriority.Idle)
        end

        local pastaTutorial = workspace:FindFirstChild("Tutorial")
        local guia = pastaTutorial and pastaTutorial:FindFirstChild("copinhodecocacola")
        if guia and guia:IsA("Model") then
            otimizarNPC(guia, "rbxassetid://507766388", Enum.AnimationPriority.Idle)
        end
    end)
end

return LobbyNPCManager
