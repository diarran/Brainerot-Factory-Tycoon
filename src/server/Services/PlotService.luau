-- PlotService : les 6 parcelles du Monde 1 et leur propriétaire.
--
-- * Donne une parcelle libre à chaque joueur qui arrive, la libère quand il part.
-- * Retrouve dans chaque parcelle les modèles Blender des machines (Config/Machines : nom + position)
--   et les boutons d'achat, et sait les cacher / les montrer.
-- * Fournit les emplacements de l'atelier (dossier BrainrotSpots exporté de Blender).

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Machines = require(Shared.Config.Machines)

local PlotService = {}

export type PlotInfo = {
	index: number,
	model: Model,
	owner: Player?,
	machines: { [string]: { Model } }, -- id de machine -> modèles Blender
	pads: { [string]: Model }, -- id de machine -> bouton d'achat
	slots: { CFrame }, -- emplacements de l'atelier (dans l'ordre de remplissage)
	hidden: Folder, -- rangement des modèles cachés
	ownerLabel: TextLabel?,
}

local plots: { PlotInfo } = {}
local byPlayer: { [Player]: PlotInfo } = {}

local hiddenRoot = Instance.new("Folder")
hiddenRoot.Name = "HiddenPlotModels"
hiddenRoot.Parent = ServerStorage

-- Position locale (x, z) d'un modèle dans la parcelle
local function localXZ(plot: Model, model: Model): Vector2
	local p = plot.WorldPivot:PointToObjectSpace(model.WorldPivot.Position)
	return Vector2.new(p.X, p.Z)
end

local function findModel(plot: Model, name: string, x: number, z: number): Model?
	local target = Vector2.new(x, z)
	for _, child in plot:GetChildren() do
		if child:IsA("Model") and child.Name == name and (localXZ(plot, child) - target).Magnitude < 1 then
			return child
		end
	end
	return nil
end

-- Pièce principale d'un modèle (la plus grosse) : support des prompts et des affichages
function PlotService.mainPart(model: Model): BasePart?
	local best, bestVolume = nil, -1
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > bestVolume then
				best, bestVolume = d, v
			end
		end
	end
	return best
end

local function makeOwnerSign(plot: Model): TextLabel?
	local gate = plot:FindFirstChild("PlotGate")
	local anchor = gate and PlotService.mainPart(gate :: Model)
	if not anchor then
		return nil
	end
	local holder = Instance.new("Attachment")
	holder.Name = "OwnerSign"
	holder.WorldCFrame = (gate :: Model).WorldPivot * CFrame.new(0, 15.5, 0)
	holder.Parent = anchor
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(18, 3)
	gui.LightInfluence = 0
	gui.MaxDistance = 250
	gui.Adornee = holder
	gui.Parent = holder
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = Color3.fromRGB(60, 20, 110)
	label.Text = "Usine libre"
	label.Parent = gui
	return label
end

local function readSlots(plot: Model): { CFrame }
	local spots = plot:FindFirstChild("BrainrotSpots")
	local list = {}
	if not spots then
		return list
	end
	local entries = {}
	for _, v in spots:GetChildren() do
		-- les emplacements sur les convoyeurs (échelle 0.75) servent au décor ; l'atelier = échelle 1
		if v:IsA("CFrameValue") and (v:GetAttribute("Scale") or 1) >= 0.99 then
			table.insert(entries, { n = tonumber(string.match(v.Name, "%d+")) or 0, cf = v.Value })
		end
	end
	table.sort(entries, function(a, b)
		return a.n < b.n
	end)
	for _, e in entries do
		table.insert(list, e.cf)
	end
	return list
end

function PlotService.setup(plotModels: { Model })
	for i, plot in plotModels do
		local hidden = Instance.new("Folder")
		hidden.Name = plot.Name
		hidden.Parent = hiddenRoot

		local info: PlotInfo = {
			index = i,
			model = plot,
			owner = nil,
			machines = {},
			pads = {},
			slots = readSlots(plot),
			hidden = hidden,
			ownerLabel = makeOwnerSign(plot),
		}
		for _, m in Machines.List do
			local list = {}
			for _, ref in m.models do
				local model = findModel(plot, ref.name, ref.x, ref.z)
				if model then
					model:SetAttribute("MachineId", m.id)
					table.insert(list, model)
				else
					warn(`[PlotService] {plot.Name} : modèle {ref.name} introuvable en ({ref.x}, {ref.z})`)
				end
			end
			info.machines[m.id] = list
			if m.pad then
				local pad = plot:FindFirstChild(m.pad)
				if pad and pad:IsA("Model") then
					pad:SetAttribute("MachineId", m.id)
					info.pads[m.id] = pad
				end
			end
		end
		table.insert(plots, info)
		PlotService.reset(info)
	end
end

-- Range toutes les machines et tous les boutons (parcelle vide)
function PlotService.reset(info: PlotInfo)
	for _, list in info.machines do
		for _, model in list do
			model.Parent = info.hidden
		end
	end
	for _, pad in info.pads do
		pad.Parent = info.hidden
	end
	info.owner = nil
	if info.ownerLabel then
		info.ownerLabel.Text = "Usine libre"
	end
	info.model:SetAttribute("OwnerUserId", nil)
end

function PlotService.setMachineVisible(info: PlotInfo, machineId: string, visible: boolean)
	local list: { Model } = info.machines[machineId] or {}
	for _, model in list do
		model.Parent = if visible then info.model else info.hidden
	end
end

function PlotService.setPadVisible(info: PlotInfo, machineId: string, visible: boolean)
	local pad = info.pads[machineId]
	if pad then
		pad.Parent = if visible then info.model else info.hidden
	end
end

function PlotService.claim(player: Player): PlotInfo?
	for _, info in plots do
		if info.owner == nil then
			info.owner = player
			byPlayer[player] = info
			if info.ownerLabel then
				info.ownerLabel.Text = `Usine de {player.DisplayName}`
			end
			info.model:SetAttribute("OwnerUserId", player.UserId)
			return info
		end
	end
	return nil
end

function PlotService.release(player: Player)
	local info = byPlayer[player]
	if info then
		byPlayer[player] = nil
		PlotService.reset(info)
	end
end

function PlotService.get(player: Player): PlotInfo?
	return byPlayer[player]
end

-- Où faire apparaître le joueur : juste après le portail, face aux machines
function PlotService.entryCFrame(info: PlotInfo): CFrame
	return info.model.WorldPivot * CFrame.new(0, 4, 40)
end

return PlotService
