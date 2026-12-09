--!strict
-- Catalog : accès rapide aux données de BrainrotCatalog.json
-- (corps, têtes, accessoires, effets, couleurs, raretés).
-- Toutes les autres parties du jeu passent par ce module, jamais par le JSON directement.

local Data = require(script.Parent.Parent.Data.BrainrotCatalog)

export type Primitive = {
	shape: string, -- "Block" | "Ball" | "Cylinder" | "Wedge"
	size: { number },
	pos: { number },
	rot: { number }?,
	color: string, -- "P" (couleur principale) ou "#rrggbb"
	material: string?,
	scaleX: boolean?,
}

export type Entry = {
	id: string,
	name: string,
	weight: number,
	mult: number,
	[string]: any,
}

local Catalog = {}

Catalog.Raw = Data
Catalog.Rarities = Data.rarities :: { Entry }
Catalog.Effects = Data.effects :: { Entry }
Catalog.Colors = Data.colors :: { Entry }
Catalog.Bodies = Data.bodies :: { Entry }
Catalog.Heads = Data.heads :: { Entry }
Catalog.Accessories = Data.accessories :: { Entry }

local function indexById(list: { Entry }): { [string]: Entry }
	local map = {}
	for _, entry in list do
		map[entry.id] = entry
	end
	return map
end

local byId = {
	Rarity = indexById(Catalog.Rarities),
	Effect = indexById(Catalog.Effects),
	Color = indexById(Catalog.Colors),
	Body = indexById(Catalog.Bodies),
	Head = indexById(Catalog.Heads),
	Accessory = indexById(Catalog.Accessories),
}

-- Catalog.get("Body", "Shark") -> entrée ou nil
function Catalog.get(kind: string, id: string): Entry?
	local map = byId[kind]
	return map and map[id] or nil
end

-- Ordre de la rareté (1 = Commun ... 6 = Impossible)
function Catalog.rarityRank(rarityId: string): number
	for i, r in Catalog.Rarities do
		if r.id == rarityId then
			return i
		end
	end
	return 1
end

-- Nombre de fiches possibles dans le Brainropedia (corps x têtes x accessoires)
function Catalog.codexSize(): number
	return #Catalog.Bodies * #Catalog.Heads * #Catalog.Accessories
end

return Catalog
