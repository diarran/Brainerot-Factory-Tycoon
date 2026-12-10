-- DataService : chargement et sauvegarde des joueurs (DataStore).
--
-- * Chargement à l'arrivée (3 essais). Si le DataStore ne répond pas, le joueur joue quand même
--   mais sa partie n'est PAS sauvegardée (pour ne jamais écraser une vraie sauvegarde par une vide).
-- * Sauvegarde automatique toutes les GameConfig.AutosaveSeconds, au départ du joueur et à l'arrêt du serveur.
-- * Dans Roblox Studio : la sauvegarde ne marche que si le jeu est publié et que
--   « Paramètres du jeu > Sécurité > Autoriser l'accès de Studio aux services API » est activé.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local template = require(Shared.Data.ProfileTemplate)

local DataService = {}

type Session = {
	profile: any,
	canSave: boolean,
	saving: boolean,
	joinedAt: number,
	testMode: boolean,
}

local sessions: { [Player]: Session } = {}
local store: DataStore? = nil
local storeError: string? = nil

do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(GameConfig.DataStoreName)
	end)
	if ok then
		store = result
	else
		storeError = tostring(result)
	end
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

-- Copie profonde (pour ne jamais partager une table entre deux profils)
local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

-- Ajoute les champs manquants (nouveaux champs du modèle) sans toucher aux existants
local function reconcile(data, model)
	for k, v in model do
		if data[k] == nil then
			data[k] = deepCopy(v)
		elseif type(v) == "table" and type(data[k]) == "table" and next(v) ~= nil and #v == 0 then
			reconcile(data[k], v)
		end
	end
	return data
end
DataService.reconcile = reconcile

-- Conversions entre versions de sauvegarde (rien pour l'instant : Version 1)
local function migrate(data)
	data.Version = data.Version or 1
	return data
end

local function withRetries<T>(label: string, fn: () -> T): (boolean, T | string)
	local lastErr
	for attempt = 1, 3 do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		warn(`[DataService] {label} : essai {attempt} raté : {result}`)
		local text = tostring(result)
		if string.find(text, "StudioAccessToApis", 1, true) or string.find(text, "publish", 1, true) then
			break -- Studio sans accès API : inutile de réessayer
		end
		task.wait(attempt)
	end
	return false, tostring(lastErr)
end

function DataService.load(player: Player): (any, boolean, string?)
	local profile
	local canSave = false
	local message: string? = nil
	local testMode = false

	if store then
		local ok, result = withRetries("chargement " .. player.Name, function()
			return (store :: DataStore):GetAsync(keyFor(player))
		end)
		if ok then
			profile = result
			canSave = true
		else
			message = if RunService:IsStudio()
				then "Sauvegarde désactivée dans Studio (publie le jeu et autorise l'accès aux services API)."
				else "Impossible de charger ta sauvegarde : ta partie ne sera pas enregistrée. Reviens plus tard !"
		end
	else
		message = "Sauvegarde indisponible : " .. tostring(storeError)
	end

	local isNew = profile == nil
	profile = migrate(reconcile(profile or template(), template()))
	if profile.Stats.FirstJoin == 0 then
		profile.Stats.FirstJoin = os.time()
	end

	-- Mode test : seulement dans Roblox Studio, jamais sur les vrais serveurs
	if RunService:IsStudio() and GameConfig.StudioTestCoins > 0 then
		profile.BrainCoins = math.max(profile.BrainCoins, GameConfig.StudioTestCoins)
		testMode = true
		canSave = false -- on ne mélange pas les BrainCoins de test avec une vraie sauvegarde
		message = "Mode test Studio : BrainCoins offerts, rien n'est sauvegardé (GameConfig.StudioTestCoins = 0 pour l'enlever)."
	end

	sessions[player] = { profile = profile, canSave = canSave, saving = false, joinedAt = os.clock(), testMode = testMode }
	return profile, isNew, message
end

-- Mode test Studio actif pour ce joueur ? (BrainCoins offerts, pas de sauvegarde)
function DataService.isTestMode(player: Player): boolean
	local s = sessions[player]
	return s ~= nil and s.testMode
end

function DataService.get(player: Player): any?
	local s = sessions[player]
	return s and s.profile
end

function DataService.save(player: Player): boolean
	local s = sessions[player]
	if not s or not s.canSave or not store then
		return false
	end
	if s.saving then
		return false
	end
	s.saving = true
	local now = os.clock()
	s.profile.Stats.PlaySeconds += math.floor(now - s.joinedAt)
	s.joinedAt = now
	s.profile.Stats.LastSave = os.time()
	local data = s.profile
	local ok = withRetries("sauvegarde " .. player.Name, function()
		return (store :: DataStore):UpdateAsync(keyFor(player), function()
			return data
		end)
	end)
	s.saving = false
	return ok
end

function DataService.release(player: Player)
	DataService.save(player)
	sessions[player] = nil
end

function DataService.start()
	task.spawn(function()
		while true do
			task.wait(GameConfig.AutosaveSeconds)
			for player in sessions do
				task.spawn(DataService.save, player)
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for player in sessions do
			pending += 1
			task.spawn(function()
				DataService.save(player)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.2)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		-- FactoryService appelle release après avoir rangé la parcelle ; sécurité si ce n'est pas fait
		task.delay(5, function()
			if sessions[player] then
				DataService.release(player)
			end
		end)
	end)
end

return DataService
