local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local Players            = game:GetService("Players")
local GuiService         = game:GetService("GuiService")

local jogadorLocal  = Players.LocalPlayer
local Eventos       = ReplicatedStorage:WaitForChild("Events")
local CardSettings  = require(ReplicatedStorage.Shared.CardSettings)
local EconomyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Configs"):WaitForChild("EconomyConfig"))
local UITheme       = require(script.Parent:WaitForChild("UITheme"))

local ShopUI = {}

local C = UITheme.Colors
local F = UITheme.Fonts

local btnLoja, menuLoja, paginaPontos, paginaRobux, textoMeusPontos
local btnAbaPontos, btnAbaRobux
local dadosJogador = { Pontos = 0, SkinsCompradas = {EconomyConfig.SkinPadraoId}, SkinEquipada = EconomyConfig.SkinPadraoId }
local skinsPrecisaRenderizar = true

local CATALOGO_SKINS = EconomyConfig.Skins

local function renderizarSkins()
    if not paginaPontos then return end

    for _, filho in ipairs(paginaPontos:GetChildren()) do
        if filho:IsA("Frame") then filho:Destroy() end
    end

    for idx, skin in ipairs(CATALOGO_SKINS) do
        local frameItem = Instance.new("Frame")
        frameItem.Name = "Skin_" .. tostring(skin.Id)
        frameItem.Size = UDim2.new(1, 0, 0, 108)
        frameItem.LayoutOrder = idx
        frameItem.ZIndex = 52
        frameItem.Parent = paginaPontos

        UITheme.ApplyCard(frameItem, {
            bg = (idx % 2 == 0) and C.CardAlt or C.Card,
            transparency = 0.08,
            borderThickness = 2,
        })

        local icone = Instance.new("ImageLabel", frameItem)
        icone.Size = UDim2.new(0, 62, 0, 88)
        icone.Position = UDim2.new(0, 14, 0.5, 0)
        icone.AnchorPoint = Vector2.new(0, 0.5)
        icone.BackgroundTransparency = 1
        icone.BorderSizePixel = 0
        icone.ZIndex = 53
        UITheme.AddBorder(icone, 2, C.Border, 0.1)

        CardSettings.AplicarSkinCarta(icone, "A", "Espadas", false, skin.Id)

        local titulo = Instance.new("TextLabel", frameItem)
        titulo.Size = UDim2.new(1, -104, 0, 26)
        titulo.Position = UDim2.new(0, 92, 0, 8)
        titulo.BackgroundTransparency = 1
        titulo.Text = skin.Nome
        titulo.TextColor3 = C.Ink
        titulo.Font = F.Title
        titulo.TextScaled = false
        titulo.TextSize = 20
        titulo.TextXAlignment = Enum.TextXAlignment.Left
        titulo.ZIndex = 53

        local descricao = Instance.new("TextLabel", frameItem)
        descricao.Size = UDim2.new(1, -104, 0, 22)
        descricao.Position = UDim2.new(0, 92, 0, 35)
        descricao.BackgroundTransparency = 1
        descricao.Text = skin.Desc
        descricao.TextColor3 = C.InkMuted
        descricao.Font = F.Body
        descricao.TextScaled = false
        descricao.TextSize = 15
        descricao.TextXAlignment = Enum.TextXAlignment.Left
        descricao.TextTruncate = Enum.TextTruncate.AtEnd
        descricao.ZIndex = 53

        local btnAcao = Instance.new("TextButton", frameItem)
        btnAcao.Size = UDim2.new(0, 178, 0, 34)
        btnAcao.Position = UDim2.new(0, 92, 0, 64)
        btnAcao.TextScaled = false
        btnAcao.TextSize = 14
        btnAcao.ZIndex = 53

        local jaPossui     = table.find(dadosJogador.SkinsCompradas, skin.Id)
        local estaEquipado = (dadosJogador.SkinEquipada == skin.Id)

        if estaEquipado then
            btnAcao.Text = "EQUIPADO"
            btnAcao.Active = false
            UITheme.StyleButton(btnAcao, "gold", {
                transparency = 0.04,
                borderThickness = 2,
                noFeedback = true,
            })
        elseif jaPossui then
            btnAcao.Text = "EQUIPAR"
            UITheme.StyleButton(btnAcao, "blue", {
                transparency = 0.04,
                borderThickness = 2,
            })
            btnAcao.Activated:Connect(function()
                Eventos.ShopActionEvent:FireServer("Equipar", skin.Id)
            end)
        else
            btnAcao.Text = skin.Preco .. " PTS - COMPRAR"
            local podeComprar = (dadosJogador.Pontos >= skin.Preco)
            UITheme.StyleButton(btnAcao, podeComprar and "green" or "disabled", {
                transparency = podeComprar and 0.04 or 0.12,
                borderThickness = 2,
            })
            btnAcao.Activated:Connect(function()
                if dadosJogador.Pontos >= skin.Preco then
                    Eventos.ShopActionEvent:FireServer("Comprar", skin.Id)
                else
                    btnAcao.Text = "PONTOS INSUFICIENTES"
                    task.delay(1.5, function()
                        if btnAcao and btnAcao.Parent then
                            btnAcao.Text = skin.Preco .. " PTS - COMPRAR"
                        end
                    end)
                end
            end)
        end
    end
end

local function criarItemLoja(nome, desc, preco, idProduto, ehGamepass, ordem)
    local frameItem = Instance.new("Frame")
    frameItem.Size = UDim2.new(1, 0, 0, 108)
    frameItem.LayoutOrder = ordem or 1
    frameItem.ZIndex = 52
    frameItem.Parent = paginaRobux

    UITheme.ApplyCard(frameItem, {
        bg = ((ordem or 1) % 2 == 0) and C.CardAlt or C.Card,
        transparency = 0.08,
        borderThickness = 2,
    })

    local icone = Instance.new("ImageLabel")
    icone.Size = UDim2.new(0, 76, 0, 76)
    icone.Position = UDim2.new(0, 14, 0.5, 0)
    icone.AnchorPoint = Vector2.new(0, 0.5)
    icone.BackgroundColor3 = C.GoldSoft
    icone.BorderSizePixel = 0
    icone.ZIndex = 53
    icone.Parent = frameItem
    UITheme.AddBorder(icone, 2, C.Border, 0)

    local titulo = Instance.new("TextLabel")
    titulo.Size = UDim2.new(1, -116, 0, 24)
    titulo.Position = UDim2.new(0, 104, 0, 8)
    titulo.BackgroundTransparency = 1
    titulo.Text = tostring(nome or "Produto")
    titulo.TextColor3 = C.Ink
    titulo.Font = F.Title
    titulo.TextScaled = false
    titulo.TextSize = 19
    titulo.TextXAlignment = Enum.TextXAlignment.Left
    titulo.TextTruncate = Enum.TextTruncate.AtEnd
    titulo.ZIndex = 53
    titulo.Parent = frameItem

    local descricao = Instance.new("TextLabel")
    descricao.Size = UDim2.new(1, -116, 0, 24)
    descricao.Position = UDim2.new(0, 104, 0, 33)
    descricao.BackgroundTransparency = 1
    descricao.Text = tostring(desc or "")
    descricao.TextColor3 = C.InkMuted
    descricao.Font = F.Body
    descricao.TextScaled = false
    descricao.TextSize = 14
    descricao.TextXAlignment = Enum.TextXAlignment.Left
    descricao.TextWrapped = true
    descricao.TextTruncate = Enum.TextTruncate.AtEnd
    descricao.ZIndex = 53
    descricao.Parent = frameItem

    local btnComprar = Instance.new("TextButton")
    btnComprar.Size = UDim2.new(0, 180, 0, 36)
    btnComprar.Position = UDim2.new(0, 104, 0, 62)
    btnComprar.Text = preco .. " Robux - COMPRAR"
    btnComprar.TextScaled = false
    btnComprar.TextSize = 14
    btnComprar.ZIndex = 53
    btnComprar.Parent = frameItem

    UITheme.StyleButton(btnComprar, "green", {
        transparency = 0.04,
        borderThickness = 2,
    })

    local disponivelParaVenda = true
    task.spawn(function()
        local sucesso, informacao = pcall(function()
            local tipoBusca = ehGamepass and Enum.InfoType.GamePass or Enum.InfoType.Product
            return MarketplaceService:GetProductInfoAsync(idProduto, tipoBusca)
        end)

        if sucesso and informacao and frameItem.Parent then
            if informacao.IconImageAssetId and informacao.IconImageAssetId > 0 then
                icone.Image = "rbxassetid://" .. informacao.IconImageAssetId
                icone.BackgroundTransparency = 0.2
            end
            if informacao.IsForSale == false then
                disponivelParaVenda = false
                btnComprar.Active = false
                btnComprar.Text = "INDISPONÍVEL"
                UITheme.SetButtonVariant(btnComprar, "disabled", 0.12)
            elseif type(informacao.PriceInRobux) == "number" and informacao.PriceInRobux > 0 then
                btnComprar.Text = tostring(informacao.PriceInRobux) .. " Robux - COMPRAR"
            end
        end
    end)

    btnComprar.Activated:Connect(function()
        if not disponivelParaVenda then return end
        if ehGamepass then
            MarketplaceService:PromptGamePassPurchase(jogadorLocal, idProduto)
        else
            MarketplaceService:PromptProductPurchase(jogadorLocal, idProduto)
        end
    end)
end

function ShopUI.Inicializar(pai, containerMenu)
    if containerMenu then
        btnLoja = UITheme.CreateSidebarButton(containerMenu, "BtnLoja", "LOJA", C.Green, 2, 41)
        btnLoja.Activated:Connect(function()
            ShopUI.Alternar()
        end)
    else
        btnLoja = UITheme.CreateSidebarButton(pai, "BtnLoja", "LOJA", C.Green, 2, 40)
        btnLoja.Size = UDim2.new(0, 102, 0, 38)

        local function recalcularPosicaoBotaoLoja()
            if not btnLoja then return end
            local inset = GuiService:GetGuiInset()
            local alturaTopbar = math.max(inset.Y, 54)
            btnLoja.Position = UDim2.new(0, 16, 0, alturaTopbar + 12 + 46)
        end
        recalcularPosicaoBotaoLoja()
        GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(recalcularPosicaoBotaoLoja)
        if workspace.CurrentCamera then
            workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(recalcularPosicaoBotaoLoja)
        end

        btnLoja.Activated:Connect(function()
            ShopUI.Alternar()
        end)
    end

    -- Modal da loja (claro, meio transparente, pontudo)
    menuLoja = Instance.new("Frame", pai)
    menuLoja.Name = "MenuLoja"
    menuLoja.Size = UDim2.new(0.9, 0, 0.85, 0)
    menuLoja.Position = UDim2.new(0.5, 0, 0.5, 0)
    menuLoja.AnchorPoint = Vector2.new(0.5, 0.5)
    menuLoja.Visible = false
    menuLoja.ZIndex = 50

    UITheme.ApplyPanel(menuLoja, {
        transparency = 0.12,
        borderThickness = 3,
    })

    local sizeCons = Instance.new("UISizeConstraint", menuLoja)
    sizeCons.MaxSize = Vector2.new(590, 530)

    -- Faixa de cabeçalho
    local header = UITheme.CreateHeaderBar(menuLoja, "LOJA DE CARTAS", C.Green, 52, 51)

    local btnFechar = Instance.new("TextButton", header)
    btnFechar.Name = "BtnFechar"
    btnFechar.Position = UDim2.new(1, -10, 0.5, -1)
    btnFechar.AnchorPoint = Vector2.new(1, 0.5)
    btnFechar.ZIndex = 53
    UITheme.StyleCloseButton(btnFechar, 34)
    btnFechar.Activated:Connect(function() menuLoja.Visible = false end)

    -- Faixa de pontos do jogador
    local containerPontos = Instance.new("Frame", menuLoja)
    containerPontos.Size = UDim2.new(1, -32, 0, 36)
    containerPontos.Position = UDim2.new(0, 16, 0, 62)
    containerPontos.ZIndex = 51
    UITheme.ApplyCard(containerPontos, {
        bg = C.GoldSoft,
        transparency = 0.08,
        borderThickness = 2,
    })

    textoMeusPontos = Instance.new("TextLabel", containerPontos)
    textoMeusPontos.Size = UDim2.new(1, -16, 1, 0)
    textoMeusPontos.Position = UDim2.new(0.5, 0, 0.5, 0)
    textoMeusPontos.AnchorPoint = Vector2.new(0.5, 0.5)
    textoMeusPontos.BackgroundTransparency = 1
    textoMeusPontos.Text = "MEUS PONTOS: 0"
    textoMeusPontos.TextColor3 = C.Ink
    textoMeusPontos.Font = F.Title
    textoMeusPontos.TextScaled = false
    textoMeusPontos.TextSize = 17
    textoMeusPontos.ZIndex = 52

    -- Container das abas
    local containerAbas = Instance.new("Frame", menuLoja)
    containerAbas.Size = UDim2.new(1, -32, 0, 38)
    containerAbas.Position = UDim2.new(0, 16, 0, 106)
    containerAbas.BackgroundTransparency = 1
    containerAbas.ZIndex = 51

    btnAbaPontos = Instance.new("TextButton", containerAbas)
    btnAbaPontos.Size = UDim2.new(0.49, 0, 1, 0)
    btnAbaPontos.Position = UDim2.new(0, 0, 0, 0)
    btnAbaPontos.Text = "BARALHOS (PONTOS)"
    btnAbaPontos.TextScaled = false
    btnAbaPontos.TextSize = 14
    btnAbaPontos.ZIndex = 52
    UITheme.StyleButton(btnAbaPontos, "gold", { transparency = 0.04, borderThickness = 2 })

    btnAbaRobux = Instance.new("TextButton", containerAbas)
    btnAbaRobux.Size = UDim2.new(0.49, 0, 1, 0)
    btnAbaRobux.Position = UDim2.new(0.51, 0, 0, 0)
    btnAbaRobux.Text = "ROBUX E APOIO"
    btnAbaRobux.TextScaled = false
    btnAbaRobux.TextSize = 14
    btnAbaRobux.ZIndex = 52
    UITheme.StyleButton(btnAbaRobux, "neutral", { transparency = 0.14, borderThickness = 2 })

    -- Páginas de conteúdo
    paginaPontos = Instance.new("ScrollingFrame", menuLoja)
    paginaPontos.Size = UDim2.new(1, -32, 1, -166)
    paginaPontos.Position = UDim2.new(0, 16, 0, 154)
    paginaPontos.BackgroundTransparency = 1
    paginaPontos.BorderSizePixel = 0
    paginaPontos.ScrollBarThickness = 6
    paginaPontos.ScrollBarImageColor3 = C.Border
    paginaPontos.AutomaticCanvasSize = Enum.AutomaticSize.Y
    paginaPontos.CanvasSize = UDim2.new(0, 0, 0, 0)
    paginaPontos.ZIndex = 51
    local layoutPts = Instance.new("UIListLayout", paginaPontos)
    layoutPts.Padding = UDim.new(0, 10)
    layoutPts.SortOrder = Enum.SortOrder.LayoutOrder
    local padPts = Instance.new("UIPadding", paginaPontos)
    padPts.PaddingLeft = UDim.new(0, 3)
    padPts.PaddingRight = UDim.new(0, 10)
    padPts.PaddingTop = UDim.new(0, 3)
    padPts.PaddingBottom = UDim.new(0, 4)

    paginaRobux = Instance.new("ScrollingFrame", menuLoja)
    paginaRobux.Size = UDim2.new(1, -32, 1, -166)
    paginaRobux.Position = UDim2.new(0, 16, 0, 154)
    paginaRobux.BackgroundTransparency = 1
    paginaRobux.BorderSizePixel = 0
    paginaRobux.ScrollBarThickness = 6
    paginaRobux.ScrollBarImageColor3 = C.Border
    paginaRobux.Visible = false
    paginaRobux.AutomaticCanvasSize = Enum.AutomaticSize.Y
    paginaRobux.CanvasSize = UDim2.new(0, 0, 0, 0)
    paginaRobux.ZIndex = 51
    local layoutRbx = Instance.new("UIListLayout", paginaRobux)
    layoutRbx.Padding = UDim.new(0, 10)
    layoutRbx.SortOrder = Enum.SortOrder.LayoutOrder
    local padRbx = Instance.new("UIPadding", paginaRobux)
    padRbx.PaddingLeft = UDim.new(0, 3)
    padRbx.PaddingRight = UDim.new(0, 10)
    padRbx.PaddingTop = UDim.new(0, 3)
    padRbx.PaddingBottom = UDim.new(0, 4)

    -- Itens carregados dinamicamente da configuração unificada
    for i, item in ipairs(EconomyConfig.ProdutosRobux) do
        criarItemLoja(item.Nome, item.Desc, item.PrecoRobux, item.IdProduto, item.EhGamepass, i)
    end

    btnAbaPontos.Activated:Connect(function()
        paginaPontos.Visible = true
        paginaRobux.Visible = false
        UITheme.SetButtonVariant(btnAbaPontos, "gold", 0.04)
        UITheme.SetButtonVariant(btnAbaRobux, "neutral", 0.14)
    end)

    btnAbaRobux.Activated:Connect(function()
        paginaPontos.Visible = false
        paginaRobux.Visible = true
        UITheme.SetButtonVariant(btnAbaPontos, "neutral", 0.14)
        UITheme.SetButtonVariant(btnAbaRobux, "gold", 0.04)
    end)

    renderizarSkins()
end

-- Permite que o UIManager posicione o botão da loja (ex: dentro da barra de ações)
function ShopUI.DefinirPosicaoBotao(pos)
    if btnLoja then btnLoja.Position = pos end
end

function ShopUI.Alternar()
    if menuLoja then
        menuLoja.Visible = not menuLoja.Visible
        if menuLoja.Visible and skinsPrecisaRenderizar then
            skinsPrecisaRenderizar = false
            renderizarSkins()
        end
    end
end

function ShopUI.AtualizarDados(novosDados)
    dadosJogador = novosDados
    if textoMeusPontos then
        textoMeusPontos.Text = "MEUS PONTOS: " .. tostring(dadosJogador.Pontos)
    end
    if menuLoja and menuLoja.Visible then
        skinsPrecisaRenderizar = false
        renderizarSkins()
    else
        skinsPrecisaRenderizar = true
    end
end

function ShopUI.DefinirVisibilidade(visivel)
    if btnLoja then btnLoja.Visible = visivel end
    if not visivel and menuLoja then menuLoja.Visible = false end
end

return ShopUI
