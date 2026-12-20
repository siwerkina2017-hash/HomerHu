--!strict
local Config = {
	MenuKey             = Enum.KeyCode.Insert,

	-- Movement
	Fly_Enabled         = false,
	Fly_Bind            = Enum.KeyCode.F :: Enum.KeyCode?,
	Speed               = 60,
	MinSpeed            = 16,
	MaxSpeed            = 250,

	-- General Visuals
	ESP_Enabled         = false,
	ESP_Bind            = nil :: Enum.KeyCode?,
	ESP_Box             = true,
	ESP_Skeleton        = true,
	ESP_Health          = true,
	ESP_Names           = true,
	ESP_MaxDist         = 2500,
	ESP_MinDist         = 100,
	ESP_MaxCap          = 5000,
	ColorIndex          = 2,

	-- MM2 Role & World ESP
	MM2_ESP_Enabled     = false,
	MM2_ESP_Bind        = nil :: Enum.KeyCode?,
	MM2_ShowMurderer    = true,
	MM2_ShowSheriff     = true,
	MM2_ShowInnocent    = false,
	MM2_Highlight       = true,
	MM2_ChamsAlpha      = 55, -- 0..100 (прозрачность заливки)
	MM2_RoleBox         = true,
	MM2_RoleNames       = true,
	MM2_Tracers         = true,
	MM2_GunDrop_ESP     = true,

	-- MM2 Aimbot
	MM2_Aim_Enabled     = false,
	MM2_Aim_Bind        = nil :: Enum.KeyCode?,
	MM2_Aim_HoldRMB     = true,
	MM2_Aim_FOV         = 180,
	MM2_Aim_ShowFOV     = true,
	MM2_Aim_Smooth      = 35, -- 1..100 (чем меньше, тем резче)
	MM2_Aim_Predict     = 12, -- 0..30 (делится на 100)
	MM2_Aim_WallCheck   = true,
	MM2_Aim_Part        = "UpperTorso", -- "Head" или "UpperTorso"

	-- MM2 Automation (Gun Grab & Coin Farm)
	MM2_AutoGun         = false,
	MM2_AutoGun_Bind    = nil :: Enum.KeyCode?,
	MM2_CoinFarm        = false,
	MM2_CoinFarm_Bind   = nil :: Enum.KeyCode?,
	MM2_FarmSpeed       = 28,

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
