local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CardSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CardSettings"))
local UITheme = require(script.Parent:WaitForChild("UITheme"))

local TableUI = {}

local C = UITheme.Colors
local F = UITheme.Fonts

local centroMesa
local modoLateral = false
local gradeVisivel = true
local valorViraAtual = nil
local cartasQueda2D = {}
local connViewport = nil

local COR_EMPATE = Color3.fromRGB(255, 148, 42)

local function calcularForcaCarta2D(valor, naipe, escondida)
    if escondida == true or not valor then
        return 0
    end
    local valorManilha = valorViraAtual and CardSettings.ObterValorManilha(valorViraAtual) or nil
    if valorManilha and valor == valorManilha then
        local infoM = CardSettings.ManilhaInfoPorNaipe[naipe]
        return 100 + ((infoM and infoM.Ordem) or 1)
    end
    local col = CardSettings.Column[valor]
    if col ~= nil then
        return col + 1
    end
    return 0
end

local function atualizarDestaqueVencedor2D()
    local maiorForca = 0
    local equipeMaior = nil
    local empatado = false
    local vencedoras = {}

    for _, item in ipairs(cartasQueda2D) do
        local f = item.forca or 0
        if f > maiorForca then
            maiorForca = f
            equipeMaior = item.equipe
            empatado = false
            table.clear(vencedoras)
            table.insert(vencedoras, item)
        elseif f == maiorForca and f > 0 then
            local mesmoTime = (item.equipe ~= nil and equipeMaior ~= nil and item.equipe == equipeMaior)
            if not mesmoTime then
                empatado = true
                equipeMaior = nil
                table.insert(vencedoras, item)
            end
        end
    end

    for _, item in ipairs(cartasQueda2D) do
        local ehVencedora = (maiorForca > 0) and (table.find(vencedoras, item) ~= nil)
        if item.borda then
            if ehVencedora then
                item.borda.Color = empatado and COR_EMPATE or C.Gold
                item.borda.Thickness = 3.5
                item.borda.Transparency = 0
            else
                item.borda.Color = C.Border
                item.borda.Thickness = 2
                item.borda.Transparency = 0.15
            end
        end
        if item.badge and item.badgeLbl then
            item.badge.Visible = ehVencedora
            if ehVencedora then
                item.badge.BackgroundColor3 = empatado and COR_EMPATE or C.Gold
                item.badgeLbl.Text = empatado and "EMPATE" or "VENCENDO"
                item.badgeLbl.TextColor3 = empatado and C.White or C.Ink
            end
        end
    end
end

local function calcularDimensoesGrade()
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local ehCompacto = (vp.X < 600 or vp.Y < 500)
    local cellH = ehCompacto and 100 or math.round(math.clamp(vp.Y * 0.203, 100, 224))
    local cellW = ehCompacto and 72 or math.round(cellH * 0.726)
    local latImgH = ehCompacto and 64 or math.round(math.clamp(vp.Y * 0.13, 64, 140))
    local latImgW = ehCompacto and 46 or math.round(latImgH * 0.723)
    local latSlotH = ehCompacto and 84 or (latImgH + 22)
    local latW = ehCompacto and 76 or math.max(110, latImgW + 42)
    return cellW, cellH, latW, latSlotH, latImgW, latImgH, ehCompacto
end

local function atualizarLayoutContainer()
    if not centroMesa then return end

    for _, filho in ipairs(centroMesa:GetChildren()) do
        if filho:IsA("UILayout") then
            filho:Destroy()
        end
    end

    local cellW, cellH, latW, _, _, _, ehCompacto = calcularDimensoesGrade()

    if modoLateral then
        centroMesa.Size = UDim2.new(0, latW, 1, ehCompacto and -170 or -250)
        centroMesa.Position = UDim2.new(1, -12, 0, ehCompacto and 160 or 234)
        centroMesa.AnchorPoint = Vector2.new(1, 0)

        local listaCartas = Instance.new("UIListLayout", centroMesa)
        listaCartas.FillDirection = Enum.FillDirection.Vertical
        listaCartas.HorizontalAlignment = Enum.HorizontalAlignment.Center
        listaCartas.VerticalAlignment = Enum.VerticalAlignment.Top
        listaCartas.SortOrder = Enum.SortOrder.LayoutOrder
        listaCartas.Padding = UDim.new(0, ehCompacto and 4 or 6)
    else
        centroMesa.Size = UDim2.new(0.82, 0, 0.36, 0)
        centroMesa.Position = UDim2.new(0.5, 0, 0.48, 0)
        centroMesa.AnchorPoint = Vector2.new(0.5, 0.5)

        local gradeCartas = Instance.new("UIGridLayout", centroMesa)
        gradeCartas.CellSize = UDim2.new(0, cellW, 0, cellH)
        gradeCartas.CellPadding = UDim2.new(0, ehCompacto and 6 or 10, 0, ehCompacto and 6 or 8)
        gradeCartas.HorizontalAlignment = Enum.HorizontalAlignment.Center
        gradeCartas.VerticalAlignment = Enum.VerticalAlignment.Center
    end
end

local function aplicarLayoutSlot(slotCarta)
    local etiquetaNome = slotCarta:FindFirstChild("NomeJogador")
    local cartaImg = slotCarta:FindFirstChild("CartaImagem")
    local badge = slotCarta:FindFirstChild("BadgeVencedora")
    local limiteTexto = etiquetaNome and etiquetaNome:FindFirstChildOfClass("UITextSizeConstraint")
    local cellW, cellH, _, latSlotH, latImgW, latImgH, ehCompacto = calcularDimensoesGrade()

    if modoLateral then
        slotCarta.Size = UDim2.new(1, 0, 0, latSlotH)
        if etiquetaNome then
            etiquetaNome.Size = UDim2.new(1, 0, 0, ehCompacto and 14 or 16)
            etiquetaNome.Position = UDim2.new(0.5, 0, 0, 0)
            etiquetaNome.AnchorPoint = Vector2.new(0.5, 0)
        end
        if limiteTexto then limiteTexto.MaxTextSize = ehCompacto and 11 or 14 end
        if cartaImg then
            cartaImg.Size = UDim2.new(0, latImgW, 0, latImgH)
            cartaImg.Position = UDim2.new(0.5, 0, 0, ehCompacto and 15 or 18)
            cartaImg.AnchorPoint = Vector2.new(0.5, 0)
        end
        if badge then
            badge.Size = UDim2.new(0.92, 0, 0, ehCompacto and 14 or 16)
            badge.Position = UDim2.new(0.5, 0, 1, -1)
            badge.AnchorPoint = Vector2.new(0.5, 1)
        end
    else
        slotCarta.Size = UDim2.new(0, cellW, 0, cellH)
        if etiquetaNome then
            etiquetaNome.Size = UDim2.new(1.15, 0, 0.2, 0)
            etiquetaNome.Position = UDim2.new(0.5, 0, 0, -4)
            etiquetaNome.AnchorPoint = Vector2.new(0.5, 1)
        end
        if limiteTexto then limiteTexto.MaxTextSize = ehCompacto and 13 or math.round(math.clamp(cellH * 0.125, 18, 24)) end
        if cartaImg then
            cartaImg.Size = UDim2.new(1, 0, 1, 0)
            cartaImg.Position = UDim2.new(0.5, 0, 0.5, 0)
            cartaImg.AnchorPoint = Vector2.new(0.5, 0.5)
        end
        if badge then
            local badgeH = ehCompacto and 16 or math.round(math.clamp(cellH * 0.14, 20, 28))
            badge.Size = UDim2.new(0.94, 0, 0, badgeH)
            badge.Position = UDim2.new(0.5, 0, 1, 2)
            badge.AnchorPoint = Vector2.new(0.5, 0.5)
        end
    end
end

local function recalcularLayoutCompleto()
    atualizarLayoutContainer()
    if not centroMesa then return end
    for _, filho in ipairs(centroMesa:GetChildren()) do
        if filho:IsA("Frame") then
            aplicarLayoutSlot(filho)
        end
    end
end

--[[
    Inicializa o container opcional da grade 2D de cartas da mesa.
    Inicia visível por padrão (2D: ON) quando sentado.
]]
function TableUI.Inicializar(pai)
    centroMesa = Instance.new("Frame")
    centroMesa.Name = "TableCenter"
    centroMesa.BackgroundTransparency = 1
    centroMesa.Visible = gradeVisivel
    centroMesa.Parent = pai

    modoLateral = false
    atualizarLayoutContainer()

    if not connViewport and workspace.CurrentCamera then
        connViewport = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(recalcularLayoutCompleto)
    end
end

function TableUI.DefinirVisivel(ativo)
    gradeVisivel = (ativo == true)
    if centroMesa then
        centroMesa.Visible = gradeVisivel
    end
end

function TableUI.EstaVisivel()
    return gradeVisivel
end

function TableUI.AlternarVisivel()
    TableUI.DefinirVisivel(not gradeVisivel)
    return gradeVisivel
end

function TableUI.DefinirModoLateral(ativo)
    local novoEstado = (ativo == true)
    if modoLateral == novoEstado then return end

    modoLateral = novoEstado
    recalcularLayoutCompleto()
end

function TableUI.DefinirVira(valorVira)
    valorViraAtual = valorVira
end

function TableUI.AdicionarCarta(nomeJogador, valor, naipe, escondida, nomeSkin, equipe)
    if not centroMesa then return end

    local slotCarta = Instance.new("Frame")
    slotCarta.BackgroundTransparency = 1
    slotCarta.Parent = centroMesa

    local etiquetaNome = Instance.new("TextLabel")
    etiquetaNome.Name = "NomeJogador"
    etiquetaNome.Text = nomeJogador
    etiquetaNome.BackgroundTransparency = 1
    etiquetaNome.TextColor3 = C.White
    etiquetaNome.Font = F.Title
    etiquetaNome.TextScaled = true
    etiquetaNome.Parent = slotCarta

    local limiteTexto = Instance.new("UITextSizeConstraint", etiquetaNome)
    limiteTexto.MaxTextSize = 18
    UITheme.AddTextOutline(etiquetaNome, 2.2, C.Border, 0)

    local cartaImg = Instance.new("ImageLabel")
    cartaImg.Name = "CartaImagem"
    cartaImg.BackgroundTransparency = 1
    cartaImg.BorderSizePixel = 0
    cartaImg.Parent = slotCarta

    CardSettings.AplicarSkinCarta(cartaImg, valor, naipe, escondida, nomeSkin)
    local borda = UITheme.AddBorder(cartaImg, 2, C.Border, 0.15)

    local badge = Instance.new("Frame")
    badge.Name = "BadgeVencedora"
    badge.BackgroundColor3 = C.Gold
    badge.BackgroundTransparency = 0.04
    badge.BorderSizePixel = 0
    badge.ZIndex = 12
    badge.Visible = false
    badge.Parent = slotCarta
    UITheme.AddBorder(badge, 1.8, C.Border, 0)

    local badgeLbl = Instance.new("TextLabel")
    badgeLbl.Name = "BadgeTexto"
    badgeLbl.Size = UDim2.new(1, -6, 1, 0)
    badgeLbl.Position = UDim2.new(0.5, 0, 0.5, 0)
    badgeLbl.AnchorPoint = Vector2.new(0.5, 0.5)
    badgeLbl.BackgroundTransparency = 1
    badgeLbl.Text = "VENCENDO"
    badgeLbl.TextColor3 = C.Ink
    badgeLbl.Font = F.Title
    badgeLbl.TextScaled = true
    badgeLbl.ZIndex = 13
    badgeLbl.Parent = badge
    local limBadge = Instance.new("UITextSizeConstraint", badgeLbl)
    limBadge.MaxTextSize = 14
    limBadge.MinTextSize = 7

    table.insert(cartasQueda2D, {
        slot = slotCarta,
        cartaImg = cartaImg,
        borda = borda,
        badge = badge,
        badgeLbl = badgeLbl,
        equipe = equipe,
        forca = calcularForcaCarta2D(valor, naipe, escondida),
    })

    atualizarLayoutContainer()
    aplicarLayoutSlot(slotCarta)
    atualizarDestaqueVencedor2D()
end

function TableUI.Limpar()
    table.clear(cartasQueda2D)
    if not centroMesa then return end
    for _, filho in ipairs(centroMesa:GetChildren()) do
        if filho:IsA("GuiObject") then filho:Destroy() end
    end
end

return TableUI
