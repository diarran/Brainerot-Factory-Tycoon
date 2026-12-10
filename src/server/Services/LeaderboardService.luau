-- LeaderboardService : les 3 classements du hub (panneaux modélisés dans Blender).
--
--   RICHESSE  BrainCoins gagnés depuis le début (Stats.TotalBrainCoins, ne baisse jamais, même au Rebirth)
--   REBIRTHS  nombre de Rebirths « New Reality »
--   CODEX     fiches découvertes dans la Brainropedia (affiché en %)
--
-- * Les scores sont envoyés dans un OrderedDataStore (classement de TOUS les serveurs) toutes les
--   GameConfig.LeaderboardSaveSeconds et quand le joueur part. Jamais en mode test Studio (faux BrainCoins).
-- * Les panneaux affichent le top 5, rafraîchi toutes les GameConfig.LeaderboardRefreshSeconds.
--   Les joueurs présents sur le serveur y apparaissent tout de suite avec leur score du moment.
-- * Sans accès aux DataStores (Studio non publié) : les panneaux montrent les joueurs du serveur.
--
-- Affichage : une SurfaceGui posée sur l'écran « SCREEN_Rows » de chaque panneau (Struct_Leaderboard_*).
-- Les 3 médailles 3D (or, argent, bronze) du modèle Blender sont à gauche des lignes 1, 2 et 3.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Codex = require(Shared.Systems.Codex)
local Format = require(Shared.Util.Format)

local Services = script.Parent
local DataService = require(Services.DataService)

local LeaderboardService = {}

local ROWS = 5
local MAX_SCORE = 2 ^ 53 -- un OrderedDataStore ne garde que des nombres entiers

type Board = {
	id: string, -- nom du modèle Blender : Leaderboard_<id>
	storeName: string,
	color: Color3,
	score: (profile: any) -> number,
	text: (score: number) -> string,
	store: OrderedDataStore?,
	top: { { userId: number, score: number } }, -- dernier top lu dans le DataStore
	rows: { { name: TextLabel, value: TextLabel, rank: TextLabel? } },
	footer: TextLabel?,
}

local BOARDS: { Board } = {
	{
		id = "RICHESSE",
		storeName = "Classement_Richesse_v1",
		color = Color3.fromRGB(255, 210, 63),
		score = function(profile)
			return profile.Stats.TotalBrainCoins or 0
		end,
		text = function(score)
			return "🧠 " .. Format.short(score)
		end,
		top = {},
		rows = {},
	},
	{
		id = "REBIRTHS",
		storeName = "Classement_Rebirths_v1",
		color = Color3.fromRGB(125, 255, 74),
		score = function(profile)
			return profile.Rebirths or 0
		end,
		text = function(score)
			return `🌀 {score}`
		end,
		top = {},
		rows = {},
	},
	{
		id = "CODEX",
		storeName = "Classement_Codex_v1",
		color = Color3.fromRGB(176, 110, 255),
		score = function(profile)
			return Codex.count(profile)
		end,
		text = function(score)
			return "📖 " .. Codex.percentText(score)
		end,
		top = {},
		rows = {},
	},
}

local storesOk = false
local names: { [number]: string } = {}
local lastSaved: { [Player]: { [string]: number } } = {}

local function clampScore(n: number): number
	if n ~= n then
		return 0
	end
	return math.clamp(math.floor(n), 0, MAX_SCORE)
end

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	if player then
		return player.DisplayName
	end
	local cached = names[userId]
	if cached then
		return cached
	end
	local ok, result = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local name = if ok and result then result else "Joueur"
	names[userId] = name
	return name
end

---------------------------------------------------------------------------
-- Panneaux 3D
---------------------------------------------------------------------------
local function findModel(name: string): Model?
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d.Name == name then
			return d
		end
	end
	return nil
end

-- Pose un support invisible devant l'écran SCREEN_Rows, tourné vers les joueurs (côté des médailles).
-- Renvoie le support et la taille de l'écran (largeur, hauteur) en studs.
local function screenAnchor(model: Model): (Part?, Vector2?)
	local screen = model:FindFirstChild("SCREEN_Rows", true)
	if not (screen and screen:IsA("BasePart")) then
		return nil, nil
	end
	local medal = model:FindFirstChild("Medal0", true)
	local cf = screen.CFrame
	local axes = { cf.RightVector, cf.UpVector, -cf.LookVector }
	local sizes = { screen.Size.X, screen.Size.Y, screen.Size.Z }
	-- axe le plus fin = épaisseur de l'écran ; l'axe le plus vertical = hauteur
	local thin = 1
	for i = 2, 3 do
		if sizes[i] < sizes[thin] then
			thin = i
		end
	end
	local up, bestUp = 0, -1
	for i = 1, 3 do
		if i ~= thin and math.abs(axes[i].Y) > bestUp then
			up, bestUp = i, math.abs(axes[i].Y)
		end
	end
	local side = 6 - thin - up
	local normal = axes[thin]
	-- vers l'avant : du côté des médailles, sinon vers le centre du hub
	local towards = if medal and medal:IsA("BasePart") then medal.Position else Vector3.new(0, screen.Position.Y, 0)
	if (towards - screen.Position):Dot(normal) < 0 then
		normal = -normal
	end
	normal = Vector3.new(normal.X, 0, normal.Z)
	if normal.Magnitude < 0.01 then
		return nil, nil
	end
	normal = normal.Unit
	local pos = screen.Position + normal * (sizes[thin] / 2 + 0.04)
	local anchor = Instance.new("Part")
	anchor.Name = "LeaderboardScreen"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(sizes[side], sizes[up], 0.05)
	anchor.CFrame = CFrame.lookAt(pos, pos + normal) -- la face avant (Front) regarde les joueurs
	anchor.Parent = model
	return anchor, Vector2.new(sizes[side], sizes[up])
end

local function makeLabel(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function buildBoardGui(board: Board): boolean
	local model = findModel("Leaderboard_" .. board.id)
	if not model then
		warn(`[LeaderboardService] panneau Leaderboard_{board.id} introuvable dans le hub`)
		return false
	end
	local anchor, size = screenAnchor(model)
	if not anchor or not size then
		warn(`[LeaderboardService] écran SCREEN_Rows introuvable sur Leaderboard_{board.id}`)
		return false
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Classement"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	gui.Brightness = 1.4
	gui.MaxDistance = 220
	gui.Adornee = anchor
	gui.Parent = anchor

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(11, 16, 51)
	bg.BorderSizePixel = 0
	bg.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 26)
	c.Parent = bg

	-- Lignes alignées sur les médailles du modèle : 1 stud sous le haut de l'écran, puis tous les 1,5 stud
	local h = size.Y
	local medalRight = 1.3 / size.X -- les médailles occupent la marge de gauche
	for i = 1, ROWS do
		local center = (1.0 + 1.5 * (i - 1)) / h
		local rowH = 1.25 / h
		local row = Instance.new("Frame")
		row.AnchorPoint = Vector2.new(0, 0.5)
		row.Position = UDim2.fromScale(0.03, center)
		row.Size = UDim2.fromScale(0.94, rowH)
		row.BackgroundColor3 = if i % 2 == 1 then Color3.fromRGB(32, 26, 92) else Color3.fromRGB(24, 20, 72)
		row.BorderSizePixel = 0
		row.Parent = bg
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0.3, 0)
		rc.Parent = row
		local rank = nil
		if i > 3 then -- pas de médaille 3D pour les places 4 et 5 : on écrit le numéro
			rank = makeLabel(row, {
				Position = UDim2.fromScale(0.02, 0.1),
				Size = UDim2.fromScale(medalRight - 0.03, 0.8),
				Text = tostring(i),
				TextColor3 = Color3.fromRGB(190, 180, 255),
			})
		end
		local name = makeLabel(row, {
			Position = UDim2.fromScale(medalRight + 0.02, 0.12),
			Size = UDim2.fromScale(0.58 - medalRight, 0.76),
			Text = "...",
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		local value = makeLabel(row, {
			Position = UDim2.fromScale(0.6, 0.12),
			Size = UDim2.fromScale(0.37, 0.76),
			Text = "",
			TextColor3 = board.color,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		board.rows[i] = { name = name, value = value, rank = rank }
	end
	local footerTop = (1.0 + 1.5 * (ROWS - 1) + 0.7) / h
	board.footer = makeLabel(bg, {
		Position = UDim2.fromScale(0.05, footerTop + 0.01),
		Size = UDim2.fromScale(0.9, math.max(0.04, 0.97 - footerTop)),
		Text = "",
		TextColor3 = Color3.fromRGB(150, 150, 210),
	})
	return true
end

---------------------------------------------------------------------------
-- Scores
---------------------------------------------------------------------------
local function saveScores(player: Player, profile: any)
	if not storesOk or not profile or not DataService.canSave(player) then
		return
	end
	local saved = lastSaved[player] or {}
	lastSaved[player] = saved
	for _, board in BOARDS do
		local store = board.store
		local score = clampScore(board.score(profile))
		if store and score > 0 and saved[board.id] ~= score then
			local ok, err = pcall(function()
				store:SetAsync(tostring(player.UserId), score)
			end)
			if ok then
				saved[board.id] = score
			else
				warn(`[LeaderboardService] envoi du score {board.id} raté : {err}`)
			end
		end
	end
end

local function fetchTop(board: Board): boolean
	local store = board.store
	if not storesOk or not store then
		return false
	end
	local ok, result = pcall(function()
		local pages = store:GetSortedAsync(false, 10)
		local list = {}
		for _, item in pages:GetCurrentPage() do
			local userId = tonumber(item.key)
			if userId then
				table.insert(list, { userId = userId, score = item.value })
			end
		end
		return list
	end)
	if ok then
		board.top = result
	else
		warn(`[LeaderboardService] lecture du classement {board.id} ratée : {result}`)
	end
	return ok
end

-- Top affiché = top du DataStore + joueurs présents (avec leur score de maintenant)
local function render(board: Board)
	local merged: { [number]: number } = {}
	for _, item in board.top do
		merged[item.userId] = item.score
	end
	for _, player in Players:GetPlayers() do
		local profile = DataService.get(player)
		if profile then
			merged[player.UserId] = clampScore(board.score(profile))
		end
	end
	local list = {}
	for userId, score in merged do
		if score > 0 then
			table.insert(list, { userId = userId, score = score })
		end
	end
	table.sort(list, function(a, b)
		if a.score == b.score then
			return a.userId < b.userId
		end
		return a.score > b.score
	end)
	for i, row in board.rows do
		local item = list[i]
		if item then
			row.name.Text = nameOf(item.userId)
			row.value.Text = board.text(item.score)
		else
			row.name.Text = "—"
			row.value.Text = ""
		end
	end
	if board.footer then
		board.footer.Text = if storesOk then "Tous les serveurs · mis à jour chaque minute" else "Joueurs de ce serveur"
	end
end

---------------------------------------------------------------------------
-- Démarrage
---------------------------------------------------------------------------
function LeaderboardService.start()
	local ok = pcall(function()
		for _, board in BOARDS do
			board.store = DataStoreService:GetOrderedDataStore(board.storeName)
		end
	end)
	storesOk = ok

	local shown = {}
	for _, board in BOARDS do
		if buildBoardGui(board) then
			table.insert(shown, board)
		end
	end

	-- au départ du joueur : dernier envoi, juste avant que sa sauvegarde soit rangée
	DataService.onRelease(function(player, profile)
		saveScores(player, profile)
		lastSaved[player] = nil
	end)

	-- Boucle : envoi des scores des joueurs présents, lecture des tops, affichage
	task.spawn(function()
		local lastSave = os.clock()
		local firstFetch = true
		while true do
			if os.clock() - lastSave >= GameConfig.LeaderboardSaveSeconds then
				lastSave = os.clock()
				for _, player in Players:GetPlayers() do
					saveScores(player, DataService.get(player))
				end
			end
			for _, board in shown do
				if not fetchTop(board) and firstFetch then
					-- Studio sans accès aux services API : on reste sur les joueurs du serveur, sans réessayer en boucle
					storesOk = false
				end
				render(board)
			end
			firstFetch = false
			task.wait(GameConfig.LeaderboardRefreshSeconds)
		end
	end)

	-- Les joueurs du serveur bougent plus vite que le DataStore : petit rafraîchissement local entre deux lectures
	task.spawn(function()
		while true do
			task.wait(10)
			for _, board in shown do
				render(board)
			end
		end
	end)
end

return LeaderboardService
