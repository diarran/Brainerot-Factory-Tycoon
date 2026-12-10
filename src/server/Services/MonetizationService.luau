-- MonetizationService : les gamepasses (Config/GamePasses), achetées en Robux avec MarketplaceService.
--
--   * à l'arrivée du joueur : on demande à Roblox quelles gamepasses il possède (UserOwnsGamePassAsync)
--     et on revérifie toutes les GameConfig.PassRecheckSeconds (un essai gratuit peut se terminer) ;
--   * l'achat est ouvert par l'interface (MarketplaceService:PromptGamePassPurchase côté joueur, la fenêtre
--     officielle de Roblox montre le prix et demande de confirmer) ; ici on écoute la fin de l'achat
--     (PromptGamePassPurchaseFinished) et on donne l'avantage tout de suite, sans devoir rejoindre ;
--   * VIP : badge au-dessus du personnage + attribut « VIP » sur le joueur (nom doré dans le chat, côté joueur) ;
--   * gamepass pas encore créée (id = 0) : dans Studio seulement, la boutique l'active gratuitement pour tester.
--
-- Les avantages eux-mêmes sont calculés dans Systems/Economy et FactoryService (Auto Fusion).
-- Règles Roblox respectées : pas d'objet aléatoire payant, pas de faux compte à rebours, pas de message
-- pressant ; le prix affiché vient de Roblox ; tout le jeu reste jouable sans rien acheter.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GamePasses = require(Shared.Config.GamePasses)
local GameConfig = require(Shared.Config.GameConfig)

local Services = script.Parent
local FactoryService = require(Services.FactoryService)

local MonetizationService = {}

local VIP_TAG = "VipTag"

-- Badge ⭐ VIP au-dessus de la tête (texte d'interface, pas un objet 3D)
local function addVipTag(character: Model)
	local head = character:WaitForChild("Head", 10)
	if not head or head:FindFirstChild(VIP_TAG) then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = VIP_TAG
	gui.Size = UDim2.fromOffset(110, 34)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 80
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundColor3 = Color3.fromRGB(29, 18, 64)
	text.BackgroundTransparency = 0.15
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(255, 215, 64)
	text.Text = "⭐ VIP"
	text.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = text
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(34, 228, 255)
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = text
	gui.Parent = head
end

local function removeVipTag(character: Model?)
	local head = character and character:FindFirstChild("Head")
	local tag = head and head:FindFirstChild(VIP_TAG)
	if tag then
		tag:Destroy()
	end
end

-- Effets visibles qui dépendent des gamepasses (appelé après chaque changement)
local function applyCosmetics(player: Player, profile)
	local vip = profile.GamePasses.VIP == true
	player:SetAttribute("VIP", vip)
	if vip and player.Character then
		task.spawn(addVipTag, player.Character)
	elseif not vip then
		removeVipTag(player.Character)
	end
end

-- Demande à Roblox si le joueur possède la gamepass. Renvoie nil si Roblox ne répond pas.
local function owns(player: Player, pass: GamePasses.Pass): boolean?
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
		end)
		if ok then
			return result
		end
		warn(`[Monetization] {pass.name} : Roblox ne répond pas (essai {attempt}) : {result}`)
		task.wait(attempt)
	end
	return nil
end

-- Revérifie toutes les gamepasses d'un joueur
local function refreshOwnership(player: Player, announce: boolean)
	local state = FactoryService.getState(player)
	if not state then
		return
	end
	for _, pass in GamePasses.List do
		if GamePasses.isConfigured(pass) then
			local owned = owns(player, pass)
			if owned ~= nil and FactoryService.getState(player) == state then
				local changed = FactoryService.setPass(player, pass.key, owned)
				if changed and owned and announce then
					FactoryService.notify(player, `{pass.icon} Gamepass {pass.name} activée !`, "success")
				end
			end
			-- si Roblox ne répond pas, on garde ce qui était sauvegardé
		elseif not RunService:IsStudio() then
			FactoryService.setPass(player, pass.key, false) -- pas encore créée : rien à activer sur les vrais serveurs
		end
	end
	applyCosmetics(player, state.profile)
end

local function onPlayerAdded(player: Player)
	-- attendre que FactoryService ait chargé la sauvegarde et construit l'usine
	local t = 0
	while not FactoryService.getState(player) and player.Parent and t < 60 do
		t += task.wait(0.5)
	end
	if not player.Parent then
		return
	end
	player.CharacterAdded:Connect(function(character)
		if player:GetAttribute("VIP") then
			addVipTag(character)
		end
	end)
	refreshOwnership(player, false)
end

-- Fin de la fenêtre d'achat Roblox
local function onPurchaseFinished(player: Player, passId: number, purchased: boolean)
	if not purchased then
		return
	end
	local pass = GamePasses.fromId(passId)
	if not pass then
		warn(`[Monetization] gamepass {passId} achetée mais absente de Config/GamePasses`)
		return
	end
	local state = FactoryService.getState(player)
	if not state then
		return
	end
	FactoryService.setPass(player, pass.key, true)
	applyCosmetics(player, state.profile)
	FactoryService.reveal(player, { kind = "pass", key = pass.key })
	FactoryService.notify(player, `Merci ! {pass.icon} {pass.name} est activée pour toujours.`, "success")
end

-- Studio : active / désactive une gamepass pas encore créée (id = 0) pour tester son effet, gratuitement
function MonetizationService.studioToggle(player: Player, key: any): (boolean, string?)
	if type(key) ~= "string" then
		return false, "Gamepass inconnue"
	end
	local pass = GamePasses.get(key)
	if not pass then
		return false, "Gamepass inconnue"
	end
	if GamePasses.isConfigured(pass) then
		return false, "Cette gamepass s'achète avec la fenêtre Roblox"
	end
	if not RunService:IsStudio() then
		return false, "Bientôt disponible !"
	end
	local state = FactoryService.getState(player)
	if not state then
		return false, "Pas prêt"
	end
	local now = not state.profile.GamePasses[key]
	FactoryService.setPass(player, key, now)
	applyCosmetics(player, state.profile)
	if now then
		FactoryService.reveal(player, { kind = "pass", key = key, test = true })
	end
	FactoryService.notify(player, `[Test Studio] {pass.icon} {pass.name} {if now then "activée" else "désactivée"} (gratuit, pas sauvegardé)`, "tip")
	return true, nil
end

function MonetizationService.start()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(onPurchaseFinished)
	FactoryService.setPassHandler(MonetizationService.studioToggle)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	task.spawn(function()
		while true do
			task.wait(GameConfig.PassRecheckSeconds)
			for _, player in Players:GetPlayers() do
				task.spawn(refreshOwnership, player, true)
			end
		end
	end)
end

return MonetizationService
