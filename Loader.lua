-- Loader.lua — чистый запуск с принудительной очисткой кэша

local Players = game:GetService("Players")
local pg = Players.LocalPlayer:WaitForChild("PlayerGui")

-- Очистка старого интерфейса и глобальных таблиц кэша
local oldUi = pg:FindFirstChild("HOMERHUB_UI")
if oldUi then oldUi:Destroy() end
_G.HomerHubCache = nil

local HOST   = table.concat({ "raw", "githubusercontent", "com" }, ".")
local OWNER  = "siwerkina2017-hash"
local REPO   = "HomerHu"
local BRANCH = "main"

local BASE_URL = "https://" .. HOST .. "/" .. OWNER .. "/" .. REPO .. "/" .. BRANCH .. "/"
local FILES = { "Config", "UI", "Flight", "MM2", "Visuals" }

local cache = {}
local virtualFolder = Instance.new("Folder")
virtualFolder.Name = "HomerHub_Virtual"

local function fetch(fileName)
	local stamp = tostring(os.time()) .. "_" .. tostring(math.random(100000, 999999))
	local url = BASE_URL .. fileName .. "?nocache=" .. stamp
	local ok, res = pcall(function()
		return game:HttpGet(url, true)
	end)
	if not ok or type(res) ~= "string" or res == "" or res:find("^404:") or res:find("^<!DOCTYPE") then
		error("[HomerHub] ошибка загрузки " .. url .. " -> " .. tostring(res))
	end
	return res
end

local function makeEnv(inst)
	return setmetatable({
		script = inst,
		require = function(target)
			if typeof(target) == "Instance" and target.Parent == virtualFolder then
				return cache[target.Name]
			end
			return require(target)
		end,
	}, { __index = getfenv() })
end

local function loadModule(name)
	if cache[name] ~= nil then
		return cache[name]
	end
	local src = fetch(name .. ".lua")
	local fn, err = loadstring(src, "=" .. name .. ".lua")
	if not fn then
		error("[HomerHub] ошибка синтаксиса в " .. name .. ".lua: " .. tostring(err))
	end
	local mod = Instance.new("ModuleScript")
	mod.Name = name
	mod.Parent = virtualFolder
	setfenv(fn, makeEnv(mod))
	local res = fn()
	cache[name] = res
	return res
end

for _, name in ipairs(FILES) do
	loadModule(name)
end

local initSrc = fetch("Init.client.lua")
local initFn, initErr = loadstring(initSrc, "=Init.client.lua")
if not initFn then
	error("[HomerHub] ошибка синтаксиса в Init.client.lua: " .. tostring(initErr))
end

local initScript = Instance.new("LocalScript")
initScript.Name = "Init"
initScript.Parent = virtualFolder
setfenv(initFn, makeEnv(initScript))
initFn()
