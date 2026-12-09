--[[
	LevelEditorServer: saves levels built in the editor to the experience's DataStore,
	which Goober Breakout (same experience) reads to add them to the game.

	DataStore "GooberCustomLevels_v1"
	  "Index"        -> { { id, name, width, height, published, updated }, ... }
	  "Level_<id>"   -> { id, name, width, height, gemsRequired, parTime, published, updated,
	                      rows = { top row string, ..., floor row string } }
	Each row is `width` characters from the LevelBuilder legend ("." = empty).
	published = true means "add this level to the game".
]]
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage.Editor.Palette)
local RF = ReplicatedStorage.Editor.LevelEditor

local STORE_NAME = "GooberCustomLevels_v1"
local OWNER_ID = 71814187

Players.CharacterAutoLoads = false -- the editor is all UI, no character needed

local allowed = {}
for i = 1, #Palette.ALLOWED do
	allowed[string.sub(Palette.ALLOWED, i, i)] = true
end

-- probe the DataStore once; fall back to memory (lost on stop) if it's unavailable
local store, online, reason = nil, false, nil
do
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore(STORE_NAME)
		store:GetAsync("Index")
	end)
	online = ok
	if not ok then
		reason = tostring(err)
		warn("[LevelEditor] DataStore unavailable, levels only last until you stop: " .. reason)
	end
end
local mem = {}

local function get(key)
	if not online then
		return mem[key]
	end
	return store:GetAsync(key)
end
local function set(key, value)
	if not online then
		mem[key] = value
		return
	end
	store:SetAsync(key, value)
end
local function remove(key)
	if not online then
		mem[key] = nil
		return
	end
	store:RemoveAsync(key)
end
local function updateIndex(fn)
	if not online then
		mem.Index = fn(mem.Index or {})
		return
	end
	store:UpdateAsync("Index", function(old)
		return fn(old or {})
	end)
end

local function canEdit(player)
	return RunService:IsStudio() or player.UserId == OWNER_ID or player.UserId == game.CreatorId
end

local function validId(id)
	return type(id) == "string" and #id <= 16 and string.match(id, "^%w+$") ~= nil
end

local function clean(d)
	if type(d) ~= "table" then
		return nil, "bad data"
	end
	local W, H = tonumber(d.width), tonumber(d.height)
	if not W or not H then
		return nil, "bad size"
	end
	W, H = math.floor(W), math.floor(H)
	if W < 10 or W > 200 or H < 8 or H > 60 then
		return nil, "size must be 10-200 wide and 8-60 tall"
	end
	if type(d.rows) ~= "table" or #d.rows ~= H then
		return nil, "bad rows"
	end
	local counts = {}
	local rows = {}
	for i = 1, H do
		local r = d.rows[i]
		if type(r) ~= "string" or #r ~= W then
			return nil, "bad row " .. i
		end
		for j = 1, W do
			local ch = string.sub(r, j, j)
			if not allowed[ch] then
				return nil, "bad cell '" .. ch .. "'"
			end
			counts[ch] = (counts[ch] or 0) + 1
		end
		rows[i] = r
	end
	local name = string.gsub(string.sub(tostring(d.name or ""), 1, 40), "^%s*(.-)%s*$", "%1")
	if name == "" then
		name = "Untitled"
	end
	local published = d.published == true and (counts.P or 0) == 1 and (counts.E or 0) >= 1
	return {
		id = validId(d.id) and d.id or nil,
		name = name,
		width = W,
		height = H,
		gemsRequired = math.clamp(math.floor(tonumber(d.gemsRequired) or 3), 0, 99),
		parTime = math.clamp(math.floor(tonumber(d.parTime) or 60), 10, 900),
		published = published,
		rows = rows,
		version = 1,
		updated = os.time(),
	}
end

local actions = {}

function actions.Hello()
	return { online = online, reason = reason }
end

function actions.List()
	local index = get("Index") or {}
	table.sort(index, function(a, b)
		return (a.updated or 0) > (b.updated or 0)
	end)
	return index
end

function actions.Load(_, id)
	if not validId(id) then
		return nil
	end
	return get("Level_" .. id)
end

function actions.Save(_, data)
	local lvl, err = clean(data)
	if not lvl then
		return { ok = false, err = err }
	end
	lvl.id = lvl.id or string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 10)
	set("Level_" .. lvl.id, lvl)
	updateIndex(function(index)
		local entry = { id = lvl.id, name = lvl.name, width = lvl.width, height = lvl.height, published = lvl.published, updated = lvl.updated }
		for i, e in index do
			if e.id == lvl.id then
				index[i] = entry
				return index
			end
		end
		table.insert(index, entry)
		return index
	end)
	return { ok = true, id = lvl.id, published = lvl.published, online = online }
end

function actions.Delete(_, id)
	if not validId(id) then
		return { ok = false }
	end
	remove("Level_" .. id)
	updateIndex(function(index)
		for i = #index, 1, -1 do
			if index[i].id == id then
				table.remove(index, i)
			end
		end
		return index
	end)
	return { ok = true }
end

function actions.SetPublished(player, id, on)
	local lvl = actions.Load(player, id)
	if not lvl then
		return { ok = false, err = "not found" }
	end
	lvl.published = on == true
	return actions.Save(player, lvl)
end

RF.OnServerInvoke = function(player, action, ...)
	if not canEdit(player) then
		return nil
	end
	local fn = actions[action]
	if not fn then
		return nil
	end
	local ok, res = pcall(fn, player, ...)
	if not ok then
		warn("[LevelEditor] " .. tostring(action) .. " failed: " .. tostring(res))
		return { ok = false, err = "DataStore error, try again" }
	end
	return res
end
