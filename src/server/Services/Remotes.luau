-- Remotes : les canaux entre le serveur et l'interface du joueur (créés au lancement).
--   Request   (RemoteFunction) client -> serveur : action, argument  -> { ok, message }  (ou { ok, state } pour "GetState")
--             actions : "Buy" (id de machine), "Sell" (id de Brainrot), "Collect" (id de générateur), "Home", "GetState",
--                       "Fuse" (liste de 2 ou 3 ids de Brainrots), "Mutate" (id de Brainrot),
--                       "Rebirth" (portail New Reality), "Upgrade" (id d'amélioration, Config/Upgrades),
--                       "ClaimCodex" (id de palier, Config/CodexRewards)
--   GetCodex  (RemoteFunction) client -> serveur : liste des fiches Brainropedia découvertes { Id, Rarity, Mutated, Tags }
--   State     (RemoteEvent)    serveur -> client : état complet (machines, Brainrots, atelier...)
--   Coins     (RemoteEvent)    serveur -> client : BrainCoins + revenu/s (chaque seconde)
--   Notify    (RemoteEvent)    serveur -> client : message à afficher (texte, type)
--   OpenMenu  (RemoteEvent)    serveur -> client : ouvre une fenêtre ("Fusion" / "Mutation" / "Rebirth" / "Upgrades" / "Codex")
--   Reveal    (RemoteEvent)    serveur -> client : grande annonce (fusion, mutation, Rebirth, palier Brainropedia)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = Instance.new("Folder")
folder.Name = "Remotes"

local function make(class: string, name: string)
	local r = Instance.new(class)
	r.Name = name
	r.Parent = folder
	return r
end

local Remotes = {
	Request = make("RemoteFunction", "Request") :: RemoteFunction,
	GetCodex = make("RemoteFunction", "GetCodex") :: RemoteFunction,
	State = make("RemoteEvent", "State") :: RemoteEvent,
	Coins = make("RemoteEvent", "Coins") :: RemoteEvent,
	Notify = make("RemoteEvent", "Notify") :: RemoteEvent,
	OpenMenu = make("RemoteEvent", "OpenMenu") :: RemoteEvent,
	Reveal = make("RemoteEvent", "Reveal") :: RemoteEvent,
}

folder.Parent = ReplicatedStorage

return Remotes
