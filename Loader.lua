-- Loader.lua — положить в корень siwerkina2017-hash/HomerHu (ветка main)

local HOST   = table.concat({ "raw", "githubusercontent", "com" }, ".")
local OWNER  = "siwerkina2017-hash"
local REPO   = "HomerHu"
local BRANCH = "main"

local BASE_URL = "https://" .. HOST .. "/" .. OWNER .. "/" .. REPO .. "/" .. BRANCH .. "/"
local FILES    = { "Config", "UI", "Flight", "Visuals", "Fling" }

local cache = {}
local virtualFolder = Instance.new("Folder")
virtualFolder.Name = "HomerHub_Virtual"

local function fetch(fileName)
	local url = BASE_URL .. fileName .. "?t=" .. tostring(math.floor(tick()))
	local ok, res = pcall(function()
		return game:HttpGet(url)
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
