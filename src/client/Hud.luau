-- Hud : l'interface du joueur (construite par code, pas d'images à importer).
--   * en haut : BrainCoins + revenu par seconde
--   * à côté : Brain Cells (monnaie définitive du Rebirth)
--   * à gauche : boutons Usine, Mes Brainrots, Fusion, Mutation, Brainropedia, Améliorations, Rebirth, Boutique, Mon usine
--   * fenêtres : boutique des machines, liste des Brainrots (vente), Fusionneur, Chambre de mutation, Brainropedia,
--                tableau d'améliorations (Joueur / Brainrots), portail New Reality (Rebirth)
--   * grande annonce quand une nouvelle créature sort d'une machine
--   * messages : petites bulles sous les BrainCoins

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Brainrot.Catalog)
local Machines = require(Shared.Config.Machines)
local Economy = require(Shared.Systems.Economy)
local Fusion = require(Shared.Systems.Fusion)
local Mutation = require(Shared.Systems.Mutation)
local Rebirth = require(Shared.Systems.Rebirth)
local Upgrades = require(Shared.Config.Upgrades)
local Format = require(Shared.Util.Format)

local CodexView = require(script.Parent:WaitForChild("CodexView"))
local PassShop = require(script.Parent:WaitForChild("PassShop"))
local GamePasses = require(Shared.Config.GamePasses)

local player = Players.LocalPlayer

local COLORS = {
	panel = Color3.fromRGB(29, 18, 64),
	panelLight = Color3.fromRGB(48, 32, 98),
	pink = Color3.fromRGB(255, 63, 180),
	cyan = Color3.fromRGB(34, 228, 255),
	yellow = Color3.fromRGB(255, 225, 77),
	green = Color3.fromRGB(80, 220, 110),
	red = Color3.fromRGB(255, 80, 100),
	gray = Color3.fromRGB(120, 110, 150),
	white = Color3.new(1, 1, 1),
}
local FONT = Enum.Font.FredokaOne

local Hud = {}

local state: any = nil
local displayedCoins = 0
local targetCoins = 0
local income = 0
local request: RemoteFunction
local getCodex: RemoteFunction

---------------------------------------------------------------------------
-- Petits constructeurs
---------------------------------------------------------------------------
local function new(class: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	local kids: { Instance } = children or {}
	for _, c in kids do
		c.Parent = inst
	end
	inst.Parent = props.Parent
	return inst
end

local function corner(r: number): UICorner
	return new("UICorner", { CornerRadius = UDim.new(0, r) })
end

local function stroke(color: Color3, thickness: number): UIStroke
	return new("UIStroke", { Color = color, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function label(props: { [string]: any }): TextLabel
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or COLORS.white
	props.TextScaled = if props.TextScaled == nil then true else props.TextScaled
	return new("TextLabel", props)
end

local function button(props: { [string]: any }, onClick: () -> ()): TextButton
	local maxText = props.MaxText or 26
	props.MaxText = nil
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or COLORS.white
	props.TextScaled = true
	props.AutoButtonColor = true
	local b = new("TextButton", props, { corner(12), new("UITextSizeConstraint", { MaxTextSize = maxText }) })
	b.Activated:Connect(onClick)
	return b
end

---------------------------------------------------------------------------
-- Écran
---------------------------------------------------------------------------
local gui = new("ScreenGui", {
	Name = "BrainrotHud",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

-- BrainCoins
local coinBox = new("Frame", {
	Name = "Coins",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 8),
	Size = UDim2.fromOffset(300, 74),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.1,
	Parent = gui,
}, { corner(20), stroke(COLORS.yellow, 3) })
local coinText = label({ Position = UDim2.new(0, 10, 0, 4), Size = UDim2.new(1, -20, 0, 42), Text = "🧠 0", TextColor3 = COLORS.yellow, Parent = coinBox })
local incomeText = label({ Position = UDim2.new(0, 10, 0, 46), Size = UDim2.new(1, -20, 0, 22), Text = "+0 / s", TextColor3 = COLORS.green, Parent = coinBox })

-- Brain Cells (gagnées au Rebirth, gardées pour toujours)
local CELL = "🔮"
local cellBox = new("Frame", {
	Name = "BrainCells",
	AnchorPoint = Vector2.new(0, 0),
	Position = UDim2.new(0.5, 158, 0, 8),
	Size = UDim2.fromOffset(120, 44),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.1,
	Visible = false,
	Parent = gui,
}, { corner(16), stroke(COLORS.pink, 3) })
local cellText = label({ Position = UDim2.new(0, 8, 0, 4), Size = UDim2.new(1, -16, 1, -8), Text = CELL .. " 0", TextColor3 = Color3.fromRGB(255, 160, 230), Parent = cellBox })

-- Messages
local toastList = new("Frame", {
	Name = "Toasts",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 90),
	Size = UDim2.new(0.6, 0, 0, 300),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
	new("UISizeConstraint", { MaxSize = Vector2.new(560, 300) }),
})

local toastOrder = 0
local TOAST_COLORS = { success = COLORS.green, error = COLORS.red, rare = COLORS.yellow, codex = COLORS.cyan, tip = COLORS.pink, info = COLORS.white }
function Hud.toast(text: string, kind: string?)
	toastOrder += 1
	local color = TOAST_COLORS[kind or "info"] or COLORS.white
	local frame = new("Frame", {
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0.1,
		LayoutOrder = toastOrder,
		Parent = toastList,
	}, { corner(14), stroke(color, 2) })
	local l = label({ Position = UDim2.new(0, 12, 0, 4), Size = UDim2.new(1, -24, 1, -8), Text = text, TextColor3 = color, Parent = frame })
	new("UITextSizeConstraint", { MaxTextSize = 22, Parent = l })
	local children = toastList:GetChildren()
	local frames = {}
	for _, c in children do
		if c:IsA("Frame") then
			table.insert(frames, c)
		end
	end
	if #frames > 4 then
		table.sort(frames, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		frames[1]:Destroy()
	end
	task.delay(if kind == "tip" then 7 else 4, function()
		if frame.Parent then
			TweenService:Create(frame, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			task.wait(0.45)
			frame:Destroy()
		end
	end)
end

---------------------------------------------------------------------------
-- Fenêtres
---------------------------------------------------------------------------
local windows = {}

local function makeWindow(name: string, title: string, accent: Color3)
	local frame = new("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.55),
		Size = UDim2.fromScale(0.9, 0.72),
		BackgroundColor3 = COLORS.panel,
		Visible = false,
		Parent = gui,
	}, { corner(22), stroke(accent, 4), new("UISizeConstraint", { MaxSize = Vector2.new(620, 520) }) })
	label({ Position = UDim2.new(0, 20, 0, 10), Size = UDim2.new(1, -90, 0, 40), Text = title, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = accent, Parent = frame })
	button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 10), Size = UDim2.fromOffset(44, 44), Text = "X", BackgroundColor3 = COLORS.red }, function()
		frame.Visible = false
	end).Parent = frame
	local subtitle = label({ Position = UDim2.new(0, 20, 0, 52), Size = UDim2.new(1, -40, 0, 24), Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.white, Parent = frame })
	local list = new("ScrollingFrame", {
		Position = UDim2.new(0, 12, 0, 84),
		Size = UDim2.new(1, -24, 1, -96),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = accent,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = frame,
	}, { new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local w = { frame = frame, list = list, subtitle = subtitle, refresh = function() end }
	windows[name] = w
	return w
end

local function clearList(list: ScrollingFrame)
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function row(list: ScrollingFrame, order: number, accent: Color3): Frame
	return new("Frame", {
		Size = UDim2.new(1, -10, 0, 78),
		BackgroundColor3 = COLORS.panelLight,
		LayoutOrder = order,
		Parent = list,
	}, { corner(14), stroke(accent, 2) })
end

local detailText: (any) -> string

local function act(action: string, arg: any)
	task.spawn(function()
		local ok, result = pcall(function()
			return request:InvokeServer(action, arg)
		end)
		if ok and result and not result.ok and result.message and action ~= "Buy" then
			Hud.toast(result.message, "error")
		end
	end)
end

-- « Niv. 3 · ☢ 50 % · +12 / s »
detailText = function(b): string
	local parts = {}
	if (b.Level or 1) > 1 then
		table.insert(parts, `Niv. {b.Level}`)
	end
	if b.Mutation then
		table.insert(parts, if (b.MutationLevel or 1) > 1 then `{b.Mutation} x{b.MutationLevel}` else b.Mutation)
	end
	if (b.Instability or 0) > 0 then
		table.insert(parts, `☢ {b.Instability} %`)
	end
	table.insert(parts, `+{Format.short(b.BrainCoinPerSecond)} / s`)
	return table.concat(parts, "  ·  ")
end

-- Petite jauge d'Instabilité (0 -> 100 %) dans une ligne
local function instabilityBar(parent: Instance, position: UDim2, size: UDim2, value: number)
	local back = new("Frame", { Position = position, Size = size, BackgroundColor3 = Color3.fromRGB(20, 12, 44), Parent = parent }, { corner(8) })
	local ready = value >= Mutation.Threshold
	new("Frame", {
		Size = UDim2.fromScale(math.clamp(value / 100, 0, 1), 1),
		BackgroundColor3 = if ready then COLORS.pink else Color3.fromRGB(255, 160, 60),
		Parent = back,
	}, { corner(8) })
	return back
end

-- Boutique des machines
local shop = makeWindow("Shop", "🏭 Usine", COLORS.cyan)
shop.refresh = function()
	if not state then
		return
	end
	clearList(shop.list)
	shop.subtitle.Text = "Débloque les machines dans l'ordre (ou marche sur les boutons au sol)."
	local profileLike = { Machines = state.Machines, BrainCoins = targetCoins, GamePasses = state.GamePasses or {} }
	local nextRank = Economy.highestRank(profileLike) + 1
	for _, m in Machines.List do
		local owned = state.Machines[m.id] == true
		local accent = if owned then COLORS.green elseif m.available then COLORS.cyan else COLORS.gray
		local r = row(shop.list, m.rank, accent)
		label({ Position = UDim2.new(0, 12, 0, 8), Size = UDim2.new(0, 56, 0, 56), Text = tostring(m.rank), TextColor3 = accent, Parent = r })
		label({ Position = UDim2.new(0, 76, 0, 8), Size = UDim2.new(1, -250, 0, 30), Text = m.name, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		local d = label({ Position = UDim2.new(0, 76, 0, 40), Size = UDim2.new(1, -250, 0, 30), Text = m.description, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(200, 190, 240), Font = Enum.Font.Gotham, TextWrapped = true, Parent = r })
		new("UITextSizeConstraint", { MaxTextSize = 14, Parent = d })
		local text, color, enabled
		if owned then
			text, color, enabled = "✓ Possédé", COLORS.green, false
		elseif not m.available then
			text, color, enabled = "Bientôt", COLORS.gray, false
		elseif m.rank > nextRank then
			text, color, enabled = "🔒 Verrouillé", COLORS.gray, false
		else
			local affordable = targetCoins >= m.cost
			text, color, enabled = `Acheter\n🧠 {Format.short(m.cost)}`, if affordable then COLORS.green else COLORS.red, true
		end
		local b = button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(150, 58), Text = text, BackgroundColor3 = color, MaxText = 20 }, function()
			if enabled then
				act("Buy", m.id)
			end
		end)
		b.Parent = r
	end
end

-- Mes Brainrots
local inventory = makeWindow("Inventory", "👾 Mes Brainrots", COLORS.pink)
inventory.refresh = function()
	if not state then
		return
	end
	clearList(inventory.list)
	inventory.subtitle.Text = `Atelier : {#state.Brainrots} / {state.Slots} places  ·  +{Format.short(state.Income)} BrainCoins / s`
	local sorted = table.clone(state.Brainrots)
	table.sort(sorted, function(a, b)
		return a.BrainCoinPerSecond > b.BrainCoinPerSecond
	end)
	if #sorted == 0 then
		label({ Size = UDim2.new(1, 0, 0, 40), Text = "Aucun Brainrot pour l'instant : va voir ton générateur !", Parent = inventory.list })
	end
	for i, b in sorted do
		local rarity = Catalog.get("Rarity", b.Rarity)
		local color = if rarity then Color3.fromHex(rarity.color) else COLORS.white
		local r = row(inventory.list, i, color)
		label({ Position = UDim2.new(0, 14, 0, 8), Size = UDim2.new(1, -200, 0, 32), Text = b.Name, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		label({
			Position = UDim2.new(0, 14, 0, 42),
			Size = UDim2.new(1, -200, 0, 26),
			Text = `{rarity and rarity.name or b.Rarity}  ·  {detailText(b)}`,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = color,
			Parent = r,
		})
		button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(160, 58), Text = `Vendre\n+{Format.short(b.SellPrice)}`, BackgroundColor3 = COLORS.pink, MaxText = 20 }, function()
			act("Sell", b.Id)
		end).Parent = r
	end
end

-- Fusionneur : on coche 2 ou 3 Brainrots, on voit le coût et l'Instabilité, puis « Fusionner ! »
local fusion = makeWindow("Fusion", "🧬 Fusionneur", COLORS.pink)
local selected: { string } = {}
fusion.list.Size = UDim2.new(1, -24, 1, -170)
local fuseBar = new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 12, 1, -12),
	Size = UDim2.new(1, -24, 0, 68),
	BackgroundColor3 = COLORS.panelLight,
	Parent = fusion.frame,
}, { corner(14), stroke(COLORS.pink, 2) })
local fuseInfo = label({ Position = UDim2.new(0, 12, 0, 6), Size = UDim2.new(1, -230, 1, -12), Text = "", TextXAlignment = Enum.TextXAlignment.Left, RichText = true, Parent = fuseBar })
new("UITextSizeConstraint", { MaxTextSize = 18, Parent = fuseInfo })
local fuseButton = button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(200, 54), Text = "Fusionner !", BackgroundColor3 = COLORS.gray, MaxText = 24 }, function()
	if not state or #selected < Fusion.MinInputs or state.Busy then
		return
	end
	local ids = table.clone(selected)
	table.clear(selected)
	fusion.frame.Visible = false
	act("Fuse", ids)
end)
fuseButton.Parent = fuseBar

local function findBrainrot(id: string)
	for _, b in state.Brainrots do
		if b.Id == id then
			return b
		end
	end
	return nil
end

fusion.refresh = function()
	if not state then
		return
	end
	clearList(fusion.list)
	-- on oublie les Brainrots vendus / déjà fusionnés
	for i = #selected, 1, -1 do
		if not findBrainrot(selected[i]) then
			table.remove(selected, i)
		end
	end
	if not state.Machines.Fuser then
		fusion.subtitle.Text = "Débloque le Fusionneur (rang 4) dans l'Usine pour fusionner tes Brainrots."
	else
		fusion.subtitle.Text = `Choisis 2 ou 3 Brainrots ({#selected} / 3). La créature prend un morceau de chacun !`
	end
	local chosen = {}
	for _, id in selected do
		table.insert(chosen, findBrainrot(id))
	end
	if #chosen >= Fusion.MinInputs then
		local cost = Fusion.cost(chosen)
		local chance = math.floor(Fusion.upgradeChance(chosen, 1) * 100 + 0.5)
		local level = 0
		for _, b in chosen do
			level += b.Level or 1
		end
		local costColor = if targetCoins >= cost then "#7dff7a" else "#ff6070"
		fuseInfo.Text = `Coût : <font color="{costColor}">🧠 {Format.short(cost)}</font>   Niv. {level}\n`
			.. `☢ Instabilité → {Fusion.instabilityFor(chosen)} %   ⭐ Rareté + : {chance} %`
		fuseButton.BackgroundColor3 = if targetCoins >= cost and not state.Busy then COLORS.green else COLORS.gray
	else
		fuseInfo.Text = "Touche les Brainrots à mélanger.\nPlus ils sont rares, plus la fusion est chère !"
		fuseButton.BackgroundColor3 = COLORS.gray
	end

	local sorted = table.clone(state.Brainrots)
	table.sort(sorted, function(a, b)
		return a.BrainCoinPerSecond > b.BrainCoinPerSecond
	end)
	if #sorted < 2 then
		label({ Size = UDim2.new(1, 0, 0, 40), Text = "Il te faut au moins 2 Brainrots dans l'atelier.", Parent = fusion.list })
	end
	for i, b in sorted do
		local rarity = Catalog.get("Rarity", b.Rarity)
		local color = if rarity then Color3.fromHex(rarity.color) else COLORS.white
		local isOn = table.find(selected, b.Id) ~= nil
		local r = row(fusion.list, i, if isOn then COLORS.pink else color)
		if isOn then
			r.BackgroundColor3 = Color3.fromRGB(110, 40, 120)
		end
		label({ Position = UDim2.new(0, 14, 0, 6), Size = UDim2.new(1, -150, 0, 30), Text = b.Name, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		label({ Position = UDim2.new(0, 14, 0, 36), Size = UDim2.new(1, -150, 0, 20), Text = `{rarity and rarity.name or b.Rarity}  ·  {detailText(b)}`, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color, Parent = r })
		instabilityBar(r, UDim2.new(0, 14, 0, 60), UDim2.new(1, -150, 0, 8), b.Instability or 0)
		button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(120, 54), Text = if isOn then "✓ Choisi" else "Choisir", BackgroundColor3 = if isOn then COLORS.pink else COLORS.gray, MaxText = 20 }, function()
			local at = table.find(selected, b.Id)
			if at then
				table.remove(selected, at)
			elseif #selected < Fusion.MaxInputs then
				table.insert(selected, b.Id)
			else
				Hud.toast("3 Brainrots maximum par fusion", "error")
			end
			fusion.refresh()
		end).Parent = r
	end
end

-- Chambre de mutation : les Brainrots instables à 100 % peuvent muter
local mutation = makeWindow("Mutation", "☢️ Chambre de mutation", Color3.fromRGB(120, 255, 90))
mutation.refresh = function()
	if not state then
		return
	end
	clearList(mutation.list)
	if not state.Machines.MutationChamber then
		mutation.subtitle.Text = "Débloque la Chambre de mutation (rang 6) dans l'Usine."
	else
		mutation.subtitle.Text = "À 100 % d'Instabilité, un Brainrot peut muter : ERROR, NULL ou 404, revenu x2 !"
	end
	local list = {}
	for _, b in state.Brainrots do
		if (b.Instability or 0) > 0 or b.Mutation then
			table.insert(list, b)
		end
	end
	table.sort(list, function(a, b)
		return (a.Instability or 0) > (b.Instability or 0)
	end)
	if #list == 0 then
		label({ Size = UDim2.new(1, 0, 0, 60), Text = "Aucun Brainrot instable. Chaque fusion ajoute de l'Instabilité : 10 → 25 → 50 → 100 % !", TextWrapped = true, Parent = mutation.list })
	end
	for i, b in list do
		local ready = Mutation.isReady(b)
		local tagInfo = b.Mutation and Mutation.Info[b.Mutation]
		local color = if tagInfo then Color3.fromHex(tagInfo.color) elseif ready then COLORS.pink else Color3.fromRGB(255, 160, 60)
		local r = row(mutation.list, i, color)
		label({ Position = UDim2.new(0, 14, 0, 6), Size = UDim2.new(1, -190, 0, 30), Text = b.Name, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = if tagInfo then color else COLORS.white, Parent = r })
		label({ Position = UDim2.new(0, 14, 0, 36), Size = UDim2.new(1, -190, 0, 20), Text = detailText(b), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color, Parent = r })
		instabilityBar(r, UDim2.new(0, 14, 0, 60), UDim2.new(1, -190, 0, 8), b.Instability or 0)
		local canMutate = ready and state.Machines.MutationChamber and not state.Busy
		button({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(160, 54),
			Text = if ready then "☢ Muter !" else `{b.Instability or 0} %`,
			BackgroundColor3 = if canMutate then COLORS.green else COLORS.gray,
			MaxText = 22,
		}, function()
			if canMutate then
				mutation.frame.Visible = false
				act("Mutate", b.Id)
			elseif ready then
				Hud.toast("Débloque d'abord la Chambre de mutation (rang 6)", "error")
			else
				Hud.toast("Fusionne-le encore pour atteindre 100 % d'Instabilité", "info")
			end
		end).Parent = r
	end
end

-- Brainropedia (contenu dans CodexView : fiches en 3D, silhouettes, récompenses de palier)
local codex = makeWindow("Codex", "📖 Brainropedia", COLORS.yellow)
do
	local limit = codex.frame:FindFirstChildOfClass("UISizeConstraint")
	if limit then
		limit.MaxSize = Vector2.new(760, 600)
	end
	-- téléphone en paysage : tout le contenu est réduit pour que les cartes 3D gardent de la place
	local codexScale = new("UIScale", { Parent = codex.frame })
	local function fitCodex()
		local camera = workspace.CurrentCamera
		local height = if camera then camera.ViewportSize.Y else 600
		local scale = math.clamp(height / 640, 0.6, 1)
		codexScale.Scale = scale
		codex.frame.Size = UDim2.fromScale(0.94 / scale, (if scale < 1 then 0.9 else 0.8) / scale)
		codex.frame.Position = UDim2.fromScale(0.5, if scale < 1 then 0.52 else 0.55)
	end
	fitCodex()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitCodex)
	end
end
codex.refresh = function()
	CodexView.open(codex)
end

-- Tableau d'améliorations : deux colonnes, comme le tableau modélisé dans la parcelle
local upgrades = makeWindow("Upgrades", "⬆️ Améliorations", COLORS.cyan)
local SECTIONS = {
	{ id = "Player", title = "🏃 JOUEUR  ·  payé en BrainCoins", color = COLORS.cyan },
	{ id = "Brainrots", title = `👾 BRAINROTS  ·  payé en Brain Cells {CELL}`, color = COLORS.pink },
}
upgrades.refresh = function()
	if not state then
		return
	end
	clearList(upgrades.list)
	upgrades.subtitle.Text = `Améliorations définitives : elles restent après le Rebirth !   {CELL} {state.BrainCells}`
	local profileLike = { Upgrades = state.Upgrades or {}, BrainCoins = targetCoins, BrainCells = state.BrainCells }
	local order = 0
	for _, section in SECTIONS do
		order += 1
		local head = new("Frame", { Size = UDim2.new(1, -10, 0, 36), BackgroundColor3 = section.color, LayoutOrder = order, Parent = upgrades.list }, { corner(12) })
		label({ Position = UDim2.new(0, 12, 0, 4), Size = UDim2.new(1, -24, 1, -8), Text = section.title, TextColor3 = COLORS.panel, TextXAlignment = Enum.TextXAlignment.Left, Parent = head })
		for _, u in Upgrades.List do
			if u.section == section.id then
				order += 1
				local level = Upgrades.level(profileLike, u.id)
				local maxLevel = Upgrades.maxLevel(u)
				local cost = Upgrades.nextCost(profileLike, u.id)
				local r = row(upgrades.list, order, section.color)
				label({ Position = UDim2.new(0, 10, 0, 10), Size = UDim2.new(0, 50, 0, 50), Text = u.icon, Parent = r })
				label({ Position = UDim2.new(0, 66, 0, 6), Size = UDim2.new(1, -250, 0, 28), Text = `{u.name}   Niv. {level} / {maxLevel}`, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
				local effect = if cost
					then `{Upgrades.effectText(u, level)}  →  {Upgrades.effectText(u, level + 1)}`
					else `{Upgrades.effectText(u, level)}  (maximum)`
				local d = label({ Position = UDim2.new(0, 66, 0, 34), Size = UDim2.new(1, -250, 0, 18), Text = effect, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = section.color, Parent = r })
				new("UITextSizeConstraint", { MaxTextSize = 16, Parent = d })
				-- jauge de niveaux (comme les carrés lumineux du tableau 3D)
				for k = 1, maxLevel do
					new("Frame", {
						Position = UDim2.new(0, 66 + (k - 1) * 24, 0, 56),
						Size = UDim2.fromOffset(18, 12),
						BackgroundColor3 = if k <= level then section.color else Color3.fromRGB(70, 60, 110),
						Parent = r,
					}, { corner(4) })
				end
				local text, color, enabled
				if not cost then
					text, color, enabled = "✓ Max", COLORS.green, false
				else
					local symbol = if u.currency == "BrainCells" then CELL else "🧠"
					local affordable = Upgrades.wallet(profileLike, u) >= cost
					text, color, enabled = `Améliorer\n{symbol} {Format.short(cost)}`, if affordable then COLORS.green else COLORS.red, true
				end
				button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(150, 58), Text = text, BackgroundColor3 = color, MaxText = 20 }, function()
					if enabled then
						act("Upgrade", u.id)
					end
				end).Parent = r
			end
		end
	end
end

-- Portail New Reality (Rebirth)
local rebirth = makeWindow("Rebirth", "🌀 New Reality", Color3.fromRGB(125, 255, 74))
rebirth.refresh = function()
	if not state then
		return
	end
	clearList(rebirth.list)
	rebirth.subtitle.Text = `Rebirths : {state.Rebirths}   ·   Brain Cells : {CELL} {state.BrainCells}`
	local function info(order: number, text: string, color: Color3)
		local r = new("Frame", { Size = UDim2.new(1, -10, 0, 44), BackgroundColor3 = COLORS.panelLight, LayoutOrder = order, Parent = rebirth.list }, { corner(12), stroke(color, 2) })
		local l = label({ Position = UDim2.new(0, 12, 0, 4), Size = UDim2.new(1, -24, 1, -8), Text = text, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Parent = r })
		new("UITextSizeConstraint", { MaxTextSize = 18, Parent = l })
	end
	info(1, "Passe le portail pour recommencer ton usine dans une nouvelle réalité !", COLORS.white)
	info(2, "❌ Tu perds : tes BrainCoins, tes machines et les Brainrots de l'atelier.", COLORS.red)
	info(3, "✅ Tu gardes : Brain Cells, améliorations, Brainropedia et statistiques.", COLORS.green)
	info(4, `🎁 Tu gagnes : {CELL} {state.RebirthPreview or 1} Brain Cells (plus tu gagnes de BrainCoins avant, plus tu en as !)`, Color3.fromRGB(255, 160, 230))
	local r = new("Frame", { Size = UDim2.new(1, -10, 0, 78), BackgroundTransparency = 1, LayoutOrder = 5, Parent = rebirth.list })
	local ready = state.CanRebirth and not state.Busy
	local text = if state.CanRebirth then `🌀 Renaître !  +{state.RebirthPreview or 1} {CELL}` else "🔒 Construis le Reality Core (rang 10)"
	button({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.8, 0, 0, 62), Text = text, BackgroundColor3 = if ready then Color3.fromRGB(60, 190, 60) else COLORS.gray, MaxText = 26 }, function()
		if ready then
			rebirth.frame.Visible = false
			act("Rebirth")
		else
			local _, why = Rebirth.canRebirth({ Machines = state.Machines })
			Hud.toast(why or "Patiente un peu !", "error")
		end
	end).Parent = r
end

-- Boutique des gamepasses (contenu dans PassShop)
local passes = makeWindow("Passes", "🛒 Boutique", COLORS.yellow)
do
	local limit = passes.frame:FindFirstChildOfClass("UISizeConstraint")
	if limit then
		limit.MaxSize = Vector2.new(680, 560)
	end
end

local function toggle(name: string)
	for n, w in windows do
		if n ~= name then
			w.frame.Visible = false
		end
	end
	local w = windows[name]
	w.frame.Visible = not w.frame.Visible
	if w.frame.Visible then
		w.refresh()
	end
end

-- Boutons de gauche
local side = new("Frame", {
	Name = "Menu",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 10, 0.5, 0),
	Size = UDim2.fromOffset(84, 9 * 78),
	BackgroundTransparency = 1,
	Parent = gui,
}, { new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })

local function sideButton(order: number, icon: string, text: string, color: Color3, onClick: () -> ())
	local b = button({ Size = UDim2.fromOffset(84, 70), Text = "", BackgroundColor3 = color, LayoutOrder = order }, onClick)
	stroke(COLORS.white, 3).Parent = b
	label({ Position = UDim2.new(0, 0, 0, 3), Size = UDim2.new(1, 0, 0, 38), Text = icon, Parent = b })
	label({ Position = UDim2.new(0, 4, 0, 43), Size = UDim2.new(1, -8, 0, 22), Text = text, Parent = b })
	b.Parent = side
	return b
end
sideButton(1, "🏭", "Usine", Color3.fromRGB(40, 140, 200), function()
	toggle("Shop")
end)
sideButton(2, "👾", "Brainrots", COLORS.pink, function()
	toggle("Inventory")
end)
sideButton(3, "🧬", "Fusion", Color3.fromRGB(200, 50, 150), function()
	toggle("Fusion")
end)
sideButton(4, "☢️", "Mutation", Color3.fromRGB(60, 170, 60), function()
	toggle("Mutation")
end)
local codexButton = sideButton(5, "📖", "Codex", Color3.fromRGB(220, 160, 30), function()
	toggle("Codex")
end)
-- pastille « ! » quand une récompense de la Brainropedia attend d'être réclamée
local codexBadge = label({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(1, -4, 0, 4),
	Size = UDim2.fromOffset(28, 28),
	BackgroundTransparency = 0,
	BackgroundColor3 = COLORS.red,
	Text = "!",
	Visible = false,
	ZIndex = 3,
	Parent = codexButton,
})
corner(14).Parent = codexBadge
sideButton(6, "⬆️", "Améliorer", Color3.fromRGB(30, 170, 190), function()
	toggle("Upgrades")
end)
sideButton(7, "🌀", "Rebirth", Color3.fromRGB(70, 160, 40), function()
	toggle("Rebirth")
end)
sideButton(8, "🛒", "Boutique", Color3.fromRGB(230, 150, 20), function()
	toggle("Passes")
end)
sideButton(9, "🏠", "Mon usine", Color3.fromRGB(120, 80, 220), function()
	act("Home")
end)

-- Petits écrans (téléphone en paysage) : le menu de gauche rétrécit pour tenir en hauteur
local sideScale = new("UIScale", { Parent = side })
local function fitSide()
	local camera = workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y else 600
	sideScale.Scale = math.clamp((height - 60) / (9 * 78), 0.45, 1)
end

-- Ouvre une fenêtre (appelé quand on appuie sur E devant une machine, le portail ou le tableau d'améliorations)
function Hud.openMenu(name: string)
	if windows[name] and not windows[name].frame.Visible then
		toggle(name)
	end
end

---------------------------------------------------------------------------
-- Grande annonce : nouvelle créature sortie du Fusionneur / de la Chambre de mutation
---------------------------------------------------------------------------
local revealFrame = new("Frame", {
	Name = "Reveal",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	Size = UDim2.new(0.9, 0, 0, 190),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.05,
	Visible = false,
	ZIndex = 10,
	Parent = gui,
}, { corner(24), new("UISizeConstraint", { MaxSize = Vector2.new(460, 190) }) })
local revealStroke = stroke(COLORS.pink, 5)
revealStroke.Parent = revealFrame
local revealScale = new("UIScale", { Scale = 1, Parent = revealFrame })
local revealTitle = label({ Position = UDim2.new(0, 16, 0, 10), Size = UDim2.new(1, -32, 0, 40), Text = "", ZIndex = 11, Parent = revealFrame })
local revealName = label({ Position = UDim2.new(0, 16, 0, 54), Size = UDim2.new(1, -32, 0, 50), Text = "", ZIndex = 11, Parent = revealFrame })
local revealInfo = label({ Position = UDim2.new(0, 16, 0, 108), Size = UDim2.new(1, -32, 0, 30), Text = "", RichText = true, ZIndex = 11, Parent = revealFrame })
local revealExtra = label({ Position = UDim2.new(0, 16, 0, 142), Size = UDim2.new(1, -32, 0, 30), Text = "", TextColor3 = COLORS.cyan, ZIndex = 11, Parent = revealFrame })
local revealToken = 0

local function hideRevealLater(token: number, seconds: number)
	task.delay(seconds, function()
		if token == revealToken then
			local t = TweenService:Create(revealScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0.01 })
			t.Completed:Connect(function()
				if token == revealToken then
					revealFrame.Visible = false
				end
			end)
			t:Play()
		end
	end)
end

-- Annonce du Rebirth (au portail, puis à l'arrivée dans la nouvelle réalité)
local function revealRebirth(info)
	revealToken += 1
	local token = revealToken
	local green = Color3.fromRGB(125, 255, 74)
	revealStroke.Color = green
	revealTitle.TextColor3 = green
	revealName.TextColor3 = COLORS.white
	if info.kind == "rebirthStart" then
		revealTitle.Text = "🌀 LE PORTAIL S'OUVRE..."
		revealName.Text = "Direction : nouvelle réalité !"
		revealInfo.Text = `<font color="#ffa0e6">+{info.cells} Brain Cells {CELL}</font>`
		revealExtra.Text = ""
	else
		revealTitle.Text = `🌀 NEW REALITY n°{info.rebirths} !`
		revealName.Text = `+{info.cells} Brain Cells {CELL}`
		revealInfo.Text = `Total : <font color="#ffa0e6">{info.totalCells} {CELL}</font>  ·  Codex et améliorations gardés`
		revealExtra.Text = "Dépense tes Brain Cells au tableau ⬆️ Améliorations !"
	end
	revealFrame.Visible = true
	revealScale.Scale = 0.3
	TweenService:Create(revealScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	hideRevealLater(token, if info.kind == "rebirthStart" then 2.8 else 5.5)
end

-- Annonce d'une récompense de palier de la Brainropedia
local function revealCodexReward(info)
	revealToken += 1
	local token = revealToken
	revealStroke.Color = COLORS.yellow
	revealTitle.TextColor3 = COLORS.yellow
	revealTitle.Text = "🎁 PALIER BRAINROPEDIA !"
	revealName.TextColor3 = COLORS.white
	revealName.Text = if info.tierKind == "Mutees" then `{info.goal} fiche(s) mutée(s)` else `{Format.short(info.goal)} fiches découvertes`
	revealInfo.Text = `<font color="#ffa0e6">+{info.cells} {CELL}</font>  ·  <font color="#7dff7a">+{info.income} % de revenus pour toujours</font>`
	revealExtra.Text = if info.title then `Nouveau titre : « {info.title} »` else `Bonus Brainropedia total : +{info.totalBonus} %`
	revealFrame.Visible = true
	revealScale.Scale = 0.3
	TweenService:Create(revealScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	hideRevealLater(token, 4.5)
end

-- Annonce d'une gamepass activée (achat confirmé par Roblox, ou test dans Studio)
local function revealPass(info)
	local pass = GamePasses.get(info.key)
	if not pass then
		return
	end
	revealToken += 1
	local token = revealToken
	local accent = Color3.fromHex(pass.color)
	revealStroke.Color = accent
	revealTitle.TextColor3 = accent
	revealTitle.Text = if info.test then "🧪 TEST STUDIO" else "🎉 MERCI !"
	revealName.TextColor3 = COLORS.white
	revealName.Text = `{pass.icon} {pass.name} activée`
	revealInfo.Text = pass.short
	revealExtra.Text = if info.test then "Gratuit et pas sauvegardé (gamepass pas encore créée)" else "Pour toujours, même après un Rebirth"
	revealFrame.Visible = true
	revealScale.Scale = 0.3
	TweenService:Create(revealScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	hideRevealLater(token, 4.5)
end

function Hud.reveal(info)
	if info.kind == "pass" then
		revealPass(info)
		return
	end
	if info.kind == "rebirthStart" or info.kind == "rebirth" then
		revealRebirth(info)
		return
	end
	if info.kind == "codexReward" then
		revealCodexReward(info)
		return
	end
	revealToken += 1
	local token = revealToken
	local rarity = Catalog.get("Rarity", info.rarity)
	local rarityColor = if rarity then Color3.fromHex(rarity.color) else COLORS.white
	local tagInfo = info.mutation and Mutation.Info[info.mutation]
	local accent = if info.kind == "mutation" and tagInfo then Color3.fromHex(tagInfo.color) else COLORS.pink
	revealStroke.Color = accent
	revealTitle.TextColor3 = accent
	revealTitle.Text = if info.kind == "mutation" then `☢ MUTATION {info.mutation} !` else "🧬 NOUVELLE CRÉATURE !"
	revealName.Text = info.name
	revealName.TextColor3 = if tagInfo then Color3.fromHex(tagInfo.color) else COLORS.white
	revealInfo.Text = `<font color="#{rarityColor:ToHex()}">{rarity and rarity.name or info.rarity}</font>  ·  Niv. {info.level}  ·  <font color="#7dff7a">+{Format.short(info.income)} / s</font>`
	local extras = {}
	if info.upgraded then
		table.insert(extras, "⭐ Rareté supérieure !")
	end
	if info.isNew then
		table.insert(extras, "📖 Nouvelle fiche !")
	end
	if info.isNewMutated then
		table.insert(extras, "📖 Nouvelle fiche mutée !")
	end
	if info.kind == "fusion" then
		table.insert(extras, if info.ready then "☢ Instable 100 % : prêt à muter !" else `☢ Instabilité {info.instability} %`)
	else
		table.insert(extras, "Revenu x2 !")
	end
	revealExtra.Text = table.concat(extras, "   ")
	revealFrame.Visible = true
	revealScale.Scale = 0.3
	TweenService:Create(revealScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	hideRevealLater(token, 4.5)
end

---------------------------------------------------------------------------
-- Données du serveur
---------------------------------------------------------------------------
function Hud.setState(s)
	state = s
	targetCoins = s.BrainCoins
	income = s.Income
	cellBox.Visible = (s.BrainCells or 0) > 0 or (s.Rebirths or 0) > 0
	cellText.Text = `{CELL} {Format.short(s.BrainCells or 0)}`
	codexBadge.Visible = (s.CodexClaimable or 0) > 0
	CodexView.setState(s, codex)
	PassShop.setState(s)
	for _, w in windows do
		if w.frame.Visible and w ~= codex then
			w.refresh()
		end
	end
end

-- Quelles machines peut-on se payer ? (pour ne redessiner la boutique que si ça change)
local function affordKey(): string
	local key = ""
	for _, m in Machines.List do
		key ..= if targetCoins >= m.cost then "1" else "0"
	end
	if state then
		for _, u in Upgrades.List do
			local cost = Upgrades.nextCost({ Upgrades = state.Upgrades or {} }, u.id)
			key ..= if cost and u.currency == "BrainCoins" and targetCoins >= cost then "1" else "0"
		end
	end
	return key
end
local lastAfford = ""

function Hud.setCoins(coins: number, perSecond: number)
	targetCoins = coins
	income = perSecond
	local key = affordKey()
	if key ~= lastAfford then
		lastAfford = key
		if shop.frame.Visible then
			shop.refresh() -- les boutons passent au vert quand on a assez
		end
		if upgrades.frame.Visible then
			upgrades.refresh()
		end
	end
end

function Hud.start(remotes: Folder)
	request = remotes:WaitForChild("Request") :: RemoteFunction
	getCodex = remotes:WaitForChild("GetCodex") :: RemoteFunction
	CodexView.mount(codex, {
		new = new,
		label = label,
		button = button,
		corner = corner,
		stroke = stroke,
		COLORS = COLORS,
		act = act,
		getCodex = getCodex,
	})
	PassShop.mount(passes, {
		new = new,
		label = label,
		button = button,
		corner = corner,
		stroke = stroke,
		COLORS = COLORS,
		act = act,
	})
	fitSide()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitSide)
	end
	RunService.RenderStepped:Connect(function(dt)
		-- compteur qui « roule » vers la vraie valeur
		local diff = targetCoins - displayedCoins
		if math.abs(diff) < 0.5 then
			displayedCoins = targetCoins
		else
			displayedCoins += diff * math.min(1, dt * 6)
		end
		coinText.Text = "🧠 " .. Format.short(displayedCoins)
		incomeText.Text = "+" .. Format.short(income) .. " / s"
	end)
end

return Hud
