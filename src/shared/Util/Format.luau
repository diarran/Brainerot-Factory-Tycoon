--!strict
-- Format : affichage des nombres pour les joueurs (1 234 -> "1.2K", 3 400 000 -> "3.4M").

local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi" }

function Format.short(n: number): string
	if n ~= n then
		return "0"
	end
	local sign = if n < 0 then "-" else ""
	n = math.abs(n)
	if n < 1000 then
		if n < 10 and n ~= math.floor(n) then
			local text = string.gsub(string.format("%.1f", n), "%.0$", "")
			return sign .. text
		end
		return sign .. tostring(math.floor(n))
	end
	local i = 1
	while n >= 1000 and i < #SUFFIXES do
		n /= 1000
		i += 1
	end
	local text = if n < 10 then string.format("%.2f", n) elseif n < 100 then string.format("%.1f", n) else string.format("%d", math.floor(n))
	if string.find(text, ".", 1, true) then
		text = string.gsub(text, "%.?0+$", "") -- 1.50 -> 1.5 ; 2.00 -> 2 (jamais 100 -> 1 !)
	end
	return sign .. text .. SUFFIXES[i]
end

return Format
