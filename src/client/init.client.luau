-- Brainrot Factory Tycoon : démarrage côté joueur (interface + effets).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hud = require(script:WaitForChild("Hud"))
local WorldFx = require(script:WaitForChild("WorldFx"))
local TrailerDirector = require(script:WaitForChild("TrailerDirector"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")

Hud.start(remotes)
WorldFx.start()
TrailerDirector.start() -- mode tournage de la vidéo (Studio + GameConfig.StudioTrailer uniquement)

remotes:WaitForChild("State").OnClientEvent:Connect(Hud.setState)
remotes:WaitForChild("Coins").OnClientEvent:Connect(Hud.setCoins)
remotes:WaitForChild("Notify").OnClientEvent:Connect(Hud.toast)
remotes:WaitForChild("OpenMenu").OnClientEvent:Connect(Hud.openMenu)
remotes:WaitForChild("Reveal").OnClientEvent:Connect(Hud.reveal)

-- au cas où l'état serait parti avant que l'interface soit prête
task.spawn(function()
	for _ = 1, 20 do
		local ok, result = pcall(function()
			return remotes:WaitForChild("Request"):InvokeServer("GetState")
		end)
		if ok and result and result.ok then
			Hud.setState(result.state)
			return
		end
		task.wait(1)
	end
end)
