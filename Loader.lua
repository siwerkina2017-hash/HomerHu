-- Loader.lua — положить в корень HomerHu и сделать Push

local BASE_URL = "https://githubusercontent.com"
local FILES    = { "Config", "UI", "Flight", "Visuals", "Fling" }

local cache = {}
local virtualFolder = Instance.new("Folder")
virtualFolder.Name = "HomerHub_Virtual"

local function fetch(fileName: string): string
	local url = BASE_URL .. fileName .. "?t=" .. tostring(math.floor(tick()))
	local ok, res = pcall(function()
		return game:HttpGet(url)
	end)
	if not ok or type(res) ~= "string" or res == "" or res:find("^404:") or res:find("^<!DOCTYPE") then
		error("[HomerHub] не удалось скачать: " .. url)
	end
	return res
end

local function makeEnv(inst: Instance)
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

local function loadModule(name: string)
	if cache[name] ~= nil then
		return cache[name]
	end
	local src = fetch(name .. ".lua")
	local fn, err = loadstring(src, "=" .. name .. ".lua")
	if not fn then
		error("[HomerHub] ошибка компиляции " .. name .. ": " .. tostring(err))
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

local mainSrc = fetch("Init.client.lua")
local mainFn, mainErr = loadstring(mainSrc, "=Init.client.lua")
if not mainFn then
	error("[HomerHub] ошибка компиляции Init.client.lua: " .. tostring(mainErr))
end

local mainScript = Instance.new("LocalScript")
mainScript.Name = "Init"
mainScript.Parent = virtualFolder
setfenv(mainFn, makeEnv(mainScript))
mainFn()
