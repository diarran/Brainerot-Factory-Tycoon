-- PassShop : la fenêtre « 🛒 Boutique » des gamepasses (bouton à gauche, ou E devant le stand SHOP du hub).
--
--   * une carte par gamepass (Config/GamePasses) : icône, nom, ce qu'elle fait, prix lu chez Roblox ;
--   * « Voir l'offre » ouvre la fenêtre d'achat officielle de Roblox (prix + confirmation) : rien n'est acheté
--     sans que le joueur confirme lui-même ;
--   * gamepass possédée : « ✓ Activée » (et l'interrupteur de l'Auto Fusion) ;
--   * gamepass pas encore créée (id = 0) : « Tester » dans Studio (gratuit), « Bientôt » sur les vrais serveurs ;
--   * Lucky : les vraies chances de rareté, avec et sans la gamepass, sont écrites sur la carte.
--
-- Ton calme, comme le demande Roblox pour les jeunes joueurs : pas de « ACHÈTE VITE », pas de compte à rebours,
-- pas de fenêtre qui s'ouvre toute seule.
-- Aussi ici : le nom doré [VIP] dans le chat (TextChatService).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GamePasses = require(Shared.Config.GamePasses)
local GameConfig = require(Shared.Config.GameConfig)
local Catalog = require(Shared.Brainrot.Catalog)

local player = Players.LocalPlayer

local PassShop = {}

local ui: any = nil
local window: any = nil
local state: any = nil
local prices: { [number]: { price: number?, forSale: boolean } } = {}
local randomItemsRestricted = false

-- Prix réel (Creator Hub), lu une fois chez Roblox
local function fetchPrices()
	for _, pass in GamePasses.List do
		if GamePasses.isConfigured(pass) and not prices[pass.id] then
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfo(pass.id, Enum.InfoType.GamePass)
			end)
			if ok and info then
				prices[pass.id] = { price = info.PriceInRobux, forSale = info.IsForSale ~= false }
			end
		end
	end
	if window and window.frame.Visible then
		PassShop.refresh()
	end
end

-- Chances de rareté au générateur, sans et avec Lucky (mêmes poids que BrainrotGenerator.rollRarity)
local function luckyOdds(): string
	local function odds(luck: number): { number }
		local total = 0
		local w = {}
		for i, r in Catalog.Rarities do
			w[i] = if i == 1 then r.weight else r.weight * luck
			total += w[i]
		end
		for i in w do
			w[i] = w[i] / total * 100
		end
		return w
	end
	local function pct(x: number): string
		if x >= 10 then
			return string.format("%d %%", math.floor(x + 0.5))
		elseif x >= 1 then
			return (string.format("%.1f %%", x):gsub("%.", ","))
		end
		return (string.format("%.2f %%", x):gsub("%.", ","))
	end
	local base, lucky = odds(1), odds(GameConfig.PassLuckyMult)
	local parts = {}
	for i, r in Catalog.Rarities do
		table.insert(parts, `{r.name} {pct(base[i])} → {pct(lucky[i])}`)
	end
	return "Chances par Brainrot (sans → avec Lucky) : " .. table.concat(parts, " · ")
end

local function hex(c: string): Color3
	return Color3.fromHex(c)
end

local function card(order: number, pass: GamePasses.Pass)
	local new, label, button, corner, stroke, COLORS = ui.new, ui.label, ui.button, ui.corner, ui.stroke, ui.COLORS
	local owned = state and state.GamePasses and state.GamePasses[pass.key] == true
	local accent = hex(pass.color)
	local lines = table.clone(pass.details)
	if pass.key == "Lucky" then
		table.insert(lines, luckyOdds())
	end
	local height = 84 + #lines * 22 + (if pass.key == "Lucky" then 22 else 0)
	local r = new("Frame", {
		Size = UDim2.new(1, -10, 0, height),
		BackgroundColor3 = COLORS.panelLight,
		LayoutOrder = order,
		Parent = window.list,
	}, { corner(14), stroke(accent, if owned then 4 else 2) })
	label({ Position = UDim2.new(0, 10, 0, 10), Size = UDim2.fromOffset(56, 56), Text = pass.icon, Parent = r })
	label({ Position = UDim2.new(0, 74, 0, 8), Size = UDim2.new(1, -250, 0, 30), Text = pass.name, TextColor3 = accent, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
	local short = label({ Position = UDim2.new(0, 74, 0, 40), Size = UDim2.new(1, -250, 0, 22), Text = pass.short, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Parent = r })
	new("UITextSizeConstraint", { MaxTextSize = 17, Parent = short })
	local details = label({
		Position = UDim2.new(0, 16, 0, 78),
		Size = UDim2.new(1, -32, 1, -86),
		Text = "• " .. table.concat(lines, "\n• "),
		TextScaled = false,
		TextSize = 15,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Color3.fromRGB(220, 210, 255),
		Font = Enum.Font.GothamMedium,
		Parent = r,
	})
	details.Name = "Details"

	-- bouton de droite
	local text, color, onClick
	if owned then
		text, color = "✓ Activée", COLORS.green
		onClick = function() end
	elseif not GamePasses.isConfigured(pass) then
		if RunService:IsStudio() then
			text, color = "Tester\n(Studio, gratuit)", Color3.fromRGB(120, 80, 220)
			onClick = function()
				ui.act("TestPass", pass.key)
			end
		else
			text, color = "Bientôt", COLORS.gray
			onClick = function() end
		end
	elseif pass.key == "Lucky" and randomItemsRestricted then
		text, color = "Pas disponible\ndans ton pays", COLORS.gray
		onClick = function() end
	else
		local info = prices[pass.id]
		if info and not info.forSale then
			text, color = "Pas en vente", COLORS.gray
			onClick = function() end
		else
			local price = if info and info.price then info.price else pass.price
			text, color = `Voir l'offre\nR$ {price}`, Color3.fromRGB(40, 140, 200)
			onClick = function()
				MarketplaceService:PromptGamePassPurchase(player, pass.id)
			end
		end
	end
	button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(160, 58), Text = text, BackgroundColor3 = color, MaxText = 20 }, onClick).Parent = r

	-- Studio : on peut aussi retirer une gamepass de test pour comparer
	if owned and not GamePasses.isConfigured(pass) and RunService:IsStudio() then
		button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -176, 0, 10), Size = UDim2.fromOffset(70, 58), Text = "Retirer", BackgroundColor3 = COLORS.gray, MaxText = 16 }, function()
			ui.act("TestPass", pass.key)
		end).Parent = r
	end
	-- Auto Fusion : interrupteur
	if owned and pass.key == "AutoFusion" then
		local on = state.AutoFusionOn ~= false
		local hasFuser = state.Machines and state.Machines.Fuser
		button({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 72),
			Size = UDim2.fromOffset(160, 32),
			Text = if not hasFuser then "Fusionneur requis" elseif on then "🟢 Allumée" else "⚪ Arrêtée",
			BackgroundColor3 = if on then Color3.fromRGB(60, 160, 80) else COLORS.gray,
			MaxText = 16,
		}, function()
			ui.act("AutoFusion", not on)
		end).Parent = r
		details.Size = UDim2.new(1, -200, 1, -86)
	end
end

function PassShop.refresh()
	if not window then
		return
	end
	for _, c in window.list:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local count = 0
	for _, pass in GamePasses.List do
		if state and state.GamePasses and state.GamePasses[pass.key] then
			count += 1
		end
	end
	window.subtitle.Text = `Achats en Robux, une seule fois, gardés pour toujours.  Tu en as {count} / {#GamePasses.List}.`
	for i, pass in GamePasses.List do
		card(i, pass)
	end
	local note = ui.label({
		Size = UDim2.new(1, -10, 0, 40),
		Text = "Tout le jeu se joue sans rien acheter. Demande toujours à un parent avant d'utiliser des Robux.",
		TextColor3 = Color3.fromRGB(190, 180, 230),
		TextWrapped = true,
		LayoutOrder = #GamePasses.List + 1,
		Parent = window.list,
	})
	ui.new("UITextSizeConstraint", { MaxTextSize = 15, Parent = note })
end

function PassShop.setState(s)
	state = s
end

-- Nom doré « [VIP] » dans le chat pour les joueurs VIP
local function setupChatTag()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage)
		local source = message.TextSource
		if not source then
			return nil
		end
		local who = Players:GetPlayerByUserId(source.UserId)
		if not (who and who:GetAttribute("VIP")) then
			return nil
		end
		local props = Instance.new("TextChatMessageProperties")
		props.PrefixText = `<font color="#ffd740">[VIP]</font> <font color="#ffd740">{message.PrefixText}</font>`
		return props
	end
end

function PassShop.mount(w, helpers)
	window = w
	ui = helpers
	window.refresh = PassShop.refresh
	task.spawn(fetchPrices)
	task.spawn(function()
		local ok, policy = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if ok and policy then
			-- précaution : Lucky change des chances, on suit la règle des objets aléatoires payants du pays du joueur
			randomItemsRestricted = policy.ArePaidRandomItemsRestricted == true
		end
	end)
	local ok, err = pcall(setupChatTag)
	if not ok then
		warn("[PassShop] chat VIP : " .. tostring(err))
	end
end

return PassShop
