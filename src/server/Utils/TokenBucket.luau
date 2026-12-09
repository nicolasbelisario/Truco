--!strict
local Players = game:GetService("Players")

export type Bucket = {
	Capacidade: number,
	TaxaPorSegundo: number,
	SaldoPorJogador: { [Player]: { tokens: number, ultimo: number } },
	Consumir: (self: Bucket, jogador: Player, custo: number?) -> boolean,
	Limpar: (self: Bucket, jogador: Player) -> (),
}

local TokenBucket = {}
TokenBucket.__index = TokenBucket

local bucketsAtivos: { Bucket } = {}

function TokenBucket.novo(capacidade: number, taxaPorSegundo: number): Bucket
	local self = setmetatable({
		Capacidade = math.max(1, capacidade),
		TaxaPorSegundo = math.max(0.05, taxaPorSegundo),
		SaldoPorJogador = {},
	}, TokenBucket)
	table.insert(bucketsAtivos, (self :: any) :: Bucket)
	return (self :: any) :: Bucket
end

function TokenBucket:Consumir(jogador: Player, custo: number?): boolean
	if typeof(jogador) ~= "Instance" or not jogador:IsA("Player") then
		return false
	end
	local custoReal = custo or 1
	local agora = os.clock()
	local estado = self.SaldoPorJogador[jogador]
	if not estado then
		estado = { tokens = self.Capacidade, ultimo = agora }
		self.SaldoPorJogador[jogador] = estado
	else
		local delta = math.max(0, agora - estado.ultimo)
		estado.tokens = math.min(self.Capacidade, estado.tokens + (delta * self.TaxaPorSegundo))
		estado.ultimo = agora
	end

	if estado.tokens >= custoReal then
		estado.tokens -= custoReal
		return true
	end
	return false
end

function TokenBucket:Limpar(jogador: Player)
	self.SaldoPorJogador[jogador] = nil
end

function TokenBucket.VerificarCooldown(tabelaPorChave: { [any]: number }, chave: any, segundos: number): (boolean, number)
	local agora = os.clock()
	local ultimo = tabelaPorChave[chave]
	if ultimo then
		local restante = segundos - (agora - ultimo)
		if restante > 0 then
			return false, restante
		end
	end
	tabelaPorChave[chave] = agora
	return true, 0
end

Players.PlayerRemoving:Connect(function(jogador)
	for _, bucket in ipairs(bucketsAtivos) do
		bucket:Limpar(jogador)
	end
end)

return TokenBucket
