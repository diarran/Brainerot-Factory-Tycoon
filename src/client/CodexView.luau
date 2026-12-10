-- CodexView : l'intérieur de la fenêtre 📖 Brainropedia.
--
--   * en haut : barre de complétion (fiches découvertes / 4 000, en %), fiches mutées, bonus de revenus gagné
--   * onglet 📖 Fiches : on choisit un corps (20), puis on voit ses 20 têtes en cartes 3D.
--       - carte découverte : le Brainrot en couleur, bordure de sa meilleure rareté, 10 pastilles = les 10 accessoires
--       - carte jamais vue : SILHOUETTE noire et « ??? »
--     Clic sur une carte : la fiche détaillée (grand modèle 3D + les 10 accessoires, avec les versions mutées ☢)
--   * onglet 🎁 Récompenses : les paliers (Config/CodexRewards) à réclamer
--
-- Les modèles 3D sont les vrais Brainrots (modèles Blender, via BrainrotBuilder) dans des ViewportFrame.
-- Une silhouette = le même modèle, teinté en noir (ViewportFrame.ImageColor3) : aucune pièce en plus.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Brainrot.Catalog)
local Generator = require(Shared.Brainrot.BrainrotGenerator)
local Builder = require(Shared.Brainrot.BrainrotBuilder)
local Codex = require(Shared.Systems.Codex)
local Mutation = require(Shared.Systems.Mutation)
local CodexRewards = require(Shared.Config.CodexRewards)
local Format = require(Shared.Util.Format)

local CodexView = {}

local SILHOUETTE = Color3.fromRGB(12, 6, 30)
local CELL = "🔮"
local MUTATION_ORDER = { "ERROR", "NULL", "404" }

local ui: any -- outils de l'interface (Hud) : new, label, button, corner, stroke, COLORS, act, getCodex
local root: Frame
local state: any = nil
local entries: { [string]: any } = {} -- CodexId -> { Rarity, Mutated, Tags = { "ERROR", ... } }
local fetchedCount = -1
local selectedBody = Catalog.Bodies[1].id
local tab = "Fiches"
local detailHead: string? = nil
local detailAcc: string? = nil
local detailMutation: string? = nil
local buildToken = 0

-- éléments
local progressFill: Frame
local progressText: TextLabel
local tabButtons: { [string]: TextButton } = {}
local fichesPage: Frame
local rewardsPage: ScrollingFrame
local bodyStrip: ScrollingFrame
local grid: ScrollingFrame
local detail: Frame

---------------------------------------------------------------------------
-- Modèles 3D dans les vignettes
---------------------------------------------------------------------------
local STRIP_CLASSES = { "BillboardGui", "ParticleEmitter", "Fire", "Sparkles", "PointLight", "SpotLight", "SurfaceLight", "Highlight", "ProximityPrompt" }

local function stripForViewport(model: Model)
	for _, d in model:GetDescendants() do
		for _, class in STRIP_CLASSES do
			if d:IsA(class) then
				d:Destroy()
				break
			end
		end
	end
end

-- Affiche un Brainrot (corps, tête, accessoire) dans un ViewportFrame. discovered = false -> silhouette.
local function showModel(vp: ViewportFrame, bodyId: string, headId: string, accId: string, rarity: string?, mutation: string?, discovered: boolean)
	for _, c in vp:GetChildren() do
		if c:IsA("Model") or c:IsA("WorldModel") then
			c:Destroy()
		end
	end
	local data = {
		Id = "codex",
		Name = "",
		Level = 1,
		Rarity = if discovered and rarity then rarity else "Common",
		MutationLevel = if mutation then 1 else 0,
		Mutation = mutation,
		Instability = 0,
		BrainCoinPerSecond = 0,
		World = "Internet",
		Body = bodyId,
		Head = headId,
		Accessory = accId,
		Effect = "None",
		Color = "Natural",
		CodexId = Generator.codexId(bodyId, headId, accId),
		CreatedAt = 0,
	}
	local ok, model = pcall(Builder.build, data, CFrame.new())
	if not ok or not model then
		return
	end
	stripForViewport(model)
	model.Parent = vp

	local camera = vp.CurrentCamera
	if not camera then
		camera = Instance.new("Camera")
		camera.FieldOfView = 30
		camera.Parent = vp
		vp.CurrentCamera = camera
	end
	local cf, size = model:GetBoundingBox()
	local radius = math.max(size.X, size.Y, size.Z) * 0.62
	local distance = radius / math.tan(math.rad(camera.FieldOfView / 2))
	-- les Brainrots regardent vers -Z : caméra devant eux, un peu de côté et au-dessus (vue 3/4)
	local dir = Vector3.new(math.sin(math.rad(28)), 0.22, -math.cos(math.rad(28))).Unit
	camera.CFrame = CFrame.lookAt(cf.Position + dir * distance, cf.Position)
	vp.ImageColor3 = if discovered then Color3.new(1, 1, 1) else SILHOUETTE
end

local function makeViewport(props: { [string]: any }): ViewportFrame
	props.BackgroundColor3 = props.BackgroundColor3 or Color3.fromRGB(40, 28, 92)
	props.Ambient = Color3.fromRGB(170, 160, 200)
	props.LightColor = Color3.fromRGB(255, 245, 235)
	props.LightDirection = Vector3.new(-0.4, -1, 0.6)
	local vp = ui.new("ViewportFrame", props, { ui.corner(12) })
	return vp
end

---------------------------------------------------------------------------
-- Données
---------------------------------------------------------------------------
local function entryFor(bodyId: string, headId: string, accId: string)
	return entries[Generator.codexId(bodyId, headId, accId)]
end

local function bodyCount(bodyId: string): number
	local n = 0
	for id in entries do
		if string.sub(id, 1, #bodyId + 1) == bodyId .. ":" then
			n += 1
		end
	end
	return n
end

local function rarityColor(rarityId: string?): Color3
	local r = rarityId and Catalog.get("Rarity", rarityId)
	return if r then Color3.fromHex(r.color) else ui.COLORS.gray
end

local function pairName(body, head): string
	if head.id == body.id then
		return "Giga " .. body.name
	end
	return `{head.name} {body.name}`
end

---------------------------------------------------------------------------
-- Onglet Fiches : choix du corps + 20 cartes
---------------------------------------------------------------------------
local renderGrid: () -> ()
local renderDetail: () -> ()

local function renderBodies()
	for _, c in bodyStrip:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for i, body in Catalog.Bodies do
		local n = bodyCount(body.id)
		local total = #Catalog.Heads * #Catalog.Accessories
		local on = body.id == selectedBody
		local b = ui.button({
			Size = UDim2.fromOffset(112, 50),
			LayoutOrder = i,
			Text = `{body.name}\n{n}/{total}`,
			BackgroundColor3 = if on then ui.COLORS.yellow elseif n > 0 then ui.COLORS.panelLight else Color3.fromRGB(38, 30, 70),
			TextColor3 = if on then ui.COLORS.panel else ui.COLORS.white,
			MaxText = 18,
		}, function()
			selectedBody = body.id
			detailHead = nil
			renderBodies()
			renderGrid()
		end)
		if n == total then
			ui.stroke(ui.COLORS.green, 3).Parent = b
		end
		b.Parent = bodyStrip
	end
end

renderGrid = function()
	buildToken += 1
	local token = buildToken
	detail.Visible = false
	grid.Visible = true
	for _, c in grid:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local body = assert(Catalog.get("Body", selectedBody))
	local cards = {}
	for i, head in Catalog.Heads do
		-- meilleure fiche découverte pour ce corps + cette tête
		local best, bestAcc, found = nil, nil, 0
		local mutated = false
		for _, acc in Catalog.Accessories do
			local e = entryFor(body.id, head.id, acc.id)
			if e then
				found += 1
				mutated = mutated or e.Mutated == true
				if not best or Catalog.rarityRank(e.Rarity) > Catalog.rarityRank(best.Rarity) then
					best, bestAcc = e, acc.id
				end
			end
		end
		local discovered = best ~= nil
		local card = ui.button({
			LayoutOrder = i,
			Text = "",
			BackgroundColor3 = ui.COLORS.panelLight,
		}, function()
			detailHead = head.id
			detailAcc = bestAcc or Catalog.Accessories[1].id
			detailMutation = nil
			renderDetail()
		end)
		ui.stroke(if discovered then rarityColor(best.Rarity) else Color3.fromRGB(70, 60, 110), if discovered then 3 else 2).Parent = card
		card.Parent = grid
		local vp = makeViewport({ Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -54), Parent = card })
		ui.label({
			Position = UDim2.new(0, 6, 1, -46),
			Size = UDim2.new(1, -12, 0, 22),
			Text = if discovered then pairName(body, head) else "???",
			TextColor3 = if discovered then ui.COLORS.white else ui.COLORS.gray,
			Parent = card,
		})
		-- 10 pastilles = les 10 accessoires de cette tête
		local dots = ui.new("Frame", { Position = UDim2.new(0, 8, 1, -20), Size = UDim2.new(1, -16, 0, 12), BackgroundTransparency = 1, Parent = card }, {
			ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 3), HorizontalAlignment = Enum.HorizontalAlignment.Center }),
		})
		for k, acc in Catalog.Accessories do
			local e = entryFor(body.id, head.id, acc.id)
			ui.new("Frame", {
				Size = UDim2.fromOffset(9, 9),
				LayoutOrder = k,
				BackgroundColor3 = if e and e.Mutated then ui.COLORS.pink elseif e then rarityColor(e.Rarity) else Color3.fromRGB(70, 60, 110),
				Parent = dots,
			}, { ui.corner(5) })
		end
		if mutated then
			ui.label({ Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(26, 26), Text = "☢", TextColor3 = ui.COLORS.pink, Parent = card })
		end
		if found > 0 then
			ui.label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6), Size = UDim2.fromOffset(44, 20), Text = `{found}/10`, TextColor3 = ui.COLORS.yellow, Parent = card })
		end
		table.insert(cards, { vp = vp, head = head.id, acc = bestAcc or Catalog.Accessories[1].id, rarity = best and best.Rarity, discovered = discovered })
	end
	-- construction des modèles 3D petit à petit (pas de gros ralentissement à l'ouverture)
	task.spawn(function()
		for i, c in cards do
			if token ~= buildToken or not root.Visible then
				return
			end
			showModel(c.vp, body.id, c.head, c.acc, c.rarity, nil, c.discovered)
			if i % 3 == 0 then
				RunService.Heartbeat:Wait()
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Fiche détaillée : un corps + une tête, ses 10 accessoires
---------------------------------------------------------------------------
local detailVp: ViewportFrame
local detailName: TextLabel
local detailInfo: TextLabel
local detailList: ScrollingFrame
local detailMutBar: Frame

renderDetail = function()
	if not detailHead then
		return
	end
	grid.Visible = false
	detail.Visible = true
	local body = assert(Catalog.get("Body", selectedBody))
	local head = assert(Catalog.get("Head", detailHead))
	local acc = assert(Catalog.get("Accessory", detailAcc or Catalog.Accessories[1].id))
	local e = entryFor(body.id, head.id, acc.id)
	local discovered = e ~= nil
	local tags = (e and e.Tags) or {}
	if detailMutation and not table.find(tags, detailMutation) then
		detailMutation = nil
	end

	showModel(detailVp, body.id, head.id, acc.id, e and e.Rarity, detailMutation, discovered)
	detailName.Text = if discovered then Generator.makeName(body, head, acc, detailMutation) else "??? (pas encore découvert)"
	detailName.TextColor3 = if detailMutation then Color3.fromHex(Mutation.Info[detailMutation].color) else ui.COLORS.white
	if discovered then
		local r = Catalog.get("Rarity", e.Rarity)
		detailInfo.Text = `Meilleure rareté : <font color="#{rarityColor(e.Rarity):ToHex()}">{r and r.name or e.Rarity}</font>`
			.. (if e.Mutated then "   ·   <font color=\"#ff3fb4\">☢ fiche mutée</font>" else "")
	else
		detailInfo.Text = "Fusionne ou génère des Brainrots pour la trouver !"
	end

	-- boutons « version mutée » (seulement celles déjà obtenues)
	for _, c in detailMutBar:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	if #tags > 0 then
		local function mutButton(order: number, text: string, tag: string?, color: Color3)
			local on = detailMutation == tag
			local b = ui.button({ Size = UDim2.fromOffset(86, 34), LayoutOrder = order, Text = text, BackgroundColor3 = if on then color else ui.COLORS.panelLight, MaxText = 16 }, function()
				detailMutation = tag
				renderDetail()
			end)
			ui.stroke(color, 2).Parent = b
			b.Parent = detailMutBar
		end
		mutButton(0, "Normal", nil, ui.COLORS.cyan)
		for i, tag in MUTATION_ORDER do
			if table.find(tags, tag) then
				mutButton(i, "☢ " .. tag, tag, Color3.fromHex(Mutation.Info[tag].color))
			end
		end
	end

	-- les 10 accessoires
	for _, c in detailList:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for i, a in Catalog.Accessories do
		local ae = entryFor(body.id, head.id, a.id)
		local on = a.id == acc.id
		local rowButton = ui.button({
			Size = UDim2.new(1, -8, 0, 40),
			LayoutOrder = i,
			Text = "",
			BackgroundColor3 = if on then Color3.fromRGB(80, 60, 150) else ui.COLORS.panelLight,
		}, function()
			detailAcc = a.id
			detailMutation = nil
			renderDetail()
		end)
		ui.stroke(if ae then rarityColor(ae.Rarity) else Color3.fromRGB(70, 60, 110), 2).Parent = rowButton
		rowButton.Parent = detailList
		local nameText = if ae then a.name else "???"
		local l = ui.label({ Position = UDim2.fromOffset(10, 6), Size = UDim2.new(0.55, -10, 1, -12), Text = nameText, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = if ae then ui.COLORS.white else ui.COLORS.gray, Parent = rowButton })
		ui.new("UITextSizeConstraint", { MaxTextSize = 18, Parent = l })
		local right = ""
		if ae then
			local r = Catalog.get("Rarity", ae.Rarity)
			right = r and r.name or ae.Rarity
			if ae.Tags and #ae.Tags > 0 then
				right = "☢ " .. right
			end
		end
		local rl = ui.label({ Position = UDim2.new(0.55, 0, 0, 6), Size = UDim2.new(0.45, -10, 1, -12), Text = right, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = if ae and ae.Mutated then ui.COLORS.pink elseif ae then rarityColor(ae.Rarity) else ui.COLORS.gray, Parent = rowButton })
		ui.new("UITextSizeConstraint", { MaxTextSize = 16, Parent = rl })
	end
end

---------------------------------------------------------------------------
-- Onglet Récompenses
---------------------------------------------------------------------------
local function renderRewards()
	for _, c in rewardsPage:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	if not state then
		return
	end
	local counts = { Fiches = state.CodexCount or 0, Mutees = state.CodexMutated or 0 }
	local claimed = state.CodexRewards or {}
	for i, tier in CodexRewards.List do
		local have = counts[tier.kind]
		local done = claimed[tier.id] == true
		local ready = not done and have >= tier.goal
		local accent = if done then ui.COLORS.green elseif ready then ui.COLORS.yellow elseif tier.kind == "Mutees" then ui.COLORS.pink else ui.COLORS.cyan
		local r = ui.new("Frame", { Size = UDim2.new(1, -10, 0, 74), BackgroundColor3 = ui.COLORS.panelLight, LayoutOrder = i, Parent = rewardsPage }, { ui.corner(14), ui.stroke(accent, 2) })
		ui.label({ Position = UDim2.fromOffset(8, 10), Size = UDim2.fromOffset(50, 50), Text = if tier.kind == "Mutees" then "☢" else "📖", Parent = r })
		local what = if tier.kind == "Mutees"
			then (if tier.goal > 1 then `{tier.goal} fiches mutées` else "1 fiche mutée")
			else `{Format.short(tier.goal)} fiches ({Codex.percentText(tier.goal)})`
		local t = ui.label({ Position = UDim2.fromOffset(64, 6), Size = UDim2.new(1, -230, 0, 26), Text = what .. (if tier.title then `  ·  « {tier.title} »` else ""), TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		ui.new("UITextSizeConstraint", { MaxTextSize = 20, Parent = t })
		local g = ui.label({ Position = UDim2.fromOffset(64, 32), Size = UDim2.new(1, -230, 0, 18), Text = `{CELL} +{tier.cells}   ·   💰 +{math.floor(tier.income * 100 + 0.5)} % de revenus pour toujours`, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 160, 230), Parent = r })
		ui.new("UITextSizeConstraint", { MaxTextSize = 16, Parent = g })
		-- barre de progression
		local bar = ui.new("Frame", { Position = UDim2.fromOffset(64, 56), Size = UDim2.new(1, -230, 0, 10), BackgroundColor3 = Color3.fromRGB(70, 60, 110), Parent = r }, { ui.corner(5) })
		ui.new("Frame", { Size = UDim2.fromScale(math.clamp(have / tier.goal, 0, 1), 1), BackgroundColor3 = accent, Parent = bar }, { ui.corner(5) })
		local text, color
		if done then
			text, color = "✓ Réclamé", ui.COLORS.green
		elseif ready then
			text, color = "🎁 Réclamer !", Color3.fromRGB(60, 190, 60)
		else
			text, color = `{Format.short(have)} / {Format.short(tier.goal)}`, ui.COLORS.gray
		end
		ui.button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(150, 54), Text = text, BackgroundColor3 = color, MaxText = 20 }, function()
			if ready then
				ui.act("ClaimCodex", tier.id)
			end
		end).Parent = r
	end
end

---------------------------------------------------------------------------
-- En-tête + onglets
---------------------------------------------------------------------------
local function renderHeader()
	if not state then
		return
	end
	local count, total = state.CodexCount or 0, state.CodexTotal or Codex.total()
	progressFill.Size = UDim2.fromScale(math.clamp(count / total, 0, 1), 1)
	progressText.Text = `{count} / {Format.short(total)} fiches  ·  {Codex.percentText(count)}`
	local claimable = state.CodexClaimable or 0
	tabButtons.Rewards.Text = if claimable > 0 then `🎁 Récompenses ({claimable})` else "🎁 Récompenses"
	tabButtons.Rewards.BackgroundColor3 = if tab == "Rewards" then ui.COLORS.yellow elseif claimable > 0 then Color3.fromRGB(60, 190, 60) else ui.COLORS.panelLight
	tabButtons.Fiches.BackgroundColor3 = if tab == "Fiches" then ui.COLORS.yellow else ui.COLORS.panelLight
	tabButtons.Fiches.TextColor3 = if tab == "Fiches" then ui.COLORS.panel else ui.COLORS.white
	tabButtons.Rewards.TextColor3 = if tab == "Rewards" then ui.COLORS.panel else ui.COLORS.white
end

local function showTab(name: string)
	tab = name
	fichesPage.Visible = name == "Fiches"
	rewardsPage.Visible = name == "Rewards"
	renderHeader()
	if name == "Rewards" then
		renderRewards()
	end
end

-- Recharge la liste des fiches depuis le serveur, puis redessine
local lastFetch = 0
local fetchQueued = false
local function fetchAndRender()
	-- pas plus d'une fois toutes les 4 s (les fiches peuvent arriver très vite)
	local wait = 4 - (os.clock() - lastFetch)
	if wait > 0 then
		if not fetchQueued then
			fetchQueued = true
			task.delay(wait, function()
				fetchQueued = false
				if root.Visible then
					fetchAndRender()
				end
			end)
		end
		return
	end
	lastFetch = os.clock()
	task.spawn(function()
		local ok, list = pcall(function()
			return ui.getCodex:InvokeServer()
		end)
		if not ok or type(list) ~= "table" or not root.Visible then
			return
		end
		entries = {}
		for _, e in list do
			entries[e.Id] = e
		end
		fetchedCount = state and state.CodexCount or #list
		renderBodies()
		if detail.Visible and detailHead then
			renderDetail()
		else
			renderGrid()
		end
	end)
end

---------------------------------------------------------------------------
-- API pour le Hud
---------------------------------------------------------------------------
-- window = fenêtre créée par le Hud (frame, subtitle, list) ; tools = petits constructeurs du Hud
function CodexView.mount(window: any, tools: any)
	ui = tools
	root = window.frame
	window.list.Visible = false
	local C = ui.COLORS

	-- barre de complétion
	local bar = ui.new("Frame", { Position = UDim2.new(0, 16, 0, 82), Size = UDim2.new(1, -32, 0, 22), BackgroundColor3 = Color3.fromRGB(70, 60, 110), Parent = root }, { ui.corner(11) })
	progressFill = ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.yellow, Parent = bar }, { ui.corner(11) })
	progressText = ui.label({ Size = UDim2.fromScale(1, 1), Text = "", TextColor3 = C.white, TextStrokeTransparency = 0.4, ZIndex = 2, Parent = bar })

	-- onglets
	local tabs = ui.new("Frame", { Position = UDim2.new(0, 16, 0, 110), Size = UDim2.new(1, -32, 0, 40), BackgroundTransparency = 1, Parent = root }, {
		ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10) }),
	})
	tabButtons.Fiches = ui.button({ Size = UDim2.new(0.5, -5, 1, 0), Text = "📖 Fiches", BackgroundColor3 = C.yellow, MaxText = 22 }, function()
		showTab("Fiches")
	end)
	tabButtons.Fiches.Parent = tabs
	tabButtons.Rewards = ui.button({ Size = UDim2.new(0.5, -5, 1, 0), Text = "🎁 Récompenses", BackgroundColor3 = C.panelLight, MaxText = 22 }, function()
		showTab("Rewards")
	end)
	tabButtons.Rewards.Parent = tabs

	-- page Fiches
	fichesPage = ui.new("Frame", { Position = UDim2.new(0, 12, 0, 158), Size = UDim2.new(1, -24, 1, -168), BackgroundTransparency = 1, Parent = root })
	bodyStrip = ui.new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 0, 62),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = C.yellow,
		ScrollingDirection = Enum.ScrollingDirection.X,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		Parent = fichesPage,
	}, { ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })
	grid = ui.new("ScrollingFrame", {
		Position = UDim2.new(0, 0, 0, 68),
		Size = UDim2.new(1, 0, 1, -68),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = C.yellow,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = fichesPage,
	}, {
		ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(132, 162), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }),
		ui.new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8) }),
	})

	-- fiche détaillée (à la place de la grille)
	detail = ui.new("Frame", { Position = UDim2.new(0, 0, 0, 68), Size = UDim2.new(1, 0, 1, -68), BackgroundTransparency = 1, Visible = false, Parent = fichesPage })
	ui.button({ Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(110, 36), Text = "← Retour", BackgroundColor3 = C.gray, MaxText = 18 }, function()
		detailHead = nil
		renderGrid()
	end).Parent = detail
	detailVp = makeViewport({ Position = UDim2.fromOffset(0, 42), Size = UDim2.new(0.48, -6, 1, -130), Parent = detail })
	detailName = ui.label({ Position = UDim2.new(0, 0, 1, -84), Size = UDim2.new(0.48, -6, 0, 30), Text = "", Parent = detail })
	detailInfo = ui.label({ Position = UDim2.new(0, 0, 1, -52), Size = UDim2.new(0.48, -6, 0, 20), Text = "", RichText = true, TextColor3 = C.white, Parent = detail })
	detailMutBar = ui.new("Frame", { Position = UDim2.new(0, 0, 1, -28), Size = UDim2.new(0.48, -6, 0, 28), BackgroundTransparency = 1, Parent = detail }, {
		ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
		ui.new("UIScale", { Scale = 0.8 }),
	})
	detailList = ui.new("ScrollingFrame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0.52, -6, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = C.yellow,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = detail,
	}, { ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })

	-- page Récompenses
	rewardsPage = ui.new("ScrollingFrame", {
		Position = UDim2.new(0, 12, 0, 158),
		Size = UDim2.new(1, -24, 1, -168),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = C.yellow,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = root,
	}, { ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
end

-- Sous-titre de la fenêtre : fiches mutées + bonus gagné
local function subtitleText(): string
	local bonus = math.floor(((state.CodexBonus or 1) - 1) * 100 + 0.5)
	return `☢ Fiches mutées : {state.CodexMutated or 0}   ·   💰 Bonus Brainropedia : +{bonus} % de revenus`
end

-- Ouverture de la fenêtre
function CodexView.open(window: any)
	if not state then
		return
	end
	window.subtitle.Text = subtitleText()
	showTab(tab)
	fetchAndRender()
end

-- Nouvel état du serveur (fenêtre ouverte ou non)
function CodexView.setState(s: any, window: any)
	state = s
	if not root or not root.Visible then
		return
	end
	window.subtitle.Text = subtitleText()
	renderHeader()
	if tab == "Rewards" then
		renderRewards()
	end
	if (s.CodexCount or 0) ~= fetchedCount then
		fetchAndRender() -- nouvelle fiche pendant que la fenêtre est ouverte
	end
end

return CodexView
