--!strict
local Players = game:GetService("Players")
local Config  = require(script.Parent:WaitForChild("Config"))

local MM2 = {}

export type RoleInfo = {
	role: string,
	color: Color3,
}

local ROLE_COLORS = {
	Murderer = Color3.fromRGB(255, 55, 70),
	Sheriff  = Color3.fromRGB(45, 145, 255),
	Hero     = Color3.fromRGB(255, 200, 45),
	Innocent = Color3.fromRGB(65, 225, 115),
}

local function hasToolNamed(p: Player, toolName: string): boolean
	local bp = p:FindFirstChildOfClass("Backpack")
	if bp and bp:FindFirstChild(toolName) then
		return true
	end
	local char = p.Character
	if char and char:FindFirstChild(toolName) then
		return true
	end
	return false
end

local function sheriffAlive(): boolean
	for _, p in Players:GetPlayers() do
		local r = p:GetAttribute("Role")
		if r == "Sheriff" then
			local char = p.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				return true
			end
		end
	end
	return false
end

function MM2.GetRole(p: Player): RoleInfo
	-- 1. Проверка по инструментам в рюкзаке или руках (работает в любой версии MM2)
	if hasToolNamed(p, "Knife") then
		return { role = "MURDERER", color = ROLE_COLORS.Murderer }
	end
	if hasToolNamed(p, "Gun") then
		local attr = p:GetAttribute("Role")
		if attr == "Hero" or (attr ~= "Sheriff" and not sheriffAlive()) then
			return { role = "HERO", color = ROLE_COLORS.Hero }
		end
		return { role = "SHERIFF", color = ROLE_COLORS.Sheriff }
	end

	-- 2. Резервная проверка по атрибутам игрока (если оружие ещё не выдано в начале раунда)
	local roleAttr = p:GetAttribute("Role")
	if roleAttr == "Murderer" then
		return { role = "MURDERER", color = ROLE_COLORS.Murderer }
	elseif roleAttr == "Sheriff" then
		return { role = "SHERIFF", color = ROLE_COLORS.Sheriff }
	elseif roleAttr == "Hero" then
		return { role = "HERO", color = ROLE_COLORS.Hero }
	end

	return { role = "INNOCENT", color = ROLE_COLORS.Innocent }
end

function MM2.ShouldRender(info: RoleInfo): boolean
	if not Config.MM2_ESP_Enabled then
		return false
	end
	if info.role == "INNOCENT" and not Config.MM2_ShowInnocent then
		return false
	end
	return true
end

return MM2
