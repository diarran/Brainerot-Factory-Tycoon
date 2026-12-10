-- TrailerDirector : le « mode tournage » de la vidéo de la page du jeu (Roblox Studio uniquement).
--
-- Roblox n'accepte sur la page d'un jeu que de VRAIES images du jeu (pas de trailer en images de synthèse, pas de
-- texte ajouté). Ce module filme donc une vraie partie : il envoie au serveur les mêmes actions qu'un joueur
-- (acheter, fusionner, faire muter, Rebirth) et pilote la caméra pendant ce temps, interface masquée.
--
-- Utilisation : GameConfig.StudioTrailer = true (déjà fait dans BrainrotFactory_Tournage.rbxlx), Play dans Studio,
-- lancer l'enregistrement de l'écran, appuyer sur P. Le film dure environ 45 secondes.
-- Pour refaire une prise : Stop, puis Play (l'usine repart de zéro à chaque partie).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)

local TrailerDirector = {}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local request = remotes:WaitForChild("Request") :: RemoteFunction

local latestState: any = nil
local running = false
local done = false
local hint: ScreenGui? = nil

---------------------------------------------------------------------------
-- Outils
---------------------------------------------------------------------------
local function ease(t: number): number
	return 0.5 - math.cos(math.pi * math.clamp(t, 0, 1)) / 2
end

-- Envoie une action au serveur comme le ferait l'interface (réessaie si le serveur dit « Doucement ! »)
local function act(action: string, arg: any?): boolean
	for _ = 1, 6 do
		local ok, result = pcall(function()
			return request:InvokeServer(action, arg)
		end)
		if ok and result and result.ok then
			return true
		end
		local why = if ok and result then result.message else tostring(result)
		if why ~= "Doucement !" and not (type(why) == "string" and string.find(why, "patiente")) then
			warn(`[Tournage] {action} {tostring(arg)} : {tostring(why)}`)
			return false
		end
		task.wait(0.25)
	end
	return false
end

local function later(seconds: number, fn: () -> ())
	task.delay(seconds, function()
		if running then
			fn()
		end
	end)
end

local function myPlot(): Model?
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("OwnerUserId") == player.UserId and d:GetAttribute("PlotIndex") then
			return d
		end
	end
	return nil
end

local function findModel(name: string): Model?
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d.Name == name then
			return d
		end
	end
	return nil
end

-- Un plan de caméra : de (from -> regarde fromLook) vers (to -> regarde toLook), en `seconds` secondes.
-- Les points sont donnés dans le repère `space` (la parcelle, le portail ou le monde).
local function shot(space: CFrame, from: Vector3, fromLook: Vector3, to: Vector3, toLook: Vector3, seconds: number, fov: number?)
	local a, al = space:PointToWorldSpace(from), space:PointToWorldSpace(fromLook)
	local b, bl = space:PointToWorldSpace(to), space:PointToWorldSpace(toLook)
	camera.FieldOfView = fov or 60
	local start = os.clock()
	while running do
		local t = ease((os.clock() - start) / seconds)
		local pos = a:Lerp(b, t)
		local look = al:Lerp(bl, t)
		camera.CFrame = CFrame.lookAt(pos, look)
		if os.clock() - start >= seconds then
			break
		end
		RunService.RenderStepped:Wait()
	end
end

-- Tour circulaire autour d'un point (angles en degrés)
local function orbit(center: Vector3, radius: number, height: number, fromDeg: number, toDeg: number, seconds: number, lookUp: number?)
	camera.FieldOfView = 60
	local start = os.clock()
	while running do
		local t = ease((os.clock() - start) / seconds)
		local ang = math.rad(fromDeg + (toDeg - fromDeg) * t)
		local pos = center + Vector3.new(math.cos(ang) * radius, height, math.sin(ang) * radius)
		camera.CFrame = CFrame.lookAt(pos, center + Vector3.new(0, lookUp or 0, 0))
		if os.clock() - start >= seconds then
			break
		end
		RunService.RenderStepped:Wait()
	end
end

---------------------------------------------------------------------------
-- Interface masquée pendant le film (Roblox refuse le texte et les menus par-dessus l'image)
---------------------------------------------------------------------------
local function hideInterface()
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	end)
	ProximityPromptService.Enabled = false
	local playerGui = player:WaitForChild("PlayerGui")
	-- reste masquée jusqu'à la fin de la partie : l'image finale est propre
	RunService.RenderStepped:Connect(function()
		for _, g in playerGui:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled then
				g.Enabled = false
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Choix des Brainrots à fusionner / faire muter (dans l'état envoyé par le serveur)
---------------------------------------------------------------------------
local RARITY_RANK = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Impossible = 6 }

local function fusionPick(): { string }?
	local list = latestState and latestState.Brainrots
	if not list then
		return nil
	end
	local unstable
	local others = {}
	for _, b in list do
		if not b.Mutation then
			if (b.Instability or 0) >= 50 and (b.Instability or 0) < 100 and not unstable then
				unstable = b
			elseif (b.Instability or 0) == 0 then
				table.insert(others, b)
			end
		end
	end
	table.sort(others, function(x, y)
		return (RARITY_RANK[x.Rarity] or 0) > (RARITY_RANK[y.Rarity] or 0)
	end)
	local ids = {}
	if unstable then
		table.insert(ids, unstable.Id)
	end
	for _, b in others do
		if #ids >= 3 then
			break
		end
		-- on garde l'Impossible dans l'atelier : il brille à l'image
		if b.Rarity ~= "Impossible" or #others <= 2 then
			table.insert(ids, b.Id)
		end
	end
	if #ids < 2 then
		return nil
	end
	return ids
end

local function readyToMutate(): string?
	local list = latestState and latestState.Brainrots
	if not list then
		return nil
	end
	for _, b in list do
		if (b.Instability or 0) >= 100 then
			return b.Id
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Le film (environ 45 secondes)
---------------------------------------------------------------------------
local function film()
	local plot = myPlot()
	if not plot then
		warn("[Tournage] Ta parcelle n'est pas encore prête : attends 2 secondes et réappuie sur P.")
		return
	end
	running = true
	if hint then
		hint:Destroy()
		hint = nil
	end
	hideInterface()
	camera.CameraType = Enum.CameraType.Scriptable
	local P = plot.WorldPivot
	local plotPos = P.Position
	local world = CFrame.new()

	-- 1. Le Monde Internet vu du ciel (5 s)
	local startDeg = math.deg(math.atan2(plotPos.Z, plotPos.X)) - 60
	orbit(Vector3.new(0, 0, 0), 250, 120, startDeg, startDeg + 45, 5, 0)

	-- 2. Plongée vers l'usine du joueur (3 s)
	shot(P, P:PointToObjectSpace(camera.CFrame.Position), Vector3.new(0, 0, 0), Vector3.new(0, 26, 70), Vector3.new(0, 2, 8), 3)

	-- 3. Production : Convoyeur puis deuxième générateur, les Brainrots partent à l'atelier (5,5 s)
	later(0.3, function()
		act("Buy", "Conveyor")
	end)
	later(2.2, function()
		act("Buy", "Generator2")
	end)
	later(4.2, function()
		act("Buy", "Fuser")
	end)
	shot(P, Vector3.new(-48, 14, 44), Vector3.new(-26, 3, 18), Vector3.new(-20, 11, 42), Vector3.new(-14, 3, 18), 5.5)

	-- 4. Fusion de 3 Brainrots dans le Fusionneur (5 s)
	later(0.2, function()
		local ids = fusionPick()
		if ids then
			act("Fuse", ids)
		else
			warn("[Tournage] pas assez de Brainrots pour la fusion")
		end
	end)
	later(3.6, function()
		act("Buy", "Storage")
	end)
	shot(P, Vector3.new(8, 12, 36), Vector3.new(-7, 6, 16), Vector3.new(-4, 9, 30), Vector3.new(-7, 7, 16), 5, 55)

	-- 5. Chambre de mutation : le Brainrot instable à 100 % devient ERROR / NULL / 404 (5,5 s)
	later(0.1, function()
		act("Buy", "MutationChamber")
	end)
	later(1.2, function()
		local id
		for _ = 1, 30 do
			id = readyToMutate()
			if id or not running then
				break
			end
			task.wait(0.2)
		end
		if id then
			act("Mutate", id)
		else
			warn("[Tournage] aucun Brainrot à 100 % d'Instabilité pour la mutation")
		end
	end)
	shot(P, Vector3.new(-10, 13, 18), Vector3.new(-29, 6, -5), Vector3.new(-20, 10, 14), Vector3.new(-29, 6, -5), 5.5, 55)

	-- 6. Les machines avancées s'allument l'une après l'autre (6 s)
	later(0.3, function()
		act("Buy", "Reactor")
	end)
	later(1.6, function()
		act("Buy", "Laboratory")
	end)
	later(2.9, function()
		act("Buy", "QuantumGenerator")
	end)
	later(4.3, function()
		act("Buy", "RealityCore")
	end)
	shot(P, Vector3.new(-26, 12, 16), Vector3.new(-11, 5, -5), Vector3.new(26, 14, 12), Vector3.new(6, 5, -18), 6)

	-- 7. Toute l'usine qui tourne (4 s)
	shot(P, Vector3.new(30, 34, 58), Vector3.new(0, 0, 4), Vector3.new(-40, 40, 52), Vector3.new(0, 0, 0), 4)

	-- 8. Portail New Reality : Rebirth ! (5 s)
	local portal = findModel("RebirthPortal")
	if portal then
		local pv = portal.WorldPivot.Position
		local toCenter = Vector3.new(-pv.X, 0, -pv.Z)
		local dir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, 1)
		local side = dir:Cross(Vector3.yAxis)
		later(0.4, function()
			act("Rebirth")
		end)
		shot(
			world,
			pv + dir * 46 + side * 10 + Vector3.new(0, 16, 0),
			pv + Vector3.new(0, 10, 0),
			pv + dir * 26 - side * 4 + Vector3.new(0, 9, 0),
			pv + Vector3.new(0, 10, 0),
			5,
			55
		)
	end

	-- 9. On remonte au-dessus du hub (4 s), puis l'image reste immobile
	local fromPos = camera.CFrame.Position
	shot(world, fromPos, fromPos + camera.CFrame.LookVector * 30, Vector3.new(90, 110, 160), Vector3.new(0, 8, 0), 4)

	running = false
	done = true
	print("[Tournage] Fin du film : arrête l'enregistrement. Pour refaire une prise : Stop puis Play.")
end

---------------------------------------------------------------------------
-- Démarrage
---------------------------------------------------------------------------
local function showHint()
	local gui = Instance.new("ScreenGui")
	gui.Name = "TrailerHint"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 100
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -24)
	label.Size = UDim2.fromOffset(620, 44)
	label.BackgroundColor3 = Color3.fromRGB(29, 18, 64)
	label.BackgroundTransparency = 0.15
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = "🎬 Mode tournage : lance l'enregistrement de l'écran, puis appuie sur P"
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = label
	gui.Parent = player:WaitForChild("PlayerGui")
	hint = gui
end

function TrailerDirector.start()
	if not (RunService:IsStudio() and GameConfig.StudioTrailer) then
		return
	end
	remotes:WaitForChild("State").OnClientEvent:Connect(function(state)
		latestState = state
	end)
	task.spawn(function()
		local ok, result = pcall(function()
			return request:InvokeServer("GetState")
		end)
		if ok and result and result.ok and not latestState then
			latestState = result.state
		end
	end)
	showHint()
	print("[Tournage] Mode tournage actif : lance l'enregistrement de l'écran, puis appuie sur P.")
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or running or done then
			return
		end
		if input.KeyCode == Enum.KeyCode.P then
			task.spawn(film)
		end
	end)
end

return TrailerDirector
