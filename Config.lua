--!strict
local Config = {
	MenuKey         = Enum.KeyCode.Insert,

	Fly_Enabled     = false,
	Fly_Bind        = Enum.KeyCode.F :: Enum.KeyCode?,
	Speed           = 60,
	MinSpeed        = 16,
	MaxSpeed        = 250,

	ESP_Enabled     = false,
	ESP_Bind        = nil :: Enum.KeyCode?,
	ESP_Box         = true,
	ESP_Skeleton    = true,
	ESP_Health      = true,
	ESP_Names       = true,
	ESP_MaxDist     = 2500,
	ESP_MinDist     = 100,
	ESP_MaxCap      = 5000,
	ColorIndex      = 2,

	Fling_Enabled   = false,
	Fling_Bind      = Enum.KeyCode.G :: Enum.KeyCode?,
	Fling_Power     = 18000,
	Fling_Min       = 5000,
	Fling_Max       = 50000,
	Fling_NoClip    = true,
	Fling_AntiShake = true,
	Fling_Lock      = false,
	Fling_Target    = nil :: Player?,

	COLOR_PRESETS = {
		{ Name = "Crimson", Color = Color3.fromRGB(255, 70, 85) },
		{ Name = "SkyBlue", Color = Color3.fromRGB(36, 158, 255) },
		{ Name = "Emerald", Color = Color3.fromRGB(58, 226, 120) },
		{ Name = "Amber",   Color = Color3.fromRGB(255, 188, 48) },
		{ Name = "Violet",  Color = Color3.fromRGB(178, 92, 255) },
	},
}

function Config.GetAccentColor(): Color3
	return Config.COLOR_PRESETS[Config.ColorIndex].Color
end

return Config
