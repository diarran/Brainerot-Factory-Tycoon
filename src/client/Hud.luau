-- Hud : l'interface du joueur (construite par code, pas d'images à importer).
--   * en haut : BrainCoins + revenu par seconde
--   * à gauche : boutons Usine, Mes Brainrots, Brainropedia, Mon usine (retour à la parcelle)
--   * fenêtres : boutique des machines, liste des Brainrots (vente), Brainropedia
--   * messages : petites bulles sous les BrainCoins

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Brainrot.Catalog)
local Generator = require(Shared.Brainrot.BrainrotGenerator)
local Machines = require(Shared.Config.Machines)
local Economy = require(Shared.Systems.Economy)
local Format = require(Shared.Util.Format)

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

local function act(action: string, arg: string?)
	task.spawn(function()
		local ok, result = pcall(function()
			return request:InvokeServer(action, arg)
		end)
		if ok and result and not result.ok and result.message and action ~= "Buy" then
			Hud.toast(result.message, "error")
		end
	end)
end

-- Boutique des machines
local shop = makeWindow("Shop", "🏭 Usine", COLORS.cyan)
shop.refresh = function()
	if not state then
		return
	end
	clearList(shop.list)
	shop.subtitle.Text = "Débloque les machines dans l'ordre (ou marche sur les boutons au sol)."
	local profileLike = { Machines = state.Machines, BrainCoins = targetCoins, GamePasses = {} }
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
			Text = `{rarity and rarity.name or b.Rarity}  ·  +{Format.short(b.BrainCoinPerSecond)} / s`,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = color,
			Parent = r,
		})
		button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(160, 58), Text = `Vendre\n+{Format.short(b.SellPrice)}`, BackgroundColor3 = COLORS.pink, MaxText = 20 }, function()
			act("Sell", b.Id)
		end).Parent = r
	end
end

-- Brainropedia
local codex = makeWindow("Codex", "📖 Brainropedia", COLORS.yellow)
codex.refresh = function()
	if not state then
		return
	end
	clearList(codex.list)
	codex.subtitle.Text = `Découverts : {state.CodexCount} / {state.CodexTotal}  ({string.format("%.1f", state.CodexCount / state.CodexTotal * 100)} %)`
	task.spawn(function()
		local ok, entries = pcall(function()
			return getCodex:InvokeServer()
		end)
		if not ok or not codex.frame.Visible then
			return
		end
		table.sort(entries, function(a, b)
			return a.At > b.At
		end)
		for i, e in entries do
			if i > 200 then
				break
			end
			local bodyId, headId, accId = table.unpack(string.split(e.Id, ":"))
			local body, head, acc = Catalog.get("Body", bodyId), Catalog.get("Head", headId), Catalog.get("Accessory", accId)
			local name = if body and head and acc then Generator.makeName(body, head, acc) else e.Id
			local rarity = Catalog.get("Rarity", e.Rarity)
			local color = if rarity then Color3.fromHex(rarity.color) else COLORS.white
			local r = new("Frame", { Size = UDim2.new(1, -10, 0, 44), BackgroundColor3 = COLORS.panelLight, LayoutOrder = i, Parent = codex.list }, { corner(12), stroke(color, 2) })
			label({ Position = UDim2.new(0, 12, 0, 6), Size = UDim2.new(0.65, -12, 1, -12), Text = name, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
			label({ Position = UDim2.new(0.65, 0, 0, 6), Size = UDim2.new(0.35, -12, 1, -12), Text = rarity and rarity.name or e.Rarity, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = color, Parent = r })
		end
	end)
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
	Size = UDim2.fromOffset(84, 4 * 92),
	BackgroundTransparency = 1,
	Parent = gui,
}, { new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })

local function sideButton(order: number, icon: string, text: string, color: Color3, onClick: () -> ())
	local b = button({ Size = UDim2.fromOffset(84, 84), Text = "", BackgroundColor3 = color, LayoutOrder = order }, onClick)
	stroke(COLORS.white, 3).Parent = b
	label({ Position = UDim2.new(0, 0, 0, 4), Size = UDim2.new(1, 0, 0, 46), Text = icon, Parent = b })
	label({ Position = UDim2.new(0, 4, 0, 52), Size = UDim2.new(1, -8, 0, 24), Text = text, Parent = b })
	b.Parent = side
	return b
end
sideButton(1, "🏭", "Usine", Color3.fromRGB(40, 140, 200), function()
	toggle("Shop")
end)
sideButton(2, "👾", "Brainrots", COLORS.pink, function()
	toggle("Inventory")
end)
sideButton(3, "📖", "Codex", Color3.fromRGB(220, 160, 30), function()
	toggle("Codex")
end)
sideButton(4, "🏠", "Mon usine", Color3.fromRGB(120, 80, 220), function()
	act("Home")
end)

---------------------------------------------------------------------------
-- Données du serveur
---------------------------------------------------------------------------
function Hud.setState(s)
	state = s
	targetCoins = s.BrainCoins
	income = s.Income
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
	end
end

function Hud.start(remotes: Folder)
	request = remotes:WaitForChild("Request") :: RemoteFunction
	getCodex = remotes:WaitForChild("GetCodex") :: RemoteFunction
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
