local Players = game:GetService("Players")

local AvatarManager = {}

-- Cache para evitar chamar a API de amigos e descrições repetidamente
local friendsCache = {}
local descriptionsCache = {}
local CACHE_EXPIRATION = 300 -- 5 minutos
local MAX_PAGINAS_AMIGOS = 2

Players.PlayerRemoving:Connect(function(player)
    friendsCache[player.UserId] = nil
end)

-- [MÉTODO INTERNO] Busca os amigos de um jogador, usando cache e proteção pcall na paginação
local function getFriends(player)
    if not player or not player.Parent then return nil end
    local userId = player.UserId
    local now = os.clock()

    if friendsCache[userId] and (now - friendsCache[userId].timestamp) < CACHE_EXPIRATION then
        return friendsCache[userId].data
    end

    local success, pages = pcall(function()
        return Players:GetFriendsAsync(userId)
    end)

    if success and pages then
        local friendList = {}
        local paginasLidas = 0
        while paginasLidas < MAX_PAGINAS_AMIGOS do
            paginasLidas += 1
            for _, friend in ipairs(pages:GetCurrentPage()) do
                if friend.Id then
                    table.insert(friendList, friend.Id)
                end
            end
            if pages.IsFinished or paginasLidas >= MAX_PAGINAS_AMIGOS then
                break
            end
            local okNext = pcall(function()
                pages:AdvanceToNextPageAsync()
            end)
            if not okNext then
                break
            end
        end

        friendsCache[userId] = {
            data = friendList,
            timestamp = now,
        }
        return friendList
    else
        warn("AvatarManager: Falha ao buscar amigos para o jogador " .. tostring(player.Name), pages)
        return nil
    end
end

local function obterDescricaoComCache(userId)
    local now = os.clock()
    local cached = descriptionsCache[userId]
    if cached and (now - cached.timestamp) < CACHE_EXPIRATION then
        return cached.desc
    end

    local ok, desc = pcall(function()
        return Players:GetHumanoidDescriptionFromUserIdAsync(userId)
    end)
    if ok and desc then
        descriptionsCache[userId] = { desc = desc, timestamp = now }
        return desc
    end
    return nil
end

-- [MÉTODO] Retorna uma lista de descrições de avatares de amigos aleatórios dos jogadores fornecidos
function AvatarManager.GetRandomFriendAvatars(players, count, excludeList)
    local allFriends = {}
    local usedFriends = excludeList or {}

    for _, player in ipairs(players) do
        local playerFriends = getFriends(player)
        if playerFriends then
            for _, friendId in ipairs(playerFriends) do
                if not usedFriends[friendId] then
                    table.insert(allFriends, friendId)
                    usedFriends[friendId] = true
                end
            end
        end
    end

    if #allFriends == 0 then
        return {}, usedFriends
    end

    local rng = Random.new()
    for i = #allFriends, 2, -1 do
        local j = rng:NextInteger(1, i)
        allFriends[i], allFriends[j] = allFriends[j], allFriends[i]
    end

    local avatars = {}
    local friendsToFetch = math.min(count, #allFriends)

    for i = 1, friendsToFetch do
        local friendId = allFriends[i]
        local humanoidDesc = obterDescricaoComCache(friendId)
        if humanoidDesc then
            table.insert(avatars, humanoidDesc)
            usedFriends[friendId] = true
        end
    end

    return avatars, usedFriends
end

return AvatarManager
