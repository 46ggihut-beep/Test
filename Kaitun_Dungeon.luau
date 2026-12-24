--[[ ===========================================================================
  KAITUN DUNGEON — Blox Fruits (Sea 3, Simulation Hub) — bản UI (không dùng config)
  Chạy cùng 1 script trên TẤT CẢ các acc. Mỗi acc có UI + file save riêng
  (TopiHub/<tên acc>-KaitunDungeon.json), chỉnh trong tab Home / Setting.
    - Owner (chọn ở dropdown Owner) : đợi đủ acc join, bay tới pad trống, chọn độ khó, Start
    - Acc khác                      : đợi owner đứng lên pad rồi bay tới pad đó
  Code tween / attack là bản tách nguyên văn từ core.lua; UI + save dùng đúng
  thư viện UI, API UI và cách SaveSettings của core.
=========================================================================== ]]

-- ====================== CHẠY LẠI = THAY THẾ LẦN CŨ ======================
-- Chạy script lần 2 sẽ dừng toàn bộ lần cũ (luồng, connection, tween, noclip) rồi chạy bản mới.
local KDRT
do
	local g = getgenv()
	if type(g.__KD_Shutdown) == "function" then
		pcall(g.__KD_Shutdown)
		print("[KaitunDungeon] đã dừng lần chạy cũ, thay bằng lần chạy mới")
	end
	local realEnv = (getfenv and getfenv(1)) or _G
	local realTask = task
	local rt = { alive = true, conns = {}, threads = setmetatable({}, { __mode = "k" }), main = coroutine.running() }
	KDRT = rt
	function rt.track(c)
		if c then
			rt.conns[#rt.conns + 1] = c
		end
		return c
	end
	local function shutdown()
		if not rt.alive then
			return
		end
		rt.alive = false
		if g.__KD_Shutdown == shutdown then
			g.__KD_Shutdown = nil
		end
		pcall(function() g.TweenManager.CancelTweenOnly() end)
		for _, k in ipairs({ "TweenBoat", "TweenBoatBack", "TweenBoatToFrozen" }) do
			pcall(function()
				if g[k] then
					g[k]:Pause()
					g[k]:Cancel()
				end
				g[k] = nil
			end)
		end
		pcall(function() g.BoatTween.Reset() end)
		pcall(function()
			if g.__KD_Gui then
				g.__KD_Gui:Destroy()
			end
			g.__KD_Gui = nil
		end)
		for _, c in ipairs(rt.conns) do
			pcall(function() c:Disconnect() end)
		end
		rt.conns = {}
		pcall(function()
			if g.__NOCLIP_STEPPED then
				g.__NOCLIP_STEPPED:Disconnect()
			end
			g.__NOCLIP_STEPPED = nil
		end)
		for _, k in ipairs({ "noclip", "AutoDungeonNextFloor", "ReadyToDodge", "Doding", "__BF_TELEPORTING" }) do
			g[k] = nil
			pcall(function() realEnv[k] = nil end)
		end
		pcall(function()
			local char = game:GetService("Players").LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hrp then
				local ff = hrp:FindFirstChild("FloatForce")
				if ff then ff:Destroy() end
				hrp.Anchored = false
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.AssemblyAngularVelocity = Vector3.zero
				pcall(function() game:GetService("CollectionService"):RemoveTag(hrp, "Teleporting") end)
			end
			if hum then
				hum.PlatformStand = false
			end
			if char then
				for _, p in ipairs(char:GetDescendants()) do
					if p:IsA("BasePart") then
						p.CanCollide = true
					end
				end
			end
		end)
		local me = coroutine.running()
		for th in pairs(rt.threads) do
			if th ~= me then
				pcall(realTask.cancel, th)
			end
		end
		if rt.main and rt.main ~= me then
			pcall(realTask.cancel, rt.main)
		end
	end
	g.__KD_Shutdown = shutdown
	rt.shutdown = shutdown
	if setfenv then
		local function wrap(f, ...)
			if type(f) ~= "function" then
				return f, ...
			end
			return function(...)
				if rt.alive then
					return f(...)
				end
			end, ...
		end
		local function track(th)
			if type(th) == "thread" then
				rt.threads[th] = true
			end
			return th
		end
		local shimTask = setmetatable({
			spawn = function(f, ...) if not rt.alive then return end return track(realTask.spawn(wrap(f, ...))) end,
			defer = function(f, ...) if not rt.alive then return end return track(realTask.defer(wrap(f, ...))) end,
			delay = function(t, f, ...) if not rt.alive then return end return track(realTask.delay(t, wrap(f, ...))) end,
		}, { __index = realTask })
		local function legacySpawn(f, ...)
			if not rt.alive then return end
			return track(realTask.delay(0, wrap(f, ...)))
		end
		local shim = setmetatable({
			task = shimTask,
			spawn = legacySpawn,
			delay = shimTask.delay,
		}, { __index = realEnv, __newindex = realEnv })
		setfenv(1, shim)
	else
		warn("[KaitunDungeon] executor không có setfenv: chạy lại có thể không dừng hết lần cũ")
	end
end
-- connect có theo dõi, để lần chạy sau ngắt được
local function __KDC(sig, fn)
	return KDRT.track(sig:Connect(fn))
end


repeat
	task.wait()
until game:IsLoaded() and game.Players.LocalPlayer

-- ---- trạng thái dùng chung ----
local KD = { InDungeon = false, FarmAt = 0, Status = "" }
local t = game.Players.LocalPlayer


-- ============================ SETTINGS + UI (theo cách của core) ============================
-- Settings / SaveSettings / ReadSetting: cùng cách lưu như core (file JSON riêng cho từng acc)
local KD_Http = game:GetService("HttpService")
FolderName = "TopiHub"
SaveFileName = t.Name .. "-KaitunDungeon.json"
Settings = {}
function SaveSettings(b, v, sub)
	if sub ~= nil then
		Settings[b] = Settings[b] or {}
		Settings[b][v] = sub
	elseif b ~= nil then
		Settings[b] = v
	end
	pcall(function()
		if not isfolder(FolderName) then
			makefolder(FolderName)
		end
		writefile(FolderName .. "/" .. SaveFileName, KD_Http:JSONEncode(Settings))
	end)
end
function ReadSetting(tries)
	tries = tries or 0
	local ok, data = pcall(function()
		if not isfolder(FolderName) then
			makefolder(FolderName)
		end
		return KD_Http:JSONDecode(readfile(FolderName .. "/" .. SaveFileName))
	end)
	if ok and type(data) == "table" then
		return data
	end
	if tries >= 3 then
		return {}
	end
	SaveSettings()
	return ReadSetting(tries + 1)
end
Settings = ReadSetting()
-- giá trị cố định cho code tween/attack gốc
for k, v in pairs({
	["Speed Tween "] = 190,
	["Use Boat Tween"] = false,
	["Value Speed Tween Boat"] = 280,
	["Use Portal Teleport"] = false,
	["Use Submarine Teleport"] = false,
	["Reset Teleport"] = false,
	["Teleport Y"] = false,
	["Attack No Animation "] = true,
	["Time Delay Kill"] = 5,
	["Bring Mob Count"] = 10,
	["Auto Attack Dungeon"] = false,
}) do
	Settings[k] = v
end
-- mặc định: chỉ gán khi chưa có giá trị đã lưu
for k, v in pairs({
	["Select Weapon"] = "Melee",
	["Aura T-rex"] = false,
	["KD V3"] = true,
	["KD V4"] = true,
	["KD Difficulty"] = "Normal",
	["KD Auto Farm"] = false,
}) do
	if Settings[k] == nil then
		Settings[k] = v
	end
end
if type(Settings["KD Joins"]) ~= "table" then
	Settings["KD Joins"] = {}
end
if not table.find({ "Melee", "Sword", "Blox Fruit" }, Settings["Select Weapon"]) then
	Settings["Select Weapon"] = "Melee"
end
if not table.find({ "Normal", "Hard", "Challenge" }, Settings["KD Difficulty"]) then
	Settings["KD Difficulty"] = "Normal"
end
Settings["Select Weapon Dungeon"] = Settings["Select Weapon"]
getgenv().Settings = Settings

-- Thứ tự card mặc định theo weapon / aura (key của ExplorerBuffs); acc nào tự chọn thì dùng KD Cards
KD.CardKeys = {
	"Lifesteal", "AllCooldown", "AttackSpeedMultiplier", "FruitTAPCooldown", "Armor", "Sniper",
	"Overflow", "Gun", "Sword", "Melee", "Fruit", "Defense",
}
function KD.DefaultCards()
	local w = Settings["Select Weapon"]
	if w == "Blox Fruit" then
		return { "FruitTAPCooldown", "Lifesteal", "Fruit", "Overflow", "Defense" }
	end
	local main = (w == "Sword") and "Sword" or "Melee"
	if Settings["Aura T-rex"] then
		return { "FruitTAPCooldown", "Fruit", "AttackSpeedMultiplier", "Lifesteal", main, "Overflow", "Defense" }
	end
	return { "AttackSpeedMultiplier", "Lifesteal", main, "Overflow", "Defense" }
end
function KD.CardOrder()
	local c = Settings["KD Cards"]
	if type(c) == "table" and #c > 0 then
		return c
	end
	return KD.DefaultCards()
end

local function KDStatus(msg)
	if KD.Status ~= msg then
		KD.Status = msg
		print("[KaitunDungeon] " .. msg)
		pcall(function()
			if KD.StatusLabel then
				KD.StatusLabel:SetText("Status: " .. msg)
			end
		end)
	end
end

-- Thư viện UI + API UI của core (nguyên văn core.lua:803-1476)
-- ----- core.lua:803-867 (BF_LoadUILibrary) -----
function BF_LoadUILibrary()
	local URL = "https://raw.githubusercontent.com/46ggihut-beep/TopiUI/refs/heads/main/TopiUI_Lib.lua"
	local CACHE = "TopiHub/topiui_lib_cache.lua"
	local lastErr = "unknown"
	local function build(src)
		if type(src) ~= "string" or #src < 200 then
			lastErr = "empty/short response"
			return nil
		end
		local head = src:sub(1, 300):lower()
		if head:find("<!doctype", 1, true) or head:find("<html", 1, true) then
			lastErr = "html response (rate limit / challenge)"
			return nil
		end
		local fn, cerr = loadstring(src)
		if not fn then
			lastErr = "compile: " .. tostring(cerr)
			return nil
		end
		local ok, lib = pcall(fn)
		if ok and lib then
			return lib
		end
		lastErr = "run: " .. tostring(lib)
		return nil
	end
	for attempt = 1, 6 do
		local ok, body = pcall(function()
			return game:HttpGet(URL, true)
		end)
		if ok then
			local lib = build(body)
			if lib then
				pcall(function()
					if not isfolder("TopiHub") then
						makefolder("TopiHub")
					end
					writefile(CACHE, body)
				end)
				return lib
			end
		else
			lastErr = tostring(body)
		end
		warn(("[TopiFix] tai UI that bai (lan %d/6): %s"):format(attempt, lastErr))
		task.wait(math.min(attempt, 3))
	end
	local okc, cached = pcall(readfile, CACHE)
	if okc then
		local lib = build(cached)
		if lib then
			warn("[TopiFix] dung UI library tu cache")
			return lib
		end
	end
	getgenv().LoadScript = nil
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = "Topi Hub",
			Text = "Khong tai duoc UI (" .. tostring(lastErr):sub(1, 60) .. "). Hay execute lai.",
			Duration = 10,
		})
	end)
	error("[TopiFix] Khong tai duoc UI library: " .. tostring(lastErr), 0)
end
local A
-- ----- core.lua:868-1476 (UI API (A)) -----
A = (function()
	local Library = BF_LoadUILibrary()
	pcall(function() getgenv().__BF_RT.ui.Library = Library end)
	local UIS = game:GetService("UserInputService")
	local API = { Options = {} }
	local Options = API.Options
	Library.AutoSave = false
	Library.Settings = {}
	local LOGO = "rbxassetid://77671524243147"
	local uid = 0
	local function nextIdx(title)
		uid = uid + 1
		return title .. "#" .. uid
	end
	local function pick(a, b)
		if b ~= nil then
			return b
		end
		return a
	end
	local function fire(cb, ...)
		if not cb then
			return
		end
		local args = table.pack(...)
		task.defer(function()
			local ok, err = pcall(cb, table.unpack(args, 1, args.n))
			if not ok then
				warn("[TopiUI] initial callback error:", err)
			end
		end)
	end
	local function normList(list)
		local names, states = {}, {}
		if type(list) ~= "table" then
			return names, states
		end
		if #list > 0 then
			for _, v in ipairs(list) do
				local n = tostring(v)
				if states[n] == nil then
					names[#names + 1] = n
					states[n] = false
				end
			end
		else
			for k, v in pairs(list) do
				local n = tostring(k)
				names[#names + 1] = n
				states[n] = (v == true)
			end
			table.sort(names)
		end
		return names, states
	end
	local function roundingFor(precise, minV, maxV)
		if not precise then
			return 0
		end
		if (maxV - minV) <= 10 then
			return 2
		end
		return 1
	end
	local SKILL_RANK = { Z = 1, X = 2, C = 3, V = 4, F = 5 }
	local function keyLess(a, b)
		local ra, rb = SKILL_RANK[a], SKILL_RANK[b]
		if ra and rb then
			return ra < rb
		end
		if ra then
			return true
		end
		if rb then
			return false
		end
		return a < b
	end
	local function makeSection(box, pageName, secName)
		local sec = {}
		local function reg(title, kind, extra)
			local o = extra or {}
			o.type = kind
			o.Page_Name = pageName
			o.Section_Name = secName
			Options[title] = o
			return o
		end
		function sec.CreateToggle(s, cb)
			local title = tostring(s.Title or s.Text or "")
			local default = (s.Default == true)
			local opt = reg(title, "toggle", { value = default })
			local ready = false
			local ret = box:AddToggle(nextIdx(title), {
				Title = title,
				Description = s.Desc or s.Description,
				Default = default,
				Callback = function(v)
					opt.value = v
					if ready and cb then
						cb(v)
					end
				end,
			})
			ready = true
			local obj = {}
			function obj.SetStage(a, b)
				ret:SetValue(pick(a, b) and true or false)
			end
			opt.FunctionCreate = obj
			if default then
				fire(cb, true)
			end
			return obj
		end
		function sec.CreateButton(s, cb)
			local title = tostring(s.Title or s.Text or "")
			reg(title, "button", {})
			box:AddButton({
				Title = title,
				Description = s.Desc or s.Description,
				Callback = function()
					if cb then
						cb()
					end
				end,
			})
			return {}
		end
		function sec.CreateLabel(s)
			local title = tostring(s.Title or s.Text or "")
			local opt = reg(title, "textlabel", { text = title })
			local ret = box:AddParagraph({ Title = title })
			local obj = {}
			function obj.SetText(a, b)
				local t = tostring(pick(a, b))
				opt.text = t
				ret:SetTitle(t)
			end
			function obj.GetText()
				return opt.text
			end
			function obj.SetColor() end
			opt.FunctionCreate = obj
			return obj
		end
		function sec.CreateSlider(s, cb)
			local title = tostring(s.Title or s.Text or "")
			local minV = tonumber(s.Min) or 0
			local maxV = tonumber(s.Max) or 100
			local default = math.clamp(tonumber(s.Default) or minV, minV, maxV)
			local rounding = roundingFor(s.Precise, minV, maxV)
			local step = rounding > 0 and (10 ^ -rounding) or 1
			local opt = reg(title, "slider", { min = minV, max = maxV, step = step, value = default })
			local ready = false
			local ret = box:AddSlider(nextIdx(title), {
				Title = title,
				Min = minV,
				Max = maxV,
				Default = default,
				Rounding = rounding,
				Callback = function(v)
					opt.value = v
					if ready and cb then
						cb(v)
					end
				end,
			})
			ready = true
			local obj = {}
			function obj.SetValue(a, b)
				ret:SetValue(pick(a, b), false, true)
			end
			opt.FunctionCreate = obj
			fire(cb, default)
			return obj
		end
		function sec.CreateBox(s, cb)
			local title = tostring(s.Title or s.Text or "")
			local default = s.Default
			if default ~= nil then
				default = tostring(default)
			end
			local opt = reg(title, "box", { value = default or "" })
			local ret = box:AddInput(nextIdx(title), {
				Title = title,
				Placeholder = s.Placeholder or "",
				Numeric = (s.Number == true),
				Default = default,
				Finished = true,
				Callback = function(v)
					opt.value = v
					if cb then
						cb(v)
					end
				end,
			})
			local obj = {}
			function obj.SetValue(a, b)
				local v = tostring(pick(a, b))
				ret:SetValue(v)
				opt.value = v
				if cb then
					task.spawn(cb, v)
				end
			end
			opt.FunctionCreate = obj
			if default and default ~= "" then
				fire(cb, default)
			end
			return obj
		end
		function sec.CreateBind(s, cb)
			local title = tostring(s.Title or s.Text or "")
			local raw = s.Key or s.Default
			local keyName = "LeftControl"
			if typeof(raw) == "EnumItem" then
				keyName = raw.Name
			elseif type(raw) == "string" and raw ~= "" then
				keyName = raw
			end
			local guiToggle = (title == "Toggle GUI")
			local current = keyName
			local ret = box:AddKeybind(nextIdx(title), {
				Title = title,
				Default = keyName,
				Callback = function(name)
					current = name
					if guiToggle and API.Window then
						API.Window.MinimizeKey = name
					end
				end,
			})
			if not guiToggle and cb then
				UIS.InputBegan:Connect(function(input)
					if Library.Unloaded then
						return
					end
					if input.UserInputType ~= Enum.UserInputType.Keyboard then
						return
					end
					if UIS:GetFocusedTextBox() or (Library.BindCount or 0) > 0 then
						return
					end
					if input.KeyCode.Name == current then
						task.spawn(cb)
					end
				end)
			end
			return ret or {}
		end
		local function multiDropdown(s, cb)
			local title = tostring(s.Title or s.Text or "")
			local prio = (s.Priority == true)
			local names, states = normList(s.List)
			local init = {}
			if prio then
				if type(s.Default) == "table" then
					for _, n in ipairs(s.Default) do
						n = tostring(n)
						if states[n] ~= nil then
							init[#init + 1] = n
						end
					end
				end
			else
				local picked, hasDefault = {}, false
				if type(s.Default) == "table" then
					if #s.Default > 0 then
						for _, n in ipairs(s.Default) do
							picked[tostring(n)] = true
							hasDefault = true
						end
					else
						for k, v in pairs(s.Default) do
							hasDefault = true
							if v == true then
								picked[tostring(k)] = true
							end
						end
					end
				end
				for _, n in ipairs(names) do
					if hasDefault then
						states[n] = picked[n] == true
					end
					if states[n] then
						init[#init + 1] = n
					end
				end
			end
			local opt = reg(title, prio and "priority_dropdown" or "multi_toggle", {
				list = names,
				value = prio and table.clone(init) or table.clone(states),
			})
			local r
			local silent = true
			local prev = {}
			local function setPrev(list)
				prev = {}
				for _, n in ipairs(list) do
					prev[n] = true
				end
			end
			setPrev(init)
			r = box:AddDropdown(nextIdx(title), {
				Title = title,
				Values = names,
				Multi = true,
				ClickOrder = prio,
				Default = init,
				Callback = function(val)
					if silent then
						return
					end
					local changes = {}
					for n in pairs(val) do
						if not prev[n] then
							changes[#changes + 1] = { n, true }
						end
					end
					for n in pairs(prev) do
						if not val[n] then
							changes[#changes + 1] = { n, false }
						end
					end
					prev = table.clone(val)
					if prio then
						local ord = {}
						for _, n in ipairs(r.Order or {}) do
							if val[n] then
								ord[#ord + 1] = n
							end
						end
						opt.value = table.clone(ord)
						if cb then
							cb(table.clone(ord))
						end
					else
						for _, c in ipairs(changes) do
							opt.value[c[1]] = c[2]
							if cb then
								cb(c[1], c[2])
							end
						end
					end
				end,
			})
			silent = false
			local obj = {}
			function obj.GetNewList(a, b)
				local ns, st = normList(pick(a, b))
				local initial = {}
				for _, n in ipairs(ns) do
					if st[n] then
						initial[#initial + 1] = n
					end
				end
				silent = true
				r.Values = ns
				r:SetValue(initial)
				silent = false
				setPrev(initial)
				opt.list = ns
				opt.value = prio and table.clone(initial) or table.clone(st)
			end
			function obj.SetValue(a, b)
				local v = pick(a, b)
				local list = {}
				if type(v) == "table" then
					if #v > 0 then
						for _, n in ipairs(v) do
							list[#list + 1] = tostring(n)
						end
					else
						for _, n in ipairs(r.Values) do
							if v[n] == true then
								list[#list + 1] = n
							end
						end
					end
				elseif v ~= nil then
					for _, n in ipairs(r.Values) do
						if r.Value[n] then
							list[#list + 1] = n
						end
					end
					local add = tostring(v)
					if not table.find(list, add) then
						list[#list + 1] = add
					end
				end
				local valid = {}
				for _, n in ipairs(list) do
					if table.find(r.Values, n) then
						valid[#valid + 1] = n
					end
				end
				r:SetValue(valid)
			end
			opt.FunctionCreate = obj
			return obj
		end
		local function sliderDropdown(s, cb)
			local title = tostring(s.Title or s.Text or "")
			local list = s.List or {}
			local keys = {}
			for k in pairs(list) do
				keys[#keys + 1] = k
			end
			table.sort(keys, function(x, y)
				return keyLess(tostring(x), tostring(y))
			end)
			local items, byName, nameByKey = {}, {}, {}
			for _, k in ipairs(keys) do
				local it = list[k]
				local minV = it.Min or 0
				local maxV = it.Max or 100
				local nm = tostring(it.Title or it.KeyName or k)
				items[#items + 1] = {
					Name = nm,
					Min = minV,
					Max = maxV,
					Default = it.Default,
					Rounding = roundingFor(it.Precise, minV, maxV),
					Suffix = it.Suffix,
				}
				byName[nm] = { key = k, item = it }
				nameByKey[tostring(k)] = nm
				nameByKey[nm] = nm
			end
			local opt = reg(title, "slider_dropdown", { list = list })
			local ready = false
			local ret = box:AddSliderDropdown(nextIdx(title), {
				Title = title,
				Description = s.Desc or s.Description,
				Items = items,
				Callback = function(_, name, value)
					if not ready then
						return
					end
					local e = byName[name]
					if not e then
						return
					end
					e.item.Default = value
					if cb then
						cb(e.key, e.item)
					end
				end,
			})
			ready = true
			opt.value = ret.Value
			local obj = {}
			function obj.SetSubValue(a, b, c)
				local k, v = a, b
				if a == obj then
					k, v = b, c
				end
				local nm = nameByKey[tostring(k)]
				if nm then
					ret:SetItem(nm, v)
				end
			end
			function obj.GetNewList()
				warn("[TopiUI] slider dropdown khong ho tro GetNewList")
			end
			opt.FunctionCreate = obj
			return obj
		end
		function sec.CreateDropdown(s, cb)
			if s.Slider then
				return sliderDropdown(s, cb)
			end
			if s.Selected or s.Priority then
				return multiDropdown(s, cb)
			end
			local title = tostring(s.Title or s.Text or "")
			local names = normList(s.List)
			local def = s.Default
			if type(def) == "number" then
				def = names[def]
			elseif type(def) ~= "string" then
				def = nil
			end
			if def and not table.find(names, def) then
				def = nil
			end
			local opt = reg(title, "dropdown", { list = names, value = def })
			local silent = true
			local ret = box:AddDropdown(nextIdx(title), {
				Title = title,
				Values = names,
				Default = def,
				Callback = function(v)
					if silent then
						return
					end
					opt.value = v
					if cb then
						cb(v)
					end
				end,
			})
			silent = false
			local obj = {}
			function obj.GetNewList(a, b)
				local ns = normList(pick(a, b))
				opt.list = ns
				opt.value = nil
				silent = true
				ret.Values = ns
				ret:SetValue(nil)
				silent = false
			end
			function obj.SetValue(a, b)
				local v = pick(a, b)
				if v ~= nil then
					ret:SetValue(tostring(v))
				end
			end
			function obj.GetValue()
				return opt.value
			end
			opt.FunctionCreate = obj
			if def then
				fire(cb, def)
			end
			return obj
		end
		return sec
	end
	function API.CreateMain(_)
		local Window = Library:CreateWindow({
			Title = "Topi Hub",
			SubTitle = "Blox Fruit by wzarii",
			Size = UDim2.fromOffset(500, 400),
			TabWidth = 180,
			MinimizeKey = Enum.KeyCode.LeftControl,
			ToggleImage = LOGO,
		})
		API.Library = Library
		API.Window = Window
		pcall(function()
			API.Gui = Window.Main:FindFirstAncestorWhichIsA("ScreenGui")
		end)
		pcall(function()
			local rt = getgenv().__BF_RT
			if not rt then return end
			rt.ui.Library, rt.ui.Gui = Library, API.Gui
			if API.Gui then
				rt.track(API.Gui.Destroying:Connect(function()
					rt.shutdown()
				end))
			end
			task.spawn(function()
				while rt.alive do
					task.wait(0.5)
					local gone = false
					if Library.Unloaded == true then
						gone = true
					elseif API.Gui and not API.Gui.Parent then
						gone = true
					end
					if gone then
						rt.shutdown()
						break
					end
				end
			end)
		end)
		task.delay(1, function()
			pcall(function()
				Library:Notify({
					Title = "Topi Hub",
					Content = "Bam logo hoac phim LeftControl de an / hien GUI.",
					Duration = 5,
				})
			end)
		end)
		local main = {}
		function main.CreatePage(s)
			local name = tostring(s.Page_Name or s.Page_Title or "Page")
			local tab = Window:AddTab({ Title = name })
			local page = {}
			function page.CreateSection(secName)
				local box = tab:AddSection(tostring(secName))
				return makeSection(box, name, tostring(secName))
			end
			return page
		end
		return main
	end
	function API.CreateNoti(s)
		s = s or {}
		local title = s.Title
		if title == nil or title == "" or title == "TopiHub" then
			title = "TopiHub"
		end
		pcall(function()
			Library:Notify({
				Title = title,
				Content = s.Description or s.Desc or s.Content or "",
				Duration = s.Duration or s.ShowTime or 5,
			})
		end)
	end
	return API
end)()

-- ===== UI kaitun (dùng API Main/CreatePage/CreateSection/... của core) =====
do
	local Players = game:GetService("Players")
	local Main = A.CreateMain({ Title = "Kaitun Dungeon", Desc = " - Kaitun Dungeon" })
	pcall(function()
		getgenv().__KD_Gui = A.Gui
		if A.Gui then
			__KDC(A.Gui.Destroying, function()
				if KDRT.shutdown then
					KDRT.shutdown()
				end
			end)
		end
	end)
	local function noti(desc)
		pcall(function()
			A.CreateNoti({ Title = "Kaitun Dungeon", Description = desc })
		end)
	end

	local PageHome = Main.CreatePage({ Page_Name = "Home", Page_Title = "Home" })
	local PageSetting = Main.CreatePage({ Page_Name = "Setting", Page_Title = "Setting" })

	-- ---------------- Home ----------------
	local SecInfo = PageHome.CreateSection("Status")
	KD.StatusLabel = SecInfo.CreateLabel({ Title = "Status: -" })

	local SecDungeon = PageHome.CreateSection("Dungeon")

	-- danh sách owner: tất cả player trong server + owner đã lưu (để không bị mất khi owner out)
	local function OwnerList()
		local list, seen = {}, {}
		for _, p in ipairs(Players:GetPlayers()) do
			if not seen[p.Name] then
				seen[p.Name] = true
				list[#list + 1] = p.Name
			end
		end
		local saved = Settings["KD Owner"]
		if type(saved) == "string" and saved ~= "" and not seen[saved] then
			list[#list + 1] = saved
		end
		return list
	end
	local OwnerDD = SecDungeon.CreateDropdown({
		Title = "Select Owner",
		List = OwnerList(),
		Search = true,
		Selected = false,
		Default = Settings["KD Owner"],
	}, function(v)
		SaveSettings("KD Owner", v)
	end)
	SecDungeon.CreateButton({ Title = "Reload Owner List" }, function()
		OwnerDD:GetNewList(OwnerList())
		local saved = Settings["KD Owner"]
		if type(saved) == "string" and saved ~= "" then
			OwnerDD:SetValue(saved)
		end
	end)

	-- danh sách join: player trong server (trừ mình) + các target đã lưu (luôn còn trong list, luôn được tick)
	local function JoinMap()
		local m = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= t then
				m[p.Name] = false
			end
		end
		for _, n in ipairs(Settings["KD Joins"]) do
			if n ~= t.Name then
				m[n] = true
			end
		end
		return m
	end
	local reverting = false
	local JoinDD
	JoinDD = SecDungeon.CreateDropdown({
		Title = "Select Account Join (max 3)",
		List = JoinMap(),
		Search = true,
		Selected = true,
	}, function(name, state)
		if reverting then
			return
		end
		local cur = {}
		for _, n in ipairs(Settings["KD Joins"]) do
			if n ~= name then
				cur[#cur + 1] = n
			end
		end
		if state then
			if #cur >= 3 then
				noti("Tối đa 3 acc join, bỏ " .. name)
				reverting = true
				JoinDD:SetValue(cur)
				reverting = false
				return
			end
			cur[#cur + 1] = name
		end
		SaveSettings("KD Joins", cur)
	end)
	SecDungeon.CreateButton({ Title = "Reload Join List" }, function()
		JoinDD:GetNewList(JoinMap())
	end)

	SecDungeon.CreateDropdown({
		Title = "Select Difficulty",
		List = { "Normal", "Hard", "Challenge" },
		Search = true,
		Selected = false,
		Default = Settings["KD Difficulty"],
	}, function(v)
		SaveSettings("KD Difficulty", v)
	end)

	SecDungeon.CreateToggle({
		Title = "Auto Farm",
		Desc = "Bật kaitun dungeon cho acc này",
		Default = Settings["KD Auto Farm"] == true,
	}, function(v)
		SaveSettings("KD Auto Farm", v)
	end)

	-- chọn card theo từng acc (thứ tự click = thứ tự ưu tiên)
	local SecCard = PageHome.CreateSection("Card")
	local function SameList(a, b)
		if #a ~= #b then
			return false
		end
		for i = 1, #a do
			if a[i] ~= b[i] then
				return false
			end
		end
		return true
	end
	local CardDD = SecCard.CreateDropdown({
		Title = "Select Card (thứ tự chọn = ưu tiên)",
		List = KD.CardKeys,
		Search = true,
		Priority = true,
		Default = KD.CardOrder(),
	}, function(ord)
		if #ord == 0 or SameList(ord, KD.DefaultCards()) then
			SaveSettings("KD Cards", nil)
		else
			SaveSettings("KD Cards", ord)
		end
	end)
	SecCard.CreateButton({ Title = "Reset Card về mặc định theo weapon" }, function()
		SaveSettings("KD Cards", nil)
		CardDD:SetValue(KD.DefaultCards())
	end)

	-- ---------------- Setting ----------------
	local SecSetting = PageSetting.CreateSection("Setting")
	local function RefreshCardDefault()
		if Settings["KD Cards"] == nil then
			CardDD:SetValue(KD.DefaultCards())
		end
	end
	SecSetting.CreateDropdown({
		Title = "Select Weapon",
		List = { "Melee", "Sword", "Blox Fruit" },
		Search = true,
		Selected = false,
		Default = Settings["Select Weapon"],
	}, function(v)
		SaveSettings("Select Weapon", v)
		SaveSettings("Select Weapon Dungeon", v)
		RefreshCardDefault()
	end)
	SecSetting.CreateToggle({
		Title = "Aura Fruit",
		Desc = "Bật aura fruit khi farm",
		Default = Settings["Aura T-rex"] == true,
	}, function(v)
		SaveSettings("Aura T-rex", v)
		RefreshCardDefault()
	end)
	SecSetting.CreateToggle({
		Title = "Auto V3",
		Desc = "Tự bật V3 theo tộc",
		Default = Settings["KD V3"] == true,
	}, function(v)
		SaveSettings("KD V3", v)
	end)
	SecSetting.CreateToggle({
		Title = "Auto V4",
		Desc = "Tự bật V4 khi đầy năng lượng (trong dungeon)",
		Default = Settings["KD V4"] == true,
	}, function(v)
		SaveSettings("KD V4", v)
	end)
end
-- ---- đợi data acc load xong (core cũng đợi DataLoaded; thiếu bước này tween báo "Data is not a valid member") ----
do
	local function HasTeam()
		local tm = t.Team
		return tm ~= nil and (tm.Name == "Pirates" or tm.Name == "Marines")
	end
	local t0, triedTeam = tick(), false
	repeat
		task.wait(0.25)
		if not triedTeam and tick() - t0 > 20 and not HasTeam() then -- chưa chọn team: chọn Pirates
			triedTeam = true
			pcall(function()
				game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("SetTeam", "Pirates")
			end)
		end
	until (t:FindFirstChild("DataLoaded") and t:FindFirstChild("Data")) or tick() - t0 > 120
	if not t:FindFirstChild("Data") then
		warn("[KaitunDungeon] quá 120s vẫn chưa có t.Data, script có thể lỗi")
	end
	t:WaitForChild("Backpack", 30)
	if not t.Character then
		t.CharacterAdded:Wait()
	end
end

-- ============================ SECTION: SHIM TỪ CORE ============================
-- Các hàm/biến global mà tween + attack cần, lấy nguyên văn từ core.lua
LPH_ATTRIBUTES = LPH_ATTRIBUTES or function(...)
	return ...
end
VM = VM or function(...)
	return ...
end
-- ----- core.lua:786-788 (CheckPlaceId) -----
getgenv().CheckPlaceId = game.PlaceId == 100117331123089 and 100117331123089 or 7449423635
getgenv().CheckPlaceId2 = game.PlaceId == 4442272183 and 4442272183 or 79091703265657
getgenv().CheckPlaceId3 = game.PlaceId == 2753915549 and 2753915549 or 85211729168715
getgenv().getupvalue = debug.getupvalue
getgenv().getupvalues = debug.getupvalues
-- ----- core.lua:796-796 (CommF) -----
CommF = game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("CommF_")
-- ----- core.lua:483-483 -----
BuyMeleeSecretForce = false
-- ----- core.lua:484-486 -----
function IsSecretQuestOn()
	return (Settings and Settings["Auto Secret Quest"]) or BuyMeleeSecretForce
end
-- ----- core.lua:487-497 -----
function IsRepairHold()
	if not (Settings and Settings["Auto Repair Ur Ship"]) then
		return false
	end
	if tick() >= (getgenv().RepairShipHoldUntil or 0) then
		return false
	end
	local c = game:GetService("Players").LocalPlayer.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and not hum.Sit
end
-- ----- core.lua:498-504 -----
function BuddhaFarmOn()
	return Settings ~= nil
		and Settings["Use Buddha with farming"] == true
		and getgenv().FarmingTabActive == true
		and tick() - (getgenv().BuddhaBossAt or 0) > 1.5
		and not getgenv().BuddhaRemoteHold
end
-- ----- core.lua:505-507 -----
function TRexAuraOn()
	return Settings ~= nil and Settings["Aura T-rex"] == true
end
-- ----- core.lua:509-512 -----
function IsIceLightFruit()
	local ok, name = pcall(NameWeapon, "Blox Fruit")
	return ok and (name == "Ice-Ice" or name == "Light-Light")
end
-- ----- core.lua:513-518 -----
function FruitFarmY()
	if IsIceLightFruit() then
		return BuddhaFarmY()
	end
	return 15
end
-- ----- core.lua:519-547 -----
function BuddhaFarmY()
	if TRexAuraOn() and not IsIceLightFruit() then
		return 15
	end
	local ch = t and (workspace:FindFirstChild("Characters") and workspace.Characters:FindFirstChild(t.Name) or t.Character)
	if ch then
		if ch:FindFirstChild("FakeHead") then
			return 30
		end
		local bc = ch:FindFirstChild("Body Colors")
		if bc then
			local ok, yellow = pcall(function()
				local function isYellow(c)
					return typeof(c) == "Color3"
						and math.floor(c.R * 255 + 0.5) == 255
						and math.floor(c.G * 255 + 0.5) == 255
						and math.floor(c.B * 255 + 0.5) == 0
				end
				return isYellow(bc.HeadColor3) and isYellow(bc.TorsoColor3)
					and isYellow(bc.LeftArmColor3) and isYellow(bc.RightArmColor3)
					and isYellow(bc.LeftLegColor3) and isYellow(bc.RightLegColor3)
			end)
			if ok and yellow then
				return 20
			end
		end
	end
	return BuddhaFarmOn() and 30 or 20
end
-- ----- core.lua:549-552 -----
function FarmCF(root, yOffset)
	local p = root.Position
	return CFrame.new(p.X, p.Y + yOffset, p.Z)
end
-- ----- core.lua:553-558 -----
function BuddhaOffBeforeRemote(keepAlive)
	local f = getgenv().BuddhaOffForRemote
	if f then
		pcall(f, keepAlive)
	end
end
-- ----- core.lua:4050-4060 (IsMobAlive) -----
function IsMobAlive(K)
	if
		K
		and K.Parent
		and (K:FindFirstChild("HumanoidRootPart"))
		and (K:FindFirstChildWhichIsA("Humanoid"))
		and K.Humanoid.Health > 0
	then
		return true
	end
end
-- ----- core.lua:8295-8308 (sizepart) -----
function sizepart(E)
	AttackingMob = E
	if not E or not E.Parent or not E:FindFirstChild("HumanoidRootPart") then
		return
	end
	if t:DistanceFromCharacter(E.HumanoidRootPart.Position) <= 50 then
		local l, Q, d = next, E:GetDescendants()
		for E, E in l, Q, d do
			if (E:IsA("Part") or (E:IsA("MeshPart"))) and E.CanCollide then
				E.CanCollide = false
			end
		end
	end
end

-- ---- UI giả: tween/attack gốc tạo toggle bằng thư viện UI của core, kaitun không có UI ----
local KStub
KStub = setmetatable({}, {
	__index = function()
		return function()
			return KStub
		end
	end,
})
SettingFarmMainSection = KStub

-- ---- anti AFK ----
pcall(function()
	local vu = game:GetService("VirtualUser")
	__KDC(t.Idled, function()
		vu:Button2Down(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
		task.wait(1)
		vu:Button2Up(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
	end)
end)


-- ============================ SECTION: TWEEN (nguyên văn tween.lua) ============================
do
local t = game.Players.LocalPlayer
local g = getgenv().notsave or {}
local G = {}
-- ----- core.lua:4874-7438 -----
function SetNoClip(l)
	getgenv().noclip = l
	local Q = t.Character
	if not Q then
		return
	end
	local S, L = Q:FindFirstChild("HumanoidRootPart"), Q:FindFirstChildOfClass("Humanoid")
	if not l then
		for l, l in ipairs(Q:GetDescendants()) do
			if l:IsA("BasePart") then
				l.CanCollide = true
			end
		end
		if L then
			L.PlatformStand = false
		end
		if S and (S:FindFirstChild("FloatForce")) and not ToggleNoclip() then
			S.FloatForce:Destroy()
		end
	end
end
function ToggleNoclip()
	if
		Settings["Start Farm"]
		or Settings["Auto Present Event"]
		or Settings["Auto Celestial Soldier"]
		or Settings["Auto Rip Commander"]
		or Settings["Auto Attack Dungeon"]
		or Settings["Auto Fishing"]
		or Settings["Teleport To Fruit"]
		or Settings["Auto Factory"]
		or Settings["Auto Pirate Raid"]
		or Settings["Auto Elite Hunter"]
		or Settings["Auto Touch Pad Haki"]
		or Settings["Auto Summon Rip Indra"]
		or Settings["Attack Rip Indra"]
		or Settings["Attack Soul Reaper"]
		or Settings["Attack Dough King"]
		or Settings["Attack Darkbeard"]
		or Settings["Auto Raid"]
		or Settings["Auto Sea Event"]
		or Settings["Auto Shipwright"]
		or Settings["Teleport Acient Clock"]
		or Settings["Auto Upgrade Race V2-V3"]
		or Settings["Auto Trial"]
		or Settings["Auto Get Ghoul"]
		or Settings["Auto Get Cyborg"]
		or Settings["Auto Pull Lever"]
		or g["Teleport Mirage"]
		or g["Teleport To Island"]
		or g["Teleport To Npc"]
		or g["Teleport Prehistoric Island"]
		or g["Sanguine Art"]
		or g["God Human"]
		or g["Dragon Talon"]
		or g["Electric Claw"]
		or g["Sharkman Karate"]
		or g["Death Step"]
		or g.SuperHuman
		or g.DragonClaw
		or g.Electro
		or g["Fishman Karate"]
		or g["Black Leg"]
		or Settings["Teleport To Kitsune Island"]
		or Settings["Auto Spawn Kitsune Island"]
		or Settings["Auto Collect Soul Ember"]
		or Settings["Auto Summon Soul Ember"]
		or Settings["Auto Attack Leviathan"]
		or Settings["Auto Soul Guitar"]
		or Settings["Auto CDK"]
		or Settings["Auto Yama"]
		or Settings["Auto Tushita"]
		or Settings["Auto Upgrade Sword Inventory"]
		or Settings["Teleport Player"]
		or Settings["Auto Chest"]
		or Settings["Farm Observation"]
		or Settings["Auto Upgrade Gun Inventory"]
		or Settings["Kill Boss"]
		or Settings["Kill Mob"]
		or IsSecretQuestOn()
		or IsRepairHold()
		or Settings["Auto UP Observation V2"]
		or Settings["Auto New World"]
		or Settings["Auto Third World"]
		or Settings["Tween Safe if have Items"]
		or Settings["Teleport Frozen Dimension"]
		or Settings["Auto Yoru Mini"]
		or Settings["Auto Quest Dojo Trainer"]
		or Settings["Auto Quest Dragon Hunter"]
		or Settings["Auto Crafting Volcanic Magnet"]
		or Settings["Auto Find Prehistoric Island"]
		or Settings["Auto Find Mirage"]
		or Settings["Auto Event Prehistoric Island"]
		or Settings["Auto Collect Bone"]
		or Settings["Auto Collect Berry"]
		or Settings["Auto Upgrade Race V2-V3 Draco"]
		or Settings["Auto Trial Draco"]
		or Settings["Auto Get Rainbow Haki"]
		or Settings["Follow Player Select"]
		or Settings["Auto Tween To Prehistoric Island"]
		or Settings["Auto Kill Golem"]
		or Settings["Auto Fix Volcano"]
		or Settings["Multi Find Leviathan"]
		or Settings["Fully Event Prehistoric Island"]
		or Settings["Auto Multi Raid"]
		or Settings["Auto Fire Shoot Heart Leviathan"]
		or Settings["Auto Buy Chip and Attack Law"]
		or Settings["Fully Trial Draco"]
		or Settings["Auto Finish Train Quest"]
		or Settings["Auto Destroy IDK"]
		or Settings["Auto Finish Train Draco Quest"]
		or Settings["Auto TTK"]
		or Settings["Auto Attack All Mob and Boss"]
		or Settings["Auto Collect Egg"]
		or Settings["Collect Chest When Server Spawn God's Chalice or Fist of Darkness"]
	then
		return true
	end
end
do
	local __RS = game:GetService("RunService")
	if not getgenv().__NOCLIP_STEPPED then
		getgenv().__NOCLIP_STEPPED = __KDC(__RS.Stepped, function()
			local char = game:GetService("Players").LocalPlayer.Character
			if not char then
				return
			end
			local ok, on = pcall(function()
				return Settings.Noclip or TweenManager.currentTween or ToggleNoclip()
			end)
			if ok and on then
				for _, p in ipairs(char:GetDescendants()) do
					if p:IsA("BasePart") and p.CanCollide then
						p.CanCollide = false
					end
				end
			end
		end)
	end
end
local l = game:GetService("TweenService")
getgenv().TweenManager = {
	currentTween = nil,
	currentPart = nil,
	currentGoal = nil,
	TweenRunning = false,
	CancelTweenOnly = function()
		local Q, S = TweenManager.currentTween, getgenv().Tween
		if Q then
			pcall(function()
				Q:Cancel()
				Q:Destroy()
			end)
		end
		if S and S ~= Q then
			pcall(function()
				S:Cancel()
				S:Destroy()
			end)
		end
		TweenManager.currentTween = nil
		TweenManager.currentPart = nil
		TweenManager.currentGoal = nil
		TweenManager.TweenRunning = false
		getgenv().Tween = nil
	end,
	PlayTween = function(Q, S, L, d)
		if not Q or not S or not L or not L.CFrame then
			return
		end
		local I = (d or {}).TargetEpsilon or 12
		if
			TweenManager.currentTween
			and TweenManager.currentPart == Q
			and TweenManager.currentGoal
			and I >= (TweenManager.currentGoal.Position - L.CFrame.Position).Magnitude
		then
			return TweenManager.currentTween
		end
		TweenManager.CancelTweenOnly()
		local d = l:Create(Q, S, L)
		TweenManager.currentTween = d
		TweenManager.currentPart = Q
		TweenManager.currentGoal = L.CFrame
		TweenManager.TweenRunning = true
		getgenv().Tween = d
		d.Completed:Connect(function()
			if TweenManager.currentTween == d then
				TweenManager.currentTween = nil
				TweenManager.currentPart = nil
				TweenManager.currentGoal = nil
				TweenManager.TweenRunning = false
				getgenv().Tween = nil
				pcall(function()
					d:Destroy()
				end)
			end
		end)
		d:Play()
		return d
	end,
	CancelCurrent = function(force)
		if
			Settings
			and (
				IsSecretQuestOn()
				or IsRepairHold()
				or (not force and type(IsFarmOn) == "function" and IsFarmOn())
			)
		then
			TweenManager.CancelTweenOnly()
			return
		end
		local l = t.Character
		local Q = l and (l:FindFirstChild("HumanoidRootPart"))
		if TweenManager.currentTween or getgenv().Tween or Q and (Q:FindFirstChild("FloatForce")) then
			TweenManager.CancelTweenOnly()
			pcall(function()
				if not l then
					return
				end
				for S, S in ipairs(l:GetDescendants()) do
					if S:IsA("BasePart") then
						S.CanCollide = true
					end
				end
				local S = l:FindFirstChildOfClass("Humanoid")
				if S then
					S.PlatformStand = false
				end
				if Q and (Q:FindFirstChild("FloatForce")) then
					Q.FloatForce:Destroy()
				end
			end)
		end
	end,
}
TweenManager = getgenv().TweenManager
local l, Q, S, L, d =
	{
		Sea1 = {
			Jungle = Vector3.new(-1544, 52, 77),
			Colosseum = Vector3.new(-1511, 62, -3035),
			Desert = Vector3.new(1317, 158, 4465),
			Fountain = Vector3.new(5439, 415, 4393),
			["Marine Fortress"] = Vector3.new(-4871, 141, 4329),
			["Middle Town"] = Vector3.new(-706, 48, 1586),
			["Pirate Village"] = Vector3.new(-1259, 111, 4070),
			Prison = Vector3.new(5063, 134, 735),
			Sky = Vector3.new(-4860, 927, -916),
			Snow = Vector3.new(1395, 36, -1322),
			["Starter Island"] = Vector3.new(846, 15, 1492),
			["Starter Marine"] = Vector3.new(-2924, 59, 2299),
			Underwater = Vector3.new(61162, 52, 1317),
			["Upper Sky"] = Vector3.new(-5974, 5469, 2088),
			Volcano = Vector3.new(-5561, 97, 8472),
		},
		Sea2 = {
			Cafe = Vector3.new(-382, 74, 356),
			Colosseum = Vector3.new(-1836, 46, 1642),
			["Dark Arena"] = Vector3.new(3948, 13, -3479),
			["Docks 1"] = Vector3.new(-923, 8, 1810),
			["Docks 2"] = Vector3.new(-13, 39, 2708),
			["Docks 3"] = Vector3.new(-1944, 9, -2594),
			["Docks 4"] = Vector3.new(-5798, 1, -5021),
			Doghouse = Vector3.new(-1984, 125, -82),
			Graveyard = Vector3.new(-5710, 126, -775),
			["Haunted Ship"] = Vector3.new(937, 125, 32879),
			Lab = Vector3.new(-5542, 335, -5924),
			Lava = Vector3.new(-5280, 7, -5618),
			Mansion = Vector3.new(-494, 339, 593),
			Raid = Vector3.new(-6503, 251, -4495),
			Remote = Vector3.new(4766, 8, 2911),
			Skull = Vector3.new(-2956.24341, 123.399323, -9981.06934),
			Snow = Vector3.new(1210, 429, -4663),
			["Winter Castle"] = Vector3.new(5544.71777, 60.1393852, -6359.08887),
		},
		Sea3 = {
			["Cake Land"] = Vector3.new(-2098.970458984375, 76.39494323730469, -12128.359375),
			["Chocolate Land"] = Vector3.new(379.1396179199219, 130.20599365234375, -12720.83984375),
			["Great Tree"] = Vector3.new(4345.09375, 575.0524291992188, -6159.00439453125),
			["Haunted Castle"] = Vector3.new(-9515.0009765625, 149.18876647949, 5534.0502929688),
			["Hydra Arena"] = Vector3.new(5020.94580078125, 174.08645629882812, -2011.18505859375),
			["Hydra Town"] = Vector3.new(5288.62158203125, 1011.6527709960938, 392.4296875),
			["Ice Cream Land"] = Vector3.new(-917.54852294922, 63.364143371582, -10858.696289062),
			["Peanut Land"] = Vector3.new(-2037.8001708984, 13.651118278503, -9948.2021484375),
			Port = Vector3.new(-342.4343566894531, 23.8315486907959, 5547.345703125),
			["Sea Castle"] = Vector3.new(-5502.1787109375, 323.6708984375, -2863.4616699219),
			["Tiki Outpost"] = Vector3.new(-16456.4629, 530.251953, 436.231812),
			["Turtle Center"] = Vector3.new(-12007.979492188, 339.15548706055, -9178.580078125),
			["Turtle Entrance"] = Vector3.new(-10163.96484375, 340.29028320313, -8320.767578125),
			["Turtle Mansion"] = Vector3.new(-12538.421875, 339.39358520508, -7817.0708007813),
			["Turtle Mountain"] = Vector3.new(-12856.61328125, 852.75360107422, -10715.23046875),
		},
	},
	{},
	game:GetService("CollectionService"),
	0,
	false
local function I()
	L = tick() + 1.5
	if not S:HasTag(t, "Teleporting") then
		S:AddTag(t, "Teleporting")
		d = true
	end
end
task.spawn(function()
	while task.wait(0.1) do
		if d and tick() >= L then
			S:RemoveTag(t, "Teleporting")
			d = false
		end
	end
end)
spawn(function()
	local S = (game.ReplicatedStorage.Remotes.CommF_:InvokeServer("GetUnlockables"))
	repeat
		task.wait()
		S = (game.ReplicatedStorage.Remotes.CommF_:InvokeServer("GetUnlockables"))
	until S
	if S.DefeatedIndraTrueForm and game.PlaceId == getgenv().CheckPlaceId then
		Q["Caslte On The Sea"] = Vector3.new(-4967.6826171875, 314.88238525390625, -3157.098388671875)
		Q.Hydra = Vector3.new(5661.5302734375, 1013.4113159179688, -334.9619140625)
		Q.Mansion = Vector3.new(-12463.8740234375, 374.9144592285156, -7523.77392578125)
	end
	if game.PlaceId == getgenv().CheckPlaceId then
		Q["Temple Clock"] = Vector3.new(28282.5703125, 14896.8505859375, 105.1042709350586)
	end
	if game.PlaceId == getgenv().CheckPlaceId2 then
		Q["122"] = Vector3.new(923.21252441406, 126.9760055542, 32852.83203125)
		Q["3032"] = Vector3.new(-6508.5581054688, 89.034996032715, -132.83953857422)
	end
	if S.FlamingoAccess and game.PlaceId == getgenv().CheckPlaceId2 then
		Q.Mansion = Vector3.new(-288.46246337890625, 306.130615234375, 597.9988403320312)
		Q.Flamingo = Vector3.new(2284.912109375, 15.152046203613281, 905.48291015625)
	end
	local S, L = game.PlaceId, getgenv().CheckPlaceId3
	if S == L then
		Q = {
			["1"] = Vector3.new(-7894.6201171875, 5545.49169921875, -380.2467346191406),
			["2"] = Vector3.new(-4607.82275390625, 872.5422973632812, -1667.556884765625),
			["3"] = Vector3.new(61163.8515625, 11.759522438049316, 1819.7841796875),
			["4"] = Vector3.new(3876.280517578125, 35.10614013671875, -1939.3201904296875),
		}
	end
end)
local S, L, d = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("VirtualInputManager")
local function _()
	local o = t.Data:FindFirstChild("DevilFruit")
	if not o or o.Value ~= "Portal-Portal" then
		return false
	end
	local V = t.PlayerGui.Main.Skills:FindFirstChild(o.Value)
	o = V and (V:FindFirstChild("C"))
	if not o or not o:IsA("Frame") then
		V = t.Character:FindFirstChild("Portal-Portal") or (t.Backpack:FindFirstChild("Portal-Portal"))
		if not V then
			return false
		end
		t.Character:FindFirstChildOfClass("Humanoid"):EquipTool(V)
		return false
	end
	V = o:FindFirstChild("Cooldown")
	return o.Title.TextColor3 == Color3.new(1, 1, 1)
		and (V.Size == UDim2.new(0, 0, 1, -1) or V.Size == UDim2.new(1, 0, 1, -1))
end
local function o(V)
	local N = t.Character:FindFirstChild("Portal-Portal") or (t.Backpack:FindFirstChild("Portal-Portal"))
	if not N then
		return false
	end
	t.Character:FindFirstChildOfClass("Humanoid"):EquipTool(N)
	N = t.PlayerGui.Main:FindFirstChild("Gateway")
	if not N then
		return false
	end
	d:SendKeyEvent(true, "C", false, game)
	d:SendKeyEvent(false, "C", false, game)
	local y = tick() + 3
	repeat
		task.wait(0.1)
	until N.Visible or tick() > y
	if not N.Visible then
		return false
	end
	y = N:FindFirstChild("MainContent")
	if not y then
		return false
	end
	N = y.ScrollingFrame:FindFirstChild(tostring(V))
	if N and N.MouseButton1Click then
		for V, V in pairs(getconnections(N.MouseButton1Click)) do
			pcall(function()
				V.Function()
			end)
		end
		return true
	end
	return false
end
-- ===== Portal (Sea1/Sea2/Sea3): dung Portal-Portal khi skill hoi, dich ngoai 2500 quanh player =====
-- Pos portal: l.Sea1 da cap nhat; l.Sea2 / l.Sea3 van la pos CU, can cap nhat sau
do
	local SKIP_RANGE = 2500   -- dich trong 2500 quanh player: khong can portal
	local ARRIVE_RADIUS = 500 -- coi nhu da toi: gan dich hoac gan pos dao
	local SPOT_RANGE = 3000   -- pos portal phai nam trong 3000 quanh dich (dich o vung khac vd Submerged thi nhuong submarine)
	local WAIT_TIMEOUT = 10
	local LIFT_Y = 100        -- nang len sau khi toi noi de khong bi keo nguoc
	local RunService = game:GetService("RunService")
	local state = { busy = false, retryAt = 0 }

	local function getPortalTool()
		local c = t.Character
		return (c and c:FindFirstChild("Portal-Portal")) or t.Backpack:FindFirstChild("Portal-Portal")
	end

	-- pos dao (portal) gan dich nhat
	local function pickSpot(mapName, targetPos)
		local bName, bPos, bDist
		for name, pos in pairs(l[mapName] or {}) do
			local dd = (pos - targetPos).Magnitude
			if not bDist or dd < bDist then
				bName, bPos, bDist = name, pos, dd
			end
		end
		return bName, bPos, bDist
	end

	-- giu player lo lung tren khong (khong roi lai xuong ghe)
	local function hover(hrp)
		if not hrp:FindFirstChild("FloatForce") then
			local bv = Instance.new("BodyVelocity")
			bv.Name = "FloatForce"
			bv.Velocity = Vector3.zero
			bv.MaxForce = Vector3.new(100000, 100000, 100000)
			bv.P = 10000
			bv.Parent = hrp
		end
	end

	-- roi ghe: nhay ra, tat ghe (client), nang len Y va giu tren khong
	local function leaveSeat(hum, hrp)
		local seat = hum.SeatPart
		if not seat and not hum.Sit then
			return false
		end
		pcall(function()
			d:SendKeyEvent(true, "Space", false, game)
			task.wait()
			d:SendKeyEvent(false, "Space", false, game)
		end)
		hum.Jump = true
		local t0 = tick()
		while hum.SeatPart and tick() - t0 < 1 do
			task.wait()
		end
		if hum.SeatPart then
			hum.Sit = false
		end
		if seat then
			pcall(function() seat.Disabled = true end)
		end
		hover(hrp)
		hrp.CFrame = hrp.CFrame + Vector3.new(0, LIFT_Y, 0)
		hrp.AssemblyLinearVelocity = Vector3.zero
		return true
	end

	-- dung tween (ca boat tween), roi ghe thuyen neu dang ngoi
	local function stopAndDismount(hum, hrp)
		pcall(function()
			if getgenv().BoatTween then
				getgenv().BoatTween.Reset()
			end
		end)
		TweenManager.CancelTweenOnly()
		if leaveSeat(hum, hrp) then
			task.wait(0.1)
			leaveSeat(hum, hrp) -- lo bi ngoi lai ghe thi roi lan nua
		end
		hover(hrp)
	end

	-- Tra ve true neu dang/da xu ly portal (caller phai return, khong tween nua)
	getgenv().PortalStep = function(hrp, targetPos)
		if state.busy then
			return true
		end
		if tick() < state.retryAt then
			return false
		end
		local mapName = game.Workspace:GetAttribute("MAP")
		if not l[mapName] or not hrp or not hrp.Parent then
			return false
		end
		local tool = getPortalTool()
		if not tool or not tool:FindFirstChild("Level") or tool.Level.Value <= 200 then
			return false
		end
		local direct = (targetPos - hrp.Position).Magnitude
		if direct <= SKIP_RANGE then
			return false
		end
		local spotName, spotPos, viaPortal = pickSpot(mapName, targetPos)
		if not spotName or viaPortal > SPOT_RANGE or (hrp.Position - spotPos).Magnitude < ARRIVE_RADIUS then
			return false
		end
		local worth = getgenv().ShortcutWorth
		if worth then
			if not worth(direct, viaPortal, tonumber(getgenv().PortalOverheadSec) or 0) then
				return false
			end
		elseif viaPortal >= direct then
			return false
		end
		-- skill chua hoi: tra false de tween boat (neu bat) / tween thuong chay tiep
		if not _() then
			return false
		end

		state.busy = true
		local ok, err = pcall(function()
			local hum = t.Character and t.Character:FindFirstChildOfClass("Humanoid")
			if not hum then
				return
			end
			stopAndDismount(hum, hrp)
			getgenv().noclip = true
			BuddhaOffBeforeRemote()
			if not o(spotName) then
				state.retryAt = tick() + 2
				return
			end
			-- dung im toi khi toi noi, roi nang len +LIFT_Y ngay
			local deadline = tick() + WAIT_TIMEOUT
			local arrived = false
			repeat
				RunService.Heartbeat:Wait()
				local r = t.Character and t.Character:FindFirstChild("HumanoidRootPart")
				if not r then
					break
				end
				if hum.SeatPart or hum.Sit then
					leaveSeat(hum, r) -- bi hut vao ghe: nhay ra + nang len lai
				end
				if (r.Position - spotPos).Magnitude < ARRIVE_RADIUS or (r.Position - targetPos).Magnitude < ARRIVE_RADIUS then
					arrived = true
					r.CFrame = r.CFrame + Vector3.new(0, LIFT_Y, 0)
				end
				r.AssemblyLinearVelocity = Vector3.zero
				r.AssemblyAngularVelocity = Vector3.zero
			until arrived or tick() > deadline
			if not arrived then
				state.retryAt = tick() + 2
			end
		end)
		state.busy = false
		if not ok then
			warn("[Portal] " .. tostring(err))
			state.retryAt = tick() + 2
		end
		return true
	end
end

G = {
	[Vector3.new(-16455.29, 527.75, 436.11)] = Vector3.new(-4967.68, 314.88, -3157.1),
	[Vector3.new(-9513.47, 142.1, 5528.84)] = Vector3.new(-4967.68, 314.88, -3157.1),
	[Vector3.new(-340.89, 20.6, 5549.8)] = Vector3.new(5661.53, 1013.41, -334.96),
	[Vector3.new(-2100.75, 69.98, -12128.27)] = Vector3.new(28282.57, 14896.85, 105.1),
	[Vector3.new(380.74, 126.58, -12726.16)] = Vector3.new(28282.57, 14896.85, 105.1),
	[Vector3.new(-916.08, 56.24, -10858.4)] = Vector3.new(28282.57, 14896.85, 105.1),
	[Vector3.new(-2039.6, 9.67, -9947.76)] = Vector3.new(28282.57, 14896.85, 105.1),
}
do
	local G = Vector3.new(28282.5703125, 14896.8505859375, 105.1042709350586)
	local function V()
		local N = t.Character and (t.Character:FindFirstChild("HumanoidRootPart"))
		return N ~= nil and (N.Position - G).Magnitude < 1000
	end
	function BorrowTempleOfTime()
		local G = game.ReplicatedStorage.MapStash:FindFirstChild("Temple of Time")
		if not G then
			return
		end
		G:SetAttribute("ClientBorrowed", true)
		G.Parent = workspace.Map
		task.spawn(function()
			local N = tick() + 30
			repeat
				task.wait(0.25)
			until G.Parent ~= workspace.Map or (V()) or tick() > N
			G:SetAttribute("ClientBorrowed", nil)
			if not V() and G.Parent == workspace.Map then
				G.Parent = game.ReplicatedStorage.MapStash
			end
		end)
	end
	function GetTempleOfTime()
		local G = workspace.Map:FindFirstChild("Temple of Time")
		if G and not G:GetAttribute("ClientBorrowed") then
			return G
		end
	end
end
local G = false
getgenv().IsPlayerDead = function()
	if not t.Character or not t.Character:FindFirstChild("Humanoid") or t.Character.Humanoid.Health == 0 then
		return true
	end
end
CS = game:GetService("CollectionService")
cam = workspace.CurrentCamera
function LoadIslandByFakePoint(V)
	local N = Instance.new("Part")
	N.Transparency = 1
	N.CanCollide = false
	N.Anchored = true
	N.Size = Vector3.new(0, 0, 0)
	N.CFrame = CFrame.new(V:GetPivot().Position)
	CS:AddTag(N, "LoDPosition")
	N.Parent = cam
	return N
end
spawn(function()
	pcall(function()
		for V, V in ipairs(workspace:GetChildren()) do
			if V:IsA("Model") and (V:GetAttribute("LevelOfDetailDiameter")) then
				LoadIslandByFakePoint(V)
			end
		end
		for V, V in ipairs(workspace.Map:GetChildren()) do
			if V:IsA("Model") then
				LoadIslandByFakePoint(V)
			end
		end
		for V, V in ipairs(game:GetService("ReplicatedStorage").FakeIslands:GetChildren()) do
			if V:IsA("Model") then
				LoadIslandByFakePoint(V)
			end
		end
	end)
end)
getgenv().TweenGuidePart = nil
getgenv().TweenConnection = nil
getgenv().TweenInProgress = false
getgenv().lastTarget = nil
local function V(N)
	local y, x
	for k, P in ipairs(workspace._WorldOrigin.Locations:GetChildren()) do
		if P:IsA("BasePart") and not P:GetAttribute("IgnoreInTracking") then
			k = (P.Position - N).Magnitude
			if not y or k < y then
				y, x = k, P
			end
		end
	end
	return x
end
local function N(y)
	local x = V(y)
	if not x then
		return nil
	end
	local k = x:FindFirstChild("Mesh")
	if k then
		if k.Scale.X / 2 >= (x.Position - y).Magnitude then
			return x
		else
			return nil
		end
	end
	return x
end
function DetectNpcOni()
	local y = t.Character and (t.Character:FindFirstChild("HumanoidRootPart"))
	if not y then
		return
	end
	local x, k, P, e = next, { workspace.NPCs, game:GetService("ReplicatedStorage").NPCs }, 1 / 0
	for Y, H in x, k, nil do
		local x, k, B = next, H:GetChildren()
		for H, H in x, k, B do
			if
				H:GetAttribute("NPCLoaded")
				and (H:GetAttribute("NPCReady"))
				and H:GetAttribute("DisplayName") == "Celestial Member"
				and (H:FindFirstChild("HumanoidRootPart"))
			then
				Y = (y.Position - H.HumanoidRootPart.Position).Magnitude
				if Y < P then
					P, e = Y, H
				end
			end
		end
	end
	return e, P
end
CelestialDomainController =
	require(game:GetService("ReplicatedStorage").Controllers.MapServices.CelestialDomainController)
LocalPlayer = t
L = game:GetService("ReplicatedStorage")
WorldOrigin = workspace:WaitForChild("_WorldOrigin", 10)
travelFunctions = {}
PlayerSpawnsLot = {}
BypassTpLocation = {}
PlrData = game:GetService("Players").LocalPlayer.Data
localPlayerFunctions = {}
function localPlayerFunctions.IsAlive()
	local y = LocalPlayer.Character
	if not y then
		return false
	end
	local x = y:FindFirstChildOfClass("Humanoid")
	if not x then
		return false
	end
	return x.Health > 0
end
function getHRP()
	local y = LocalPlayer.Character
	if not y then
		return nil
	end
	return y:FindFirstChild("HumanoidRootPart") or (y:FindFirstChild("UpperTorso")) or (y:FindFirstChild("Torso"))
end
function travelFunctions.GetDistance(y, x)
	if not localPlayerFunctions.IsAlive() then
		return 1 / 0
	end
	if not x then
		local k = getHRP()
		if not k then
			return 1 / 0
		end
		x = k.Position
	end
	return (y - x).Magnitude
end
function travelFunctions.LoadBypassTPLocation()
	table.clear(PlayerSpawnsLot)
	table.clear(BypassTpLocation)
	local y, x = WorldOrigin:FindFirstChild("PlayerSpawns"), WorldOrigin:FindFirstChild("Locations")
	if not y or not x then
		return
	end
	for k, k in ipairs(y:GetChildren()) do
		for y, y in ipairs(k:GetChildren()) do
			if y:IsA("Model") then
				table.insert(PlayerSpawnsLot, { y.Name, y:GetModelCFrame() })
			end
		end
		__KDC(k.ChildAdded, function(y)
			task.wait()
			if y:IsA("Model") then
				table.insert(PlayerSpawnsLot, { y.Name, y:GetModelCFrame() })
			end
		end)
	end
	local function y(k)
		if not k:IsA("BasePart") then
			return
		end
		BypassTpLocation[k.Name] = {}
		local P = k:FindFirstChildWhichIsA("SpecialMesh")
		local e = P and P.Scale.X or 1
		P = k.Size.X * e / 2
		for e, e in ipairs(PlayerSpawnsLot) do
			if (e[2].Position - k.Position).Magnitude <= P then
				table.insert(BypassTpLocation[k.Name], e)
			end
		end
	end
	for k, k in ipairs(x:GetChildren()) do
		y(k)
	end
	__KDC(x.ChildAdded, function(x)
		task.wait(3)
		y(x)
	end)
end
function travelFunctions.GetTPLocation(y)
	local x = WorldOrigin:FindFirstChild("Locations")
	if not x then
		return nil
	end
	local k, P = 1 / 0
	for e, Y in ipairs(x:GetChildren()) do
		e = BypassTpLocation[Y.Name]
		if e then
			local x = Y:FindFirstChildWhichIsA("SpecialMesh")
			local H = x and x.Scale.X or 1
			if Y.Size.X * H / 2 >= travelFunctions.GetDistance(y, Y.Position) then
				for x, Y in ipairs(e) do
					x = travelFunctions.GetDistance(y, Y[2].Position)
					if x < k then
						k, P = x, Y[1]
					end
				end
			end
		end
	end
	return P
end
function travelFunctions.TweenBypass(y, x)
	x = x or 0
	if x >= 5 then
		return
	end
	local k, P = pcall(function()
		if not y then
			return
		end
		if not next(BypassTpLocation) then
			travelFunctions.LoadBypassTPLocation()
		end
		local e = LocalPlayer.Character
		if not e then
			return
		end
		if not getHRP() then
			return
		end
		local Y = {}
		for H, H in pairs(BypassTpLocation) do
			for B, B in ipairs(H) do
				if not table.find(Y, B[2]) then
					table.insert(Y, B[2])
				end
			end
		end
		if #Y == 0 then
			return
		end
		table.sort(Y, function(H, B)
			return travelFunctions.GetDistance(H.Position, y.Position)
				< travelFunctions.GetDistance(B.Position, y.Position)
		end)
		local H = e:FindFirstChild("LastSpawnPoint")
		if H then
			H.Disabled = true
		end
		task.wait()
		for B, Z in ipairs(Y) do
			B = travelFunctions.GetTPLocation(Z.Position)
			if B then
				local Y = travelFunctions.GetDistance(Z.Position, y.Position)
				if
					travelFunctions.GetDistance(y.Position) > Y + 500
					and travelFunctions.GetDistance(Z.Position) >= 1000
				then
					CommF:InvokeServer("SetLastSpawnPoint", B)
					if PlrData.LastSpawnPoint.Value == B then
						e.Humanoid.Health = 0
						repeat
							task.wait()
						until localPlayerFunctions.IsAlive()
						if H then
							H.Disabled = false
						end
						travelFunctions.TweenBypass(y, x + 1)
						return true
					end
				end
			end
		end
		if H then
			H.Disabled = false
		end
	end)
	if not k then
		warn("[TweenBypass ERROR]:", P)
	end
	return false
end
function ShouldResetTeleportSmart(y)
	if not Settings["Reset Teleport"] then
		return false
	end
	if G or ReadyToDodge then
		return false
	end
	local x = getHRP()
	if not x then
		return false
	end
	local k, P = N(y.Position), N(x.Position)
	if not k then
		return true
	end
	if P and k and P.Name == k.Name then
		return false
	end
	return true
end
task.spawn(function()
	travelFunctions.LoadBypassTPLocation()
end)
BypassTp = travelFunctions
local function y(x)
	if x:FindFirstChild("FloatForce") then
		return
	end
	local k = Instance.new("BodyVelocity")
	k.Name = "FloatForce"
	k.Velocity = Vector3.new(0.0, 0.0, 0.0)
	k.MaxForce = Vector3.new(100000, 100000, 100000)
	k.P = 10000
	k.Parent = x
end
local x, k, P, e, Y =
	game:GetService("RunService"), { LastTP = 0, LastCF = nil, ActiveConnection = nil, LastCall = 0 }, 18, 120, 40
local function H()
	local B = getgenv().CharSpeed
	if not B then
		B = { cap = 1000, nextRaise = 0 }
		getgenv().CharSpeed = B
	end
	return B
end
local function B(Z, C, J, F, skipBoat)
	if not Z or typeof(C) ~= "CFrame" then
		return
	end
	local char = t.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or Z.Parent ~= char or not hum or hum.Health <= 0 or Z.Anchored then
		return
	end
	J = math.max(tonumber(J) or 350, 1)
	F = tonumber(F) or 2.5
	if not skipBoat and Settings["Use Boat Tween"] and getgenv().BoatTween then
		local okb, handled = pcall(getgenv().BoatTween.Hook, Z, C, J, F, B, G or ReadyToDodge)
		if not okb and type(WarnOnce) == "function" then
			WarnOnce("BoatTweenErr", "[BoatTween] " .. tostring(handled))
		end
		if okb and handled then
			return
		end
	end
	C = CFrame.new(C.Position) * (Z.CFrame - Z.CFrame.Position)
	k.LastTP, k.LastCF = tick(), C
	local dist = (C.Position - Z.Position).Magnitude
	-- Chi teleport khi CHUA tween ma dich da trong 200 stud.
	-- Dang tween thi khong teleport, vao trong 200 stud thi tang toc len 500.
	local tweening = TweenManager.currentTween ~= nil and TweenManager.currentPart == Z
	if dist <= F or (not tweening and dist <= 200) then
		TweenManager.CancelTweenOnly()
		I()
		Z.CFrame = C
		Z.AssemblyLinearVelocity = Vector3.zero
		Z.AssemblyAngularVelocity = Vector3.zero
		return
	end
	I()
	getgenv().noclip = true
	if dist <= 200 then
		J = math.max(J, 500)
	end
	local function play(speed)
		return TweenManager.PlayTween(
			Z,
			TweenInfo.new(math.max((C.Position - Z.Position).Magnitude / speed, 0.05), Enum.EasingStyle.Linear, Enum.EasingDirection.InOut),
			{ CFrame = C },
			{ TargetEpsilon = math.max(F, 6) }
		)
	end
	local tw = play(J)
	if tw and TweenManager.__keepFor ~= tw then
		TweenManager.__keepFor = tw
		task.spawn(function()
			local cur, fast = tw, J >= 500
			while TweenManager.currentTween == cur do
				I()
				-- tween dang chay vao vung 200 stud: phat lai tu vi tri hien tai voi speed 500
				if not fast and (C.Position - Z.Position).Magnitude <= 200 then
					fast = true
					TweenManager.CancelTweenOnly()
					cur = play(500)
					TweenManager.__keepFor = cur
				end
				task.wait(0.1)
			end
			pcall(function()
				Z.AssemblyLinearVelocity = Vector3.zero
				Z.AssemblyAngularVelocity = Vector3.zero
			end)
		end)
	end
	return tw
end
getgenv().BoatTween = (function()
	local BOAT_NAME = "Dinghy"
	local DEALER_KEY = "Boat Dealer"
	local DISMOUNT_DIST = 350
	local DEALER_SKIP_DIST = 1000
	local REUSE_DIST = 500
	local DEALER_RANGE = 500
	local ARRIVE_DIST = 300
	local BOAT_TWEEN_Y = 100
	local NOBOAT_SEC = 20
	local lp = game:GetService("Players").LocalPlayer
	local RS = game:GetService("ReplicatedStorage")
	local VIM = game:GetService("VirtualInputManager")
	local st = { busy = false, session = nil, riding = false, seaY = nil, cool = 0, drive = 0, sitUntil = 0, dealers = {}, scanAt = 0, noBoatUntil = 0, noBoatTarget = nil }
	local M = {}
	local lastWhy = 0
	local function why(msg)
		if tick() - lastWhy > 5 then
			lastWhy = tick()
			warn("[BoatTween] bo qua: " .. msg)
		end
	end
	local function flat(a, b)
		return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
	end
	local function zoneOk(p)
		return p.Y > -100 and p.Y < 1500 and p.X < 40000
	end
	-- Chi tinh workspace.NPCs["Boat Dealer"] (NPC chi ton tai khi dang stream gan player)
	local function scanDealers()
		if tick() < st.scanAt then
			return st.dealers
		end
		st.scanAt = tick() + 0.5
		local list = {}
		local folder = workspace:FindFirstChild("NPCs")
		if folder then
			for _, n in ipairs(folder:GetChildren()) do
				if n.Name == DEALER_KEY then
					local ok, pos = pcall(function()
						local r = n:FindFirstChild("HumanoidRootPart")
						return r and r.Position or n:GetPivot().Position
					end)
					if ok and pos then
						list[#list + 1] = pos
					end
				end
			end
		end
		st.dealers = list
		return list
	end
	-- Dealer gan nhat trong DEALER_RANGE quanh pos, khong co thi nil
	local function nearestDealer(pos)
		local best, bd
		for _, d in ipairs(scanDealers()) do
			local m = (d - pos).Magnitude
			if m <= DEALER_RANGE and (not bd or m < bd) then
				best, bd = d, m
			end
		end
		return best, bd
	end
	local function myBoat(nearPos, maxDist)
		local boats = workspace:FindFirstChild("Boats")
		if not boats then
			return
		end
		local best, bd
		for _, b in ipairs(boats:GetChildren()) do
			if b:IsA("Model") then
				local o, h, seat = b:FindFirstChild("Owner"), b:FindFirstChild("Humanoid"), b:FindFirstChild("VehicleSeat")
				if o and seat and tostring(o.Value) == lp.Name and (not h or h.Value > 0) then
					local m = nearPos and (seat.Position - nearPos).Magnitude or 0
					if (not maxDist or m <= maxDist) and (not bd or m < bd) then
						best, bd = b, m
					end
				end
			end
		end
		return best
	end
	local function nearAnyBoat(p)
		local boats = workspace:FindFirstChild("Boats")
		if boats then
			for _, b in ipairs(boats:GetChildren()) do
				local ok, pv = pcall(function()
					return b:GetPivot().Position
				end)
				if ok and (pv - p).Magnitude < 150 then
					return true
				end
			end
		end
		return false
	end
	local function cancelBoat()
		local tb = getgenv().TweenBoat
		if tb then
			pcall(function()
				tb:Cancel()
			end)
		end
	end
	local function clearSession()
		st.session, st.riding, st.seaY = nil, false, nil
	end
	local function dismount(hum, hrp)
		cancelBoat()
		clearSession()
		-- chan humanoid tu ngoi lai thuyen (bi giat lai / cham seat) trong luc roi xuong
		pcall(function()
			hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
		end)
		task.delay(4, function()
			pcall(function()
				hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
			end)
		end)
		pcall(function()
			VIM:SendKeyEvent(true, "Space", false, game)
			task.wait()
			VIM:SendKeyEvent(false, "Space", false, game)
		end)
		hum.Jump = true
		local t0 = tick()
		while hum.SeatPart and tick() - t0 < 1 do
			task.wait()
		end
		if hum.SeatPart then
			hum.Sit = false
		end
		task.wait(0.1)
		if hrp.Parent then
			hrp.CFrame = hrp.CFrame * CFrame.new(0, 10, 0)
		end
		getgenv().noclip = false
		pcall(function()
			for _, p in ipairs(lp.Character:GetDescendants()) do
				if p:IsA("BasePart") then
					p.CanCollide = true
				end
			end
		end)
		TweenManager.CancelCurrent()
	end
	function M.OwnsSeat(hum)
		local b = st.session
		if not b or not hum or not b.Parent then
			return false
		end
		local seat = hum.SeatPart
		if not (seat and seat.Parent == b) then
			return false
		end
		return tick() - st.drive < 4
	end
	function M.Reset()
		cancelBoat()
		clearSession()
		st.busy = false
		st.cool = 0
	end
	function M.Hook(hrp, cf, speed, eps, B, dodge)
		if dodge or not Settings["Use Boat Tween"] then
			return false
		end
		local char = lp.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 or hrp.Parent ~= char then
			return false
		end
		if st.busy then
			return true
		end
		local tpos, hp = cf.Position, hrp.Position
		local seat = hum.SeatPart
		if st.session and not st.session.Parent then
			clearSession()
		end
		if st.session and seat and seat.Parent == st.session then
			st.riding, st.drive = true, tick()
			st.seaY = st.seaY or seat.Position.Y
			local ff = hrp:FindFirstChild("FloatForce")
			if ff then
				ff:Destroy()
			end
			TweenManager.CancelTweenOnly()
			if flat(seat.Position, tpos) <= DISMOUNT_DIST or not zoneOk(tpos) then
				st.busy = true
				st.noBoatUntil, st.noBoatTarget = tick() + NOBOAT_SEC, tpos
				pcall(dismount, hum, hrp)
				st.busy = false
				return true
			end
			local bspeed = tonumber(Settings["Value Speed Tween Boat"]) or 280
			local sp = seat.Position
			local off = sp - tpos
			local aim = off.Magnitude > ARRIVE_DIST and (tpos + off.Unit * ARRIVE_DIST) or sp
			aim = Vector3.new(aim.X, BOAT_TWEEN_Y, aim.Z)
			if math.abs(sp.Y - BOAT_TWEEN_Y) > 0.5 then
				pcall(function()
					seat.CFrame = CFrame.new(sp.X, BOAT_TWEEN_Y, sp.Z) * (seat.CFrame - seat.Position)
					seat.AssemblyLinearVelocity = Vector3.zero
					seat.AssemblyAngularVelocity = Vector3.zero
				end)
			end
			pcall(
				manageTween,
				seat,
				CFrame.new(aim) * (seat.CFrame - seat.Position),
				bspeed,
				"TweenBoat"
			)
			return true
		end
		if st.riding then
			clearSession()
		end
		if seat then
			return false
		end
		if flat(hp, tpos) <= DISMOUNT_DIST then
			clearSession()
			return false
		end
		if tick() < st.cool then
			why("dang cooldown " .. math.ceil(st.cool - tick()) .. "s")
			return false
		end
		-- vua nhay xuong thuyen de toi dich nay: khong ngoi lai / mua lai, tween thuong
		if st.noBoatTarget and tick() < st.noBoatUntil and flat(tpos, st.noBoatTarget) <= 300 then
			return false
		end
		if not zoneOk(hp) or not zoneOk(tpos) then
			why("ngoai vung cho phep (Y/X)")
			return false
		end
		if nearAnyBoat(tpos) then
			why("co thuyen gan dich")
			return false
		end
		local pspeed = math.max(tonumber(Settings["Speed Tween "]) or 190, 1)
		local boat = st.session or myBoat(hp, REUSE_DIST)
		local bseat = boat and boat:FindFirstChild("VehicleSeat")
		local dealer
		if not bseat then
			boat = nil
			dealer = nearestDealer(hp)
			if not dealer then
				-- khong co thuyen, khong co dealer trong 500 stud: tween thang toi dich
				-- (moi lan Hook chay lai se check tiep, thay dealer thi chuyen sang mua)
				return false
			end
			if flat(dealer, tpos) <= DEALER_SKIP_DIST then
				why("dich trong " .. DEALER_SKIP_DIST .. " stud cua dealer")
				return false
			end
		end
		if bseat then
			if st.session ~= boat then
				st.session, st.riding, st.seaY, st.sitUntil = boat, false, nil, tick() + 20
			elseif tick() > st.sitUntil then
				clearSession()
				st.cool = tick() + 30
				return false
			end
			st.drive = tick()
			B(hrp, bseat.CFrame, pspeed, 4, true)
			return true
		end
		if (hp - dealer).Magnitude > 15 then
			B(hrp, CFrame.new(dealer), pspeed, 8, true)
			return true
		end
		st.busy = true
		TweenManager.CancelTweenOnly()
		pcall(function()
			RS.Remotes.CommF_:InvokeServer("BuyBoat", BOAT_NAME)
		end)
		local t0, nb = tick(), nil
		repeat
			task.wait(0.25)
			nb = myBoat(dealer, 400)
		until nb or tick() - t0 > 6
		st.busy = false
		if not nb then
			st.cool = tick() + 20
			if type(WarnOnce) == "function" then
				WarnOnce("BoatTweenBuy", "[BoatTween] Mua thuyen that bai (thieu tien / sai ten boat?). Tween thuong 20s.")
			end
			return false
		end
		st.session, st.riding, st.seaY, st.sitUntil = nb, false, nil, tick() + 20
		st.drive = tick()
		return true
	end
	return M
end)()
do
	local Sea1Gate = {}
	getgenv().Sea1Gate = Sea1Gate
	local Sea2Gate = {}
	getgenv().Sea2Gate = Sea2Gate
	local CFG = {
		SKY2_POS = Vector3.new(-4210, 1092, -374),
		SKY_START_POS = Vector3.new(-6022, 5485, 2222),
		SKY_ENTRANCE_POS = Vector3.new(-4166.60986328125, 1093.697998046875, -347.16226196289062),
		UNDER_WAIT_POS = Vector3.new(4047, 10, -1816),
		UNDER_ENTRANCE_POS = Vector3.new(61163.8515625, 11.680007934570312, 1819.7840576171875),
		XOAY_WAIT_POS = Vector3.new(61170, 10, 1955),
		XOAY_ENTRANCE_POS = Vector3.new(3864.68798828125, 6.73699951171875, -1926.2139892578125),
		SKY3_Y = 4000,
		UNDER_X = 40000,
		CLOUD_REACH = 10,
		CLOUD_CENTER = Vector3.new(-4208, 1093, -373),
		CLOUD_RADIUS = 50,
		CLOUD_ENTRANCE_POS = Vector3.new(-6023.57666015625, 5469.7197265625, 2203.308349609375),
		CLOUD_SKIP_TIME = 2,
		CLOUD_INTERVAL = 0.03,
		CLOUD_HIT_INTERVAL = 0.08,
		CLOUD_ATTACK_TIME = 0.3,
	}
	local st = { lastClick = 0, arrivedAt = nil, lastEntrance = 0, cloudSkip = setmetatable({}, { __mode = "k" }) }
	local function zoneOf(pos)
		if pos.X > CFG.UNDER_X then
			return "Under"
		end
		if pos.Y > CFG.SKY3_Y then
			return "Sky3"
		end
		return "Main"
	end
	local function flyTo(H, pos)
		B(H, CFrame.new(pos), tonumber(Settings["Speed Tween "]) or 190, 8)
	end
	local function cloudPart(obj)
		if obj:IsA("BasePart") then
			return obj
		elseif obj:IsA("Model") then
			return obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
		end
	end
	local function cloudPos(obj)
		if obj:IsA("BasePart") then
			return obj.Position
		elseif obj:IsA("Model") then
			return obj:GetPivot().Position
		end
	end
	local cloudNet
	local function getCloudNet()
		if cloudNet then
			return cloudNet
		end
		local ok, res = pcall(function()
			local mods = game:GetService("ReplicatedStorage"):WaitForChild("Modules", 3)
			local net = mods and mods:WaitForChild("Net", 3)
			if not net then
				return nil
			end
			return {
				ra = net:WaitForChild("RE/RegisterAttack", 3),
				rh = require(net):RemoteEvent("RegisterHit", true),
			}
		end)
		if ok and res and res.ra and res.rh then
			cloudNet = res
		end
		return cloudNet
	end
	local function attackCloud(obj)
		local part = cloudPart(obj)
		if not part then
			return false
		end
		local n = getCloudNet()
		if not n then
			return false
		end
		n.ra:FireServer(0.3)
		n.rh:FireServer(part)
		return true
	end
	local function cloudAlive(obj)
		if not obj or not obj.Parent then
			return false
		end
		local part = cloudPart(obj)
		return part ~= nil and part.Transparency < 1
	end
	local function pickCloud(hrp)
		local map = workspace:FindFirstChild("Map")
		local sky = map and map:FindFirstChild("Sky")
		if not sky then
			return nil
		end
		local now = tick()
		local best, bestD, anyBest, anyD
		for _, obj in ipairs(sky:GetDescendants()) do
			if obj.Name:lower() == "cloud" and cloudAlive(obj) then
				local pos = cloudPos(obj)
				if pos and (pos - CFG.CLOUD_CENTER).Magnitude <= CFG.CLOUD_RADIUS then
					local d = (pos - hrp.Position).Magnitude
					if not anyD or d < anyD then
						anyBest, anyD = obj, d
					end
					if (st.cloudSkip[obj] or 0) < now and (not bestD or d < bestD) then
						best, bestD = obj, d
					end
				end
			end
		end
		if not best and anyBest then
			st.cloudSkip = setmetatable({}, { __mode = "k" })
			best = anyBest
		end
		return best
	end
	local function gate(H, waitPos, entrancePos, delay, after)
		if tick() < (st.cool or 0) then
			return false
		end
		if (H.Position - waitPos).Magnitude > 15 then
			st.arrivedAt = nil
			flyTo(H, waitPos)
			return true
		end
		local now = tick()
		if not st.arrivedAt then
			st.arrivedAt = now
			return true
		end
		if now - st.arrivedAt < 0.3 or now - st.lastEntrance < 1.5 then
			return true
		end
		if not st.attemptStart or now - st.attemptStart > 60 then
			st.attemptStart, st.attempts = now, 0
		end
		st.attempts = st.attempts + 1
		if st.attempts > 5 then
			st.cool, st.arrivedAt, st.attemptStart = now + 30, nil, nil
			return false
		end
		BuddhaOffBeforeRemote(I)
		st.lastEntrance = now
		local before = H.Position
		local t0 = tick()
		while tick() - t0 < 20 do
			k.LastCall = tick()
			I()
			pcall(function()
				game.ReplicatedStorage.Remotes.CommF_:InvokeServer("requestEntrance", entrancePos)
			end)
			task.wait(0.2)
			local hrp = getHRP()
			if not hrp or (hrp.Position - before).Magnitude > 100 then
				break
			end
		end
		st.lastEntrance = tick()
		if after then
			pcall(after)
		end
		return true
	end
	local function startClickLoop()
		if st.clicking then
			return
		end
		st.clicking = true
		getgenv().Sky3Climbing = true
		task.spawn(function()
			local lp = game:GetService("Players").LocalPlayer
			local lastEquip = 0
			local target
			while tick() - (st.climbTick or 0) < 0.6 do
				local hrp = getHRP()
				if not hrp or hrp.Position.Y > CFG.SKY3_Y then
					break
				end
				if tick() - lastEquip >= 0.5 and not getgenv().BuddhaRemoteHold then
					lastEquip = tick()
					pcall(function()
						local char = lp.Character
						local hum = char and char:FindFirstChildOfClass("Humanoid")
						local tool = NameWeapon and NameWeapon("Melee", true)
						if hum and tool and not hum.Sit and tool.Parent ~= char then
							hum:EquipTool(tool)
						end
					end)
				end
				if not cloudAlive(target) then
					target = pickCloud(hrp)
				end
				local pos = target and cloudPos(target)
				if pos then
					if (hrp.Position - pos).Magnitude > CFG.CLOUD_REACH then
						flyTo(hrp, pos)
					else
						BuddhaOffBeforeRemote(I)
						local hit = target
						target = nil
						local atkStart = tick()
						while tick() - atkStart < CFG.CLOUD_ATTACK_TIME and cloudAlive(hit) do
							local h = getHRP()
							if not h or h.Position.Y > CFG.SKY3_Y then
								break
							end
							k.LastCall = tick()
							if not getgenv().BuddhaRemoteHold then
								pcall(function()
									local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
									local tool = NameWeapon and NameWeapon("Melee", true)
									if hum and tool and not hum.Sit and tool.Parent ~= lp.Character then
										hum:EquipTool(tool)
									end
								end)
							end
							pcall(attackCloud, hit)
							task.wait(CFG.CLOUD_HIT_INTERVAL)
						end
						st.cloudSkip[hit] = tick() + CFG.CLOUD_SKIP_TIME
						I()
						pcall(function()
							game.ReplicatedStorage.Remotes.CommF_:InvokeServer("requestEntrance", CFG.CLOUD_ENTRANCE_POS)
						end)
						task.wait(0.05)
					end
				else
					target = nil
					if (hrp.Position - CFG.SKY2_POS).Magnitude > 15 then
						flyTo(hrp, CFG.SKY2_POS)
					end
				end
				task.wait(CFG.CLOUD_INTERVAL)
			end
			getgenv().Sky3Climbing = false
			st.clicking = false
		end)
	end
	local function climbSky3(H)
		st.climbTick = tick()
		if st.clicking then
			return true
		end
		local d = (H.Position - CFG.SKY2_POS).Magnitude
		if d > 60 then
			flyTo(H, CFG.SKY2_POS)
		else
			startClickLoop()
		end
		return true
	end
	function Sea1Gate.Step(H, targetPos)
		local pz, tz = zoneOf(H.Position), zoneOf(targetPos)
		if pz == tz then
			st.arrivedAt = nil
			return false
		end
		getgenv().noclip = true
		if pz == "Under" then
			return gate(H, CFG.XOAY_WAIT_POS, CFG.XOAY_ENTRANCE_POS, 0.6)
		elseif pz == "Sky3" then
			return gate(H, CFG.SKY_START_POS, CFG.SKY_ENTRANCE_POS, 0.7, function()
				local hrp = getHRP()
				if hrp and hrp.Position.Y < CFG.SKY3_Y then
					hrp.CFrame = hrp.CFrame + Vector3.new(0, 30, 0)
				end
			end)
		elseif tz == "Sky3" then
			return climbSky3(H)
		elseif tz == "Under" then
			return gate(H, CFG.UNDER_WAIT_POS, CFG.UNDER_ENTRANCE_POS, 0.6)
		end
		return false
	end
	local C2 = {
		MANSION_WAIT = Vector3.new(-287, 328, 591),
		MANSION_ENTRANCE = Vector3.new(-286.9859619140625, 306.13739013671875, 597.8905029296875),
		ROOM_WAIT = Vector3.new(2285, 42, 911),
		ROOM_ENTRANCE = Vector3.new(2284.9091796875, 15.537796020507812, 905.4727783203125),
		MANSION_R = 900,
		MANSION_MIN_Y = 200,
		ROOM_R = 600,
		DOOR_WAIT = Vector3.new(-6498, 106, -119),
		SHIP_ENTRANCE = Vector3.new(923.2130126953125, 126.97599792480469, 32852.83203125),
		SHIP_WAIT = Vector3.new(923, 125, 32853),
		DOOR_ENTRANCE = Vector3.new(-6508.55810546875, 89.035003662109375, -132.83999633789062),
		SHIP_Z = 20000,
	}
	local SHIP_FLAG = nil
	local function horiz(a, b)
		return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
	end
	local function flamZone(pos)
		if pos.Y > C2.MANSION_MIN_Y and horiz(pos, C2.MANSION_WAIT) < C2.MANSION_R then
			return "Mansion"
		end
		if horiz(pos, C2.ROOM_WAIT) < C2.ROOM_R then
			return "Room"
		end
		return nil
	end
	local function lift(cond, dy)
		return function()
			local hrp = getHRP()
			if hrp and cond(hrp.Position) then
				hrp.CFrame = hrp.CFrame + Vector3.new(0, dy, 0)
			end
		end
	end
	function Sea2Gate.Step(H, targetPos)
		local pos = H.Position
		local pShip, tShip = pos.Z > C2.SHIP_Z, targetPos.Z > C2.SHIP_Z
		if pShip ~= tShip then
			if SHIP_FLAG and not getgenv().IsUnlocked(SHIP_FLAG) then
				return false
			end
			getgenv().noclip = true
			if tShip then
				return gate(H, C2.DOOR_WAIT, C2.SHIP_ENTRANCE, 0.6, lift(function(p)
					return p.Z > C2.SHIP_Z
				end, 60))
			end
			return gate(H, C2.SHIP_WAIT, C2.DOOR_ENTRANCE, 0.6, lift(function(p)
				return p.Z < C2.SHIP_Z
			end, 30))
		end
		if pShip then
			st.arrivedAt = nil
			return false
		end
		if not getgenv().IsUnlocked("FlamingoAccess") then
			return false
		end
		local tz = flamZone(targetPos)
		if tz then
			local dM = (pos - C2.MANSION_WAIT).Magnitude
			local dR = (pos - C2.ROOM_WAIT).Magnitude
			if tz == "Mansion" and dR < dM then
				getgenv().noclip = true
				return gate(H, C2.ROOM_WAIT, C2.MANSION_ENTRANCE, 0.6, lift(function(p)
					return flamZone(p) == "Mansion"
				end, 30))
			elseif tz == "Room" and dM < dR then
				getgenv().noclip = true
				return gate(H, C2.MANSION_WAIT, C2.ROOM_ENTRANCE, 0.6, lift(function(p)
					return flamZone(p) == "Room"
				end, 30))
			end
		end
		st.arrivedAt = nil
		return false
	end
end
do
	local Sea3Gate = {}
	getgenv().Sea3Gate = Sea3Gate
	local V3 = Vector3.new
	getgenv().ShortcutWorth = function(direct, viaFly, overheadSec)
		local speed = tonumber(Settings["Speed Tween "]) or 190
		local margin = tonumber(getgenv().Sea3RouteMargin) or 0
		return viaFly + (overheadSec or 0) * speed + margin < direct
	end
	local HOP = {
		["Castle>Hydra"] = { to = "Hydra", fly = V3(-5027.0302734375, 330, -3206.70361328125), ent = V3(5662, 1013, -338), need = "indra" },
		["Hydra>Castle"] = { to = "Castle", fly = V3(5659, 1030, -334), ent = V3(-5021, 314, -3194), need = "indra" },
		["Mansion>Castle"] = { to = "Castle", fly = V3(-12463.6025390625, 398, -7566.0830078125), ent = V3(-5055, 314, -3179), need = "indra" },
		["Castle>Mansion"] = { to = "Mansion", fly = V3(-5060.41162109375, 330, -3193.224853515625), ent = V3(-12465, 374, -7554), need = "indra" },
		["Tiki>Castle"] = { to = "Castle", fly = V3(-16800, 59, 291), jump = "Castle", need = "tiki" },
		["Castle>Tiki"] = { to = "Tiki", fly = V3(-5098, 316, -3179), jump = "Tiki", need = "tiki" },
		["Tiki>Submerged"] = { to = "Submerged", fly = V3(-16269.4082, 23.9799957, 1371.66235), sub = true, need = "tiki" },
	}
	local LIFT = 100
	local REFS = {
		Hydra = { V3(3399, 72, 1572), V3(5245, 602, 251), V3(5288, 1011, 392), V3(5661, 1013, -334), V3(5659, 1030, -334) },
		Castle = { V3(-5500, 314, -2855), V3(-5055, 314, -3179), V3(-5027, 318, -3206), V3(-5060, 330, -3193), V3(-5098, 316, -3179) },
		Mansion = {
			V3(-12463, 375, -7549), V3(-12548, 337, -7481), V3(-12463.6, 398, -7566),
			V3(-12538, 339, -7817),
			V3(-12008, 339, -9179),
			V3(-10164, 340, -8321),
			V3(-12857, 853, -10715),
		},
		Tiki = { V3(-16204, 9, 479), V3(-16456, 530, 436), V3(-16800, 59, 291) },
	}
	local function minDist(pos, refs)
		local m = math.huge
		for _, r in ipairs(refs) do
			local d = (pos - r).Magnitude
			if d < m then
				m = d
			end
		end
		return m
	end
	local function nearestHub(pos)
		local best, bd
		for name, refs in pairs(REFS) do
			local d = minDist(pos, refs)
			if not bd or d < bd then
				best, bd = name, d
			end
		end
		return best, bd
	end
	local function hubOpen(name)
		if name == "Castle" then
			return true
		end
		local need = HOP["Castle>" .. name].need
		if need == "indra" then
			return getgenv().IsUnlocked("DefeatedIndraTrueForm")
		end
		if need == "tiki" then
			return getgenv().IsTikiBossKilled()
		end
		return true
	end
	local function nearestOpenHub(pos)
		local best, bd
		for name, refs in pairs(REFS) do
			if hubOpen(name) then
				local d = minDist(pos, refs)
				if not bd or d < bd then
					best, bd = name, d
				end
			end
		end
		return best
	end
	local SUB_ISLANDS = {
		["Turtle Mountain"] = V3(-9537, 7, -8348),
		["Hydra Town"] = V3(3251, 5, 2431),
		["Chocolate Land"] = V3(-155, 7, -11938),
		["Sea Castle"] = V3(-6071, 16, -2155),
		["Haunted Castle"] = V3(-9517, 20, 4565),
		["Port"] = V3(6, 10, 5397),
		["Peanut Land"] = V3(-2041, 4, -9826),
		["Great Tree"] = V3(2041, 21, -6525),
		["Ice Cream Land"] = V3(-1007, 7, -10745),
		["Cake Land"] = V3(-1989, 9, -11411),
	}
	local CAKE_ARENA = Vector3.new(-1990.67, 4532.97, -14973.67)
	local function nearestNode(pos, onlyOpen)
		if (pos - CAKE_ARENA).Magnitude <= 1000 then
			return "Cake Land"
		end
		local best, bd
		for name, p in pairs(SUB_ISLANDS) do
			local d = (pos - p).Magnitude
			if not bd or d < bd then
				best, bd = name, d
			end
		end
		for name, refs in pairs(REFS) do
			if not onlyOpen or hubOpen(name) then
				local d = minDist(pos, refs)
				if not bd or d < bd then
					best, bd = name, d
				end
			end
		end
		return best
	end
	getgenv().SubmarineDest = function(pos)
		if not Settings["Use Submarine Teleport"] then
			return nil
		end
		if not getgenv().IsTikiBossKilled() then
			return nil
		end
		local best = nearestNode(pos, true)
		if SUB_ISLANDS[best] then
			return best
		end
		return nil
	end
	local function route(ph, dh)
		local hops = {}
		if ph ~= "Castle" then
			hops[#hops + 1] = ph .. ">Castle"
		end
		if dh ~= "Castle" then
			hops[#hops + 1] = "Castle>" .. dh
		end
		return hops
	end
	local running, cancelled, cool, fails = false, false, 0, 0
	local function dbg(...)
		if getgenv().DebugSea3 then
			print("[Sea3]", ...)
		end
	end
	local lastWhy = 0
	local function why(msg)
		if getgenv().DebugSea3 and tick() - lastWhy > 3 then
			lastWhy = tick()
			print("[Sea3] bỏ qua cổng:", msg)
		end
	end
	local function alive()
		k.LastCall = tick()
		getgenv().noclip = true
		I()
	end
	local function hold(t)
		local t0 = tick()
		while tick() - t0 < t do
			if cancelled then
				return
			end
			alive()
			task.wait(0.1)
		end
	end
	local function flyTo(pos, radius, timeout)
		radius = radius or 15
		local t0 = tick()
		while tick() - t0 < (timeout or 90) do
			if cancelled then
				return false
			end
			local hrp = getHRP()
			if not hrp then
				return false
			end
			if (hrp.Position - pos).Magnitude < radius then
				return true
			end
			alive()
			B(hrp, CFrame.new(pos), tonumber(Settings["Speed Tween "]) or 190, 8)
			task.wait(0.15)
		end
		dbg("flyTo timeout/huỷ", pos)
		return false
	end
	local function doJump()
		local ch = game:GetService("Players").LocalPlayer.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if not hum then
			return
		end
		alive()
		hum.Jump = true
		pcall(function()
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
		end)
		local vim = game:GetService("VirtualInputManager")
		vim:SendKeyEvent(true, "Space", false, game)
		task.wait(0.1)
		vim:SendKeyEvent(false, "Space", false, game)
	end
	local function jumpUntilNear(name, timeout)
		local t0 = tick()
		while tick() - t0 < (timeout or 25) do
			if cancelled then
				return false
			end
			local hrp = getHRP()
			if not hrp then
				return false
			end
			if nearestHub(hrp.Position) == name then
				dbg("đã gần", name, "sau", math.floor((tick() - t0) * 10) / 10, "s")
				return true
			end
			dbg("chưa gần", name, "(đang gần", nearestHub(hrp.Position) .. ") -> nhảy")
			doJump()
			hold(0.6)
		end
		dbg("nhảy timeout, vẫn chưa tới", name)
		return false
	end
	local function runHop(h)
		dbg("hop ->", h.to, "bay tới", h.fly)
		if not flyTo(h.fly) then
			return false
		end
		hold(h.jump and 0.6 or 0.3)
		if h.sub or h.ent then
			BuddhaOffBeforeRemote(alive)
		end
		if h.sub then
			local b0 = getHRP()
			b0 = b0 and b0.Position
			local moved = false
			local t0 = tick()
			while tick() - t0 < 30 and not cancelled do
				alive()
				pcall(function()
					game:GetService("ReplicatedStorage").Modules.Net
						:FindFirstChild("RF/SubmarineWorkerSpeak")
						:InvokeServer("TravelToSubmergedIsland")
				end)
				pcall(function()
					game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("SetLastSpawnPoint", "SubmergedIsland")
				end)
				hold(0.2)
				local c0 = getHRP()
				if c0 and b0 and (c0.Position - b0).Magnitude > 500 then
					moved = true
					break
				end
			end
			dbg("TravelToSubmergedIsland dịch chuyển:", moved)
			return moved
		end
		if h.ent then
			local before = getHRP()
			before = before and before.Position
			local moved = false
			local attempt, t0 = 0, tick()
			while tick() - t0 < 30 and not cancelled do
				attempt = attempt + 1
				I()
				local ok, res = pcall(function()
					return game.ReplicatedStorage.Remotes.CommF_:InvokeServer("requestEntrance", h.ent)
				end)
				dbg("requestEntrance lần", attempt, h.ent, "ok=", ok, "res=", typeof(res), tostring(res))
				hold(0.2)
				local cur = getHRP()
				if cur and before and (cur.Position - before).Magnitude > 500 then
					moved = true
					break
				end
				dbg("chưa bị dịch chuyển, vị trí hiện tại", cur and cur.Position)
			end
			if not moved then
				dbg("requestEntrance KHÔNG dịch chuyển sau", attempt, "lần ->", h.to)
				return false
			end
		else
			if not jumpUntilNear(h.jump) then
				return false
			end
			hold(0.6)
		end
		local hrp = getHRP()
		if not hrp then
			return false
		end
		hrp.CFrame = hrp.CFrame + Vector3.new(0, LIFT, 0)
		local hub = nearestHub(hrp.Position)
		dbg("xong hop, đang ở", hub, "mong đợi", h.to, hrp.Position)
		return hub == h.to
	end
	function Sea3Gate.Cancel()
		cancelled = true
	end
	local function landingOf(h)
		if h.ent then
			return h.ent + V3(0, LIFT, 0)
		end
		local r = REFS[h.to]
		return r and r[1] or h.fly
	end
	local SUB_POCKET, SUB_NPC = V3(11538.6, -2154.7, 9827.3), V3(11427.9, -2156.4, 9726.2)
	local function routeFlyDist(pos, hops, targetPos, island)
		local cur, dist = pos, 0
		for _, key in ipairs(hops) do
			local h = HOP[key]
			dist = dist + (cur - h.fly).Magnitude
			cur = h.sub and SUB_POCKET or landingOf(h)
		end
		if island and SUB_ISLANDS[island] then
			dist = dist + (cur - SUB_NPC).Magnitude
			cur = SUB_ISLANDS[island]
		end
		return dist + (cur - targetPos).Magnitude
	end
	function Sea3Gate.Step(H, targetPos)
		if running then
			return true
		end
		if tick() < cool then
			return false
		end
		if (targetPos - Vector3.new(28282.5703125, 14896.8505859375, 105.1042709350586)).Magnitude <= 3000 then
			return false
		end
		local pos = H.Position
		local hops
		local island = getgenv().SubmarineDest(targetPos)
		if island then
			if nearestNode(pos, false) == island then
				why("player và đích cùng gần " .. island)
				return false
			end
			local ph = nearestHub(pos)
			hops = {}
			if ph ~= "Tiki" then
				if ph ~= "Castle" then
					hops[#hops + 1] = ph .. ">Castle"
				end
				hops[#hops + 1] = "Castle>Tiki"
			end
			hops[#hops + 1] = "Tiki>Submerged"
			dbg("tàu ngầm ->", island, "route", ph, table.concat(hops, " | "))
		else
			local dh = nearestOpenHub(targetPos)
			local ph = nearestHub(pos)
			if getgenv().DebugSea3 and nearestHub(targetPos) ~= dh then
				dbg("đích gần", nearestHub(targetPos), "nhưng cổng đang đóng -> dùng", dh)
			end
			if ph == dh then
				why("player và đích cùng gần đảo " .. ph)
				return false
			end
			hops = route(ph, dh)
			dbg("route", ph, "->", dh, table.concat(hops, " | "))
		end
		for _, key in ipairs(hops) do
			local need = HOP[key].need
			if need == "indra" and not getgenv().IsUnlocked("DefeatedIndraTrueForm") then
				why("Indra chưa mở (" .. key .. ")")
				return false
			end
			if need == "tiki" and not getgenv().IsTikiBossKilled() then
				why("boss Tiki chưa mở (" .. key .. "), raw=" .. tostring(getgenv().TikiBossRaw))
				return false
			end
		end
		do
			local direct = (pos - targetPos).Magnitude
			local viaFly = routeFlyDist(pos, hops, targetPos, island)
			local steps = #hops + (island and 1 or 0)
			local overheadSec = steps * (tonumber(getgenv().Sea3HopOverheadSec) or 0)
			if not getgenv().ShortcutWorth(direct, viaFly, overheadSec) then
				why(string.format("route %s dai hon bay thang (qua tele: bay %.0f + cho %.0fs >= thang %.0f) -> bay thang", table.concat(hops, " | "), viaFly, overheadSec, direct))
				return false
			end
			dbg(string.format("di duong tat loi hon: bay %.0f + cho %.0fs < thang %.0f", viaFly, overheadSec, direct))
		end
		running, cancelled = true, false
		getgenv().noclip = true
		local allOk = true
		for _, key in ipairs(hops) do
			local ok, res = pcall(runHop, HOP[key])
			if not (ok and res) then
				allOk = false
				break
			end
		end
		running = false
		dbg("kết quả chuỗi:", allOk)
		if allOk then
			fails = 0
		else
			fails = fails + 1
			if fails >= 2 then
				fails = 0
				cool = tick() + 30
			end
		end
		return true
	end
end
do
	local st = { pos = nil, tick = 0, running = false }
	local function screenOf(pos)
		local cam = workspace.CurrentCamera
		local v = cam:WorldToViewportPoint(pos)
		local vp = cam.ViewportSize
		if v.Z <= 0 or v.X < 0 or v.Y < 0 or v.X > vp.X or v.Y > vp.Y then
			cam.CFrame = CFrame.lookAt(cam.CFrame.Position, pos)
			v = cam:WorldToViewportPoint(pos)
		end
		local x = math.clamp(v.X, 1, vp.X - 1)
		local y = math.clamp(v.Y, 1, vp.Y - 1)
		if getgenv().ClickUseInset then
			y = y + game:GetService("GuiService"):GetGuiInset().Y
		end
		return x, y
	end
	getgenv().ClickWorldPos = function(pos, interval)
		local now = tick()
		if now - (st.last or 0) < (interval or getgenv().TreeClickInterval or 0.7) then
			return
		end
		st.last = now
		local x, y = screenOf(pos)
		if getgenv().DebugTreeClick then
			print("[TreeClick]", math.floor(x), math.floor(y))
		end
		local vim = game:GetService("VirtualInputManager")
		vim:SendMouseButtonEvent(x, y, 0, true, game, 1)
		vim:SendMouseButtonEvent(x, y, 0, false, game, 1)
	end
end
do
	local NPC = Vector3.new(3033, 2281, -7324)
	local running = false
	local function alive()
		k.LastCall = tick()
		getgenv().noclip = true
		I()
	end
	local function hold(t)
		local t0 = tick()
		while tick() - t0 < t do
			alive()
			task.wait(0.1)
		end
	end
	local function dbg(...)
		if getgenv().DebugTemple then
			print("[Temple]", ...)
		end
	end
	getgenv().EnterTempleOfTime = function(entry)
		if running then
			return
		end
		running = true
		pcall(function()
			local t0, arrived = tick(), false
			while tick() - t0 < 120 do
				local hrp = getHRP()
				if not hrp then
					return
				end
				if (hrp.Position - NPC).Magnitude < 15 then
					arrived = true
					break
				end
				alive()
				B(hrp, CFrame.new(NPC), tonumber(Settings["Speed Tween "]) or 190, 8)
				task.wait(0.15)
			end
			if not arrived then
				dbg("không bay tới được npc")
				return
			end
			BuddhaOffBeforeRemote(alive)
			BorrowTempleOfTime()
			hold(0.3)
			local inside = false
			local attempt, tStart = 0, tick()
			while tick() - tStart < 30 do
				attempt = attempt + 1
				BorrowTempleOfTime()
				I()
				local ok, res = pcall(function()
					return game.ReplicatedStorage.Remotes.CommF_:InvokeServer("RaceV4Progress", "Teleport")
				end)
				dbg("RaceV4Progress Teleport lần", attempt, "ok=", ok, "res=", typeof(res), tostring(res))
				hold(0.2)
				local cur = getHRP()
				if cur and (cur.Position - entry).Magnitude < 3000 then
					inside = true
					break
				end
			end
			if not inside then
				dbg("RaceV4Progress Teleport không đưa được vào đền")
				return
			end
			local hrp = getHRP()
			if hrp then
				hrp.CFrame = hrp.CFrame + Vector3.new(0, 30, 0)
			end
			dbg("đã vào đền")
		end)
		running = false
	end
end
do
	local cache, last = {}, {}
	getgenv().IsUnlocked = function(flag)
		if cache[flag] then
			return true
		end
		if tick() - (last[flag] or 0) < 10 then
			return false
		end
		last[flag] = tick()
		local ok, res = pcall(function()
			return game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("GetUnlockables")
		end)
		if getgenv().DebugUnlock then
			print("[Unlock]", flag, ok, typeof(res), type(res) == "table" and tostring(res[flag]) or "-")
		end
		if ok and type(res) == "table" and res[flag] then
			cache[flag] = true
		end
		return cache[flag] == true
	end
end
do
	local cache, lastAsk = false, 0
	getgenv().IsTikiBossKilled = function()
		if cache then
			return true
		end
		if tick() - lastAsk < 5 then
			return false
		end
		lastAsk = tick()
		local ok, res = pcall(function()
			local ev = game:GetService("ReplicatedStorage").Modules.Net:FindFirstChild("RF/SubmarineWorkerSpeak")
			return ev and ev:InvokeServer("AskKilledTikiBoss")
		end)
		getgenv().TikiBossRaw = res
		if getgenv().DebugTikiBoss then
			print("[TikiBoss]", ok, typeof(res), tostring(res))
		end
		if ok and res == true then
			cache = true
		end
		return cache
	end
end
function toTarget(P, e)
	LPH_ATTRIBUTES(VM(NONE))
	if typeof(P) ~= "CFrame" then
		return
	end
	local Y = t.Character
	if not Y or not Y:FindFirstChild("HumanoidRootPart") then
		return
	end
	local H, Z = Y.HumanoidRootPart, Y:FindFirstChildOfClass("Humanoid")
	if not Z then
		return
	end
	k.LastCall = tick()
	local ownSeat = not G and not ReadyToDodge and Settings["Use Boat Tween"] and getgenv().BoatTween
		and getgenv().BoatTween.OwnsSeat(Z)
	if Z and Z.Sit and not ownSeat then
		TweenManager.CancelCurrent()
		task.wait(0.1)
		getgenv().noclip = false
		d:SendKeyEvent(true, "Space", false, game)
		task.wait()
		d:SendKeyEvent(false, "Space", false, game)
		task.wait(0.1)
		if H:FindFirstChild("EffectsSY") then
			H.EffectsSY:Destroy()
		end
		Z.Jump = true
		task.wait(0.1)
		H.CFrame = H.CFrame * CFrame.new(0, 10, 0)
		return
	end
	if not H:FindFirstChild("FloatForce") and not ownSeat then
		y(H)
	end
	do
		local cpMob = getgenv().DodgeCakePrinceMob
		if ReadyToDodge and cpMob and cpMob.Parent and cpMob:FindFirstChild("HumanoidRootPart") then
			TweenManager.CancelTweenOnly()
			I()
			H.CFrame = cpMob.HumanoidRootPart.CFrame * CFrame.new(0, -30, 0)
			return
		end
	end
	Y = (P.Position - H.Position).Magnitude
	if Settings["Teleport Y"] then
		local d, y = Settings["% Health Player"] or 40, Z.Health / Z.MaxHealth
		local C = d / 100
		if y < C then
			G = true
		else
			d = Z.Health / Z.MaxHealth
			if d > 0.8 then
				G = false
			end
		end
	end
	-- Ne skill Terrorshark: teleport thang len / xuong, khong tween
	if not G and (getgenv().DodgeTero or getgenv().DodgeTeroDown) then
		local cf = P
		if getgenv().DodgeTero then
			cf = P * CFrame.new(0, 200, 0)
		else
			getgenv().DodgeTeroDown = false
		end
		-- muc tieu qua xa thi de tween binh thuong
		if (cf.Position - H.Position).Magnitude <= 500 then
			TweenManager.CancelTweenOnly()
			H.CFrame = cf
			H.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			H.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
			return
		end
	end
	if Y < (e and 8 or 100) and not G and not ReadyToDodge then
		getgenv().DodgeDescend = false
	end
	if game.PlaceId ~= 122478697296975 then
		e = CFrame.new(28609.392578125, 14896.533203125, 106.4216537475586)
		if
			game.PlaceId == getgenv().CheckPlaceId
			and (P.Position - e.Position).Magnitude > 3000
			and (e.Position - H.Position).Magnitude <= 3000
		then
			B(H, e, 400, 8)
			if (e.Position - H.Position).Magnitude < 8 then
				BuddhaOffBeforeRemote()
				game:GetService("ReplicatedStorage")
					:WaitForChild("Remotes")
					:WaitForChild("CommF_")
					:InvokeServer("RaceV4Progress", "Check")
				game:GetService("ReplicatedStorage")
					:WaitForChild("Remotes")
					:WaitForChild("CommF_")
					:InvokeServer("RaceV4Progress", "TeleportBack")
				TweenManager.CancelCurrent()
			end
			return
		end
		-- Uu tien: portal -> submarine -> cong portal (Sea1Gate/Sea2Gate/Sea3Gate)
		-- Dich dang di bang submarine (vao Submerged tu Tiki): portal toi Tiki (gan NPC) thay vi tween toi NPC
		do
			local portalTarget = P.Position
			local subZone = Vector3.new(11538.599609375, -2154.7021484375, 9827.3125)
			if
				game.PlaceId == getgenv().CheckPlaceId
				and (P.Position - subZone).Magnitude <= 3000
				and (subZone - H.Position).Magnitude > 3000
				and getgenv().IsTikiBossKilled()
			then
				portalTarget = Vector3.new(-16269.4082, 23.9799957, 1371.66235) -- NPC submarine o Tiki
			end
			if Settings["Use Portal Teleport"] and getgenv().PortalStep and getgenv().PortalStep(H, portalTarget) then
				return
			end
		end
		Z = Vector3.new(11538.599609375, -2154.7021484375, 9827.3125)
		if
			game.PlaceId == getgenv().CheckPlaceId
			and (P.Position - Z).Magnitude <= 3000
			and (Z - H.Position).Magnitude > 3000
			and getgenv().IsTikiBossKilled()
		then
			local d = CFrame.new(
				-16269.4082,
				23.9799957,
				1371.66235,
				-0.999388933,
				0,
				-0.0349550731,
				0,
				1,
				0,
				0.0349550731,
				0,
				-0.999388933
			)
			B(H, d, 350, 8)
			if (d.Position - H.Position).Magnitude < 8 then
				BuddhaOffBeforeRemote()
				game:GetService("ReplicatedStorage").Modules.Net
					:FindFirstChild("RF/SubmarineWorkerSpeak")
					:InvokeServer(unpack({ [1] = "TravelToSubmergedIsland" }))
				game:GetService("ReplicatedStorage").Remotes.CommF_
					:InvokeServer(unpack({ [1] = "SetLastSpawnPoint", [2] = "SubmergedIsland" }))
				TweenManager.CancelCurrent()
			end
			return
		end
		if
			game.PlaceId == getgenv().CheckPlaceId
			and (P.Position - Z).Magnitude > 3000
			and (Z - H.Position).Magnitude <= 3000
		then
			local d = CFrame.new(
				11427.9189,
				-2156.36401,
				9726.24023,
				-0.929097056,
				-7.17796156E-34,
				0.369835705,
				-7.17796156E-34,
				1,
				1.37611875E-34,
				-0.369835705,
				-1.37611875E-34,
				-0.929097056
			)
			B(H, d, 350, 8)
			if (d.Position - H.Position).Magnitude < 8 then
				BuddhaOffBeforeRemote()
				local subIsland = getgenv().SubmarineDest(P.Position)
				if subIsland then
					task.wait(0.6)
				end
				game:GetService("ReplicatedStorage").Modules.Net
					:FindFirstChild("RF/SubmarineTransportation")
					:InvokeServer(unpack({ [1] = "GetAvailableLocations" }))
				game:GetService("ReplicatedStorage").Modules.Net
					:FindFirstChild("RF/SubmarineTransportation")
					:InvokeServer(unpack({ [1] = "InitiateTeleport", [2] = subIsland or "Tiki Outpost" }))
				if subIsland then
					task.wait(0.6)
				end
				TweenManager.CancelCurrent()
			end
			return
		end
		if game.PlaceId == getgenv().CheckPlaceId3 and getgenv().Sea1Gate.Step(H, P.Position) then
			return
		end
		if game.PlaceId == getgenv().CheckPlaceId2 and getgenv().Sea2Gate.Step(H, P.Position) then
			return
		end
		if game.PlaceId == getgenv().CheckPlaceId and getgenv().Sea3Gate.Step(H, P.Position) then
			return
		end
		local l, d, _
		if Y >= 3000 and game.PlaceId ~= getgenv().CheckPlaceId3 and game.PlaceId ~= getgenv().CheckPlaceId2 then
			for o, y in pairs(Q) do
				local Q = (P.Position - y).Magnitude
				if
					Q <= 3000
					and (not _ or Q < _)
					and (o == "Temple Clock" or not getgenv().ShortcutWorth or getgenv().ShortcutWorth(Y, Q, tonumber(getgenv().EntranceOverheadSec) or 0))
					and not (
						game.PlaceId == getgenv().CheckPlaceId
						and (o == "Caslte On The Sea" or o == "Hydra" or o == "Mansion")
					)
				then
					_, l, d = Q, o, y
				end
			end
		end
		if d then
			getgenv().noclip = true
			if l == "Temple Clock" then
				getgenv().EnterTempleOfTime(d)
				return
			end
			BuddhaOffBeforeRemote(I)
			I()
			game.ReplicatedStorage.Remotes.CommF_:InvokeServer("requestEntrance", d)
			task.wait(0.1)
			return
		end
		local Q, I, o, y = N(H.Position), N(P.Position), V(P.Position), V(H.Position)
		if I and I.Name == "Celestial Domain" and (not Q or Q.Name ~= "Celestial Domain") then
			d = DetectNpcOni()
			if not d or not d:FindFirstChild("HumanoidRootPart") then
				return
			end
			_ = d.HumanoidRootPart.CFrame * CFrame.new(0, 0, 20)
			B(H, _, 350, 12)
			if (_.Position - H.Position).Magnitude < 300 then
				BuddhaOffBeforeRemote()
				game:GetService("ReplicatedStorage").Modules.Net
					:WaitForChild("RF/CelestialDomainTransportation")
					:InvokeServer("InitiateTeleportToTemple")
				CelestialDomainController:LoadMap()
				TweenManager.CancelCurrent()
				task.wait(1)
			end
			return
		end
		if o and (o.Name == "Celestial Domain (Interior)" or o.Name == "Celestial Domain <Interior>") then
			if Q and Q.Name == "Celestial Domain" then
				BuddhaOffBeforeRemote()
				game:GetService("ReplicatedStorage").Modules.Net
					:WaitForChild("RF/CelestialDomainTransportation")
					:InvokeServer("InitiateTeleportToInterior")
				TweenManager.CancelCurrent()
				task.wait(1)
				return
			end
			l = y and (y.Name == "Celestial Domain (Interior)" or y.Name == "Celestial Domain <Interior>")
			if not Q or Q.Name ~= "Celestial Domain" and not l then
				_ = DetectNpcOni()
				if not _ or not _:FindFirstChild("HumanoidRootPart") then
					return
				end
				d = _.HumanoidRootPart.CFrame * CFrame.new(0, 0, 20)
				B(H, d, 350, 12)
				if (d.Position - H.Position).Magnitude < 300 then
					BuddhaOffBeforeRemote()
					game:GetService("ReplicatedStorage").Modules.Net
						:WaitForChild("RF/CelestialDomainTransportation")
						:InvokeServer("InitiateTeleportToTemple")
					CelestialDomainController:LoadMap()
					TweenManager.CancelCurrent()
					task.wait(1)
					game:GetService("ReplicatedStorage").Modules.Net
						:WaitForChild("RF/CelestialDomainTransportation")
						:InvokeServer("InitiateTeleportToInterior")
				end
				return
			end
		end
		if
			y
			and (y.Name == "Celestial Domain (Interior)" or y.Name == "Celestial Domain <Interior>")
			and (not o or o.Name ~= "Celestial Domain (Interior)" and o.Name ~= "Celestial Domain <Interior>")
		then
			BuddhaOffBeforeRemote()
			game:GetService("ReplicatedStorage").Modules.Net
				:WaitForChild("RF/CelestialDomainTransportation")
				:InvokeServer("Leave")
			TweenManager.CancelCurrent()
			task.wait(1)
			return
		end
		if Q and Q.Name == "Celestial Domain" and (not I or I.Name ~= "Celestial Domain") then
			BuddhaOffBeforeRemote()
			game:GetService("ReplicatedStorage").Modules.Net
				:WaitForChild("RF/CelestialDomainTransportation")
				:InvokeServer("Leave")
			TweenManager.CancelCurrent()
			return
		end
		if
			game.PlaceId == getgenv().CheckPlaceId
			and (workspace.Map:FindFirstChild("CakeLoaf"))
			and (workspace.Map.CakeLoaf:FindFirstChild("BigMirror"))
			and (workspace.Map.CakeLoaf.BigMirror:FindFirstChild("Main"))
			and (Vector3.new(-1990.67, 4532.97, -14973.67) - P.Position).Magnitude <= 1000
			and (Vector3.new(-1990.67, 4532.97, -14973.67) - H.Position).Magnitude > 1000
		then
			B(H, workspace.Map.CakeLoaf.BigMirror.Main.CFrame, 400, 8)
			return
		end
	end
	if ShouldResetTeleportSmart(P) then
		if BypassTp.TweenBypass(P) then
			return
		end
	end
	if H.Position.Y < -60 and H.Position.Y > -100 then
		H.CFrame = H.CFrame * CFrame.new(0, 20, 0)
	end
	if ReadyToDodge and getgenv().DodgeSkillMobActive and not G then
		-- Ne skill mob: giu X/Z cua player luc bat dau ne, teleport thang len Y + 200, khong bam theo mob
		getgenv().DodgeDescend = false
		local anchor = getgenv().DodgeAnchor
		if not anchor then
			anchor = H.Position
			getgenv().DodgeAnchor = anchor
		end
		local dodgeCF = CFrame.new(anchor.X, anchor.Y + 200, anchor.Z) * (H.CFrame - H.CFrame.Position)
		TweenManager.CancelTweenOnly()
		H.CFrame = dodgeCF
		H.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		H.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
		return
	end
	do
		-- Mob xong skill: teleport xuong Y farm, giu nguyen X/Z, lan goi sau moi bay theo mob
		local anchor = getgenv().DodgeAnchor
		if anchor and not ReadyToDodge then
			getgenv().DodgeAnchor = nil
			getgenv().DodgeDescend = false
			if not G then
				local flat = Vector3.new(anchor.X - P.Position.X, 0, anchor.Z - P.Position.Z).Magnitude
				if flat <= 300 then
					TweenManager.CancelTweenOnly()
					H.CFrame = CFrame.new(anchor.X, P.Position.Y, anchor.Z) * (H.CFrame - H.CFrame.Position)
					H.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
					H.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
					return
				end
			end
		end
	end
	Z = CFrame.new()
	Z = (function() if ReadyToDodge then return (CFrame.new(0, 200, 0)) else return (function() if G then return (CFrame.new(0, Settings["Distance Teleport Y"] or 800, 0)) else return Z end end)() end end)()
	if ReadyToDodge then getgenv().DodgeDescend = true end
	local dodgeSpd = (ReadyToDodge or getgenv().DodgeDescend) and not G and 1000 or nil
	Y, e = dodgeSpd or Settings["Speed Tween "] or 190, P * Z
	B(H, e, Y)
end
getgenv().BackupTween = toTarget
end

-- ============================ SECTION: ATTACK (nguyên văn attack.lua) ============================
do
local t = game.Players.LocalPlayer
local S = game:GetService("Players")
local L = game:GetService("ReplicatedStorage")
-- ----- core.lua:7494-8288 -----
function equiptool(g)
	if getgenv().Sky3Climbing then
		return
	end
	if g and (t:FindFirstChild("Backpack")) and (t.Backpack:FindFirstChild(g)) and not t.Character.Humanoid.Sit then
		t.Character.Humanoid:EquipTool(t.Backpack:FindFirstChild(g))
	end
end
function HoldDelay(key, toolName)
	local tool = t.Character and t.Character:FindFirstChild(toolName)
	local tip = tool and tool:IsA("Tool") and tool.ToolTip or ""
	return tonumber(Settings["Skill " .. tostring(key) .. " " .. tostring(tip)]) or 0.5
end
function NameWeapon(g, G)
	local function m(E)
		local l, Q, d = next, E:GetChildren()
		for E, E in l, Q, d do
			if E:IsA("Tool") and E.ToolTip == g then
				return G and E or E.Name
			end
		end
	end
	local bp = t:FindFirstChild("Backpack")
	return (bp and m(bp)) or (t.Character and m(t.Character))
end
local g, G, m, E =
	require(game:GetService("ReplicatedStorage").Mouse),
	require(game:GetService("ReplicatedStorage").Modules.CombatUtil),
	require(game:GetService("ReplicatedStorage").Modules.Net),
	game:GetService("ReplicatedStorage").Modules.Net:WaitForChild("RE/RegisterAttack")
local l = m:RemoteEvent("RegisterHit", true)
local function m(Q, d, I)
	local _ = {}
	for o, o in pairs(Q:GetChildren()) do
		if o:IsA("BasePart") and (o.Position - d).Magnitude <= I then
			table.insert(_, o)
		end
	end
	return _
end
local function Q(d)
	local I = {}
	for _, _ in pairs(game:GetService("Workspace"):WaitForChild("Enemies"):GetChildren()) do
		table.insert(I, _)
	end
	if d then
		for d, d in pairs(game:GetService("Workspace"):WaitForChild("Characters"):GetChildren()) do
			table.insert(I, d)
		end
	end
	return I
end
getgenv().getBladeHits = function(d, I, _, o)
	local V = {}
	for N, y in pairs(Q(o)) do
		if y:IsDescendantOf(Workspace) and y ~= d and (y:FindFirstChild("HumanoidRootPart")) then
			local Q, d = y.HumanoidRootPart, S:GetPlayerFromCharacter(y) and _ / 1.5 or _
			N = { Q.Position }
			if Q.Size.Y > 5 then
				table.insert(N, (Q.CFrame * CFrame.new(0, -Q.Size.Y * 1.5 + 3, 0)).Position)
			end
			for _, _ in pairs(N) do
				if (_ - I[1].Position).Magnitude < 10 + d + Q.Size.X / 2 then
					for _, _ in pairs(m(y, I[1].Position, d + Q.Size.X / 2)) do
						table.insert(V, _)
					end
					break
				end
			end
		end
	end
	return V
end
local m = {
	RightUpperArm = true,
	RightLowerArm = true,
	RightHand = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	RightFoot = true,
	LeftUpperArm = true,
	LeftLowerArm = true,
	LeftHand = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
	LeftFoot = true,
	UpperTorso = true,
	LowerTorso = true,
	Head = true,
}
function AttackAOE(Q, d)
	local I, _, o, V, N = {}, {}, getgenv().getBladeHits, t.Character, { t.Character.HumanoidRootPart }
	for y, P in o(V, N, Q or 80, d) do
		y = G:GetRigOfHitPart(P)
		if y and not _[y] and m[P.Name] and (G:IsVulnerable(y)) then
			local m, Q = y:FindFirstChild("Summoner"), t.Character:FindFirstChild("Summoner")
			if
				y ~= t.Character
				and (not Q or y ~= Q.Value.Character)
				and (
					not S:GetPlayerFromCharacter(t.Character)
					or not m
					or m.Value ~= S:GetPlayerFromCharacter(t.Character)
				)
			then
				table.insert(I, { y, P })
				_[y] = true
			end
		end
	end
	return #I > 0 and I or nil
end
v_u_27 = 0
v_u_28 = false
v_u_33 = false
v_u_31 = nil
v_u_32 = 0
v_u_21 = 0
v_u_16 = 1
CameraShakerMain = require(game:GetService("ReplicatedStorage").Util.CameraShaker.Main)
CameraShaker = require(game:GetService("ReplicatedStorage").Util.CameraShaker)
function attackMelee(m)
	local Q = game.Players.LocalPlayer.Character:FindFirstChildOfClass("Tool")
	if not Q then
		return
	end
	local d = AttackAOE(m, false)
	if not d then
		return
	end
	m = game.Players.LocalPlayer.Character.Humanoid
	local I = m and m.RootPart
	I = I and I.Parent
	local _ = G:GetMovesetAnimCache(m)
	if _ then
		m = G:GetWeaponName(Q)
		local Q = G:GetWeaponData(m)
		local o, V = Q.WeaponType, Q.Moveset
		if G:CanAttack(I, o) then
			v_u_33 = true
			v_u_32 = 5
			v_u_21 = os.clock()
			v_u_27 = v_u_27 + (1)
			if v_u_27 > #V.Basic then
				v_u_27 = 1
			end
			Q = _[G:GetPureWeaponName(m) .. "-basic" .. v_u_27]
			E:FireServer(Q.Length / (Q:GetAttribute("SpeedMult") or 1))
			l:FireServer(table.remove(d, 1)[2], d)
			Q:Play(0.100000001, 1, 1 * (Q:GetAttribute("SpeedMult") or 1))
			v_u_28 = true
			task.delay(Q.Length / (Q:GetAttribute("SpeedMult") or 1) * v_u_16, function()
				v_u_28 = false
			end)
			v_u_31 = Q
			table.clear(d)
		end
	end
end
AttackFunction = function(G)
	LPH_ATTRIBUTES(VM(NONE))
	local stunV = t.Character and t.Character:FindFirstChild("Stun")
	if not stunV or stunV.Value ~= 0 then
		return
	end
	if not Settings["Attack No Animation "] then
		attackMelee(G)
	else
		local m = AttackAOE(G, false)
		if not m then
			return
		end
		E:FireServer(0)
		l:FireServer(table.remove(m, 1)[2], m)
		table.clear(m)
	end
end
getgenv().AttackFunctionnhungSuperTrial = function()
	LPH_ATTRIBUTES(VM(NONE))
	local stunV = t.Character and t.Character:FindFirstChild("Stun")
	if not stunV or stunV.Value ~= 0 then
		return
	end
	local G = AttackAOE(80, true)
	if not G then
		return
	end
	E:FireServer(0)
	l:FireServer(table.remove(G, 1)[2], G)
	table.clear(G)
end
getgenv().AttackFunctionnhungSuper = getgenv().AttackFunctionnhungSuperTrial
local G = require(game:GetService("ReplicatedStorage").Mouse)
v_u_50 = nil
v_u_51 = 1
v_u_52 = time
v_u_53 = v_u_52()
local iceLightNet
local function getIceLightNet()
	if iceLightNet then
		return iceLightNet
	end
	local ok, res = pcall(function()
		local mods = game:GetService("ReplicatedStorage"):WaitForChild("Modules", 3)
		local net = mods and mods:WaitForChild("Net", 3)
		if not net then
			return nil
		end
		return { ra = net:WaitForChild("RE/RegisterAttack", 3), rh = net:WaitForChild("RE/RegisterHit", 3) }
	end)
	if ok and res and res.ra and res.rh then
		iceLightNet = res
	end
	return iceLightNet
end
-- Attack cho Ice / Light: RegisterAttack(0) + RegisterHit(firstPart, hitList, id)
-- target: model mob (hoac BasePart neu targetIsPart); them cac mob song trong range quanh player
getgenv().IceLightAttack = function(target, targetIsPart, range)
	local n = getIceLightNet()
	if not n then
		return false
	end
	local ch = t.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	range = range or 60
	local hitList, seen, firstPart = {}, {}, nil
	local function add(mob, part)
		if not mob or seen[mob] then
			return
		end
		part = part or mob:FindFirstChild("HumanoidRootPart") or mob:FindFirstChildWhichIsA("BasePart")
		if part then
			seen[mob] = true
			firstPart = firstPart or (mob:FindFirstChild("Head") or part)
			hitList[#hitList + 1] = { mob, part }
		end
	end
	if target then
		if targetIsPart then
			if typeof(target) == "Instance" and target:IsA("BasePart") then
				add(target:FindFirstAncestorOfClass("Model") or target, target)
			end
		else
			add(target)
		end
	end
	local enemies = workspace:FindFirstChild("Enemies")
	if enemies then
		for _, mob in ipairs(enemies:GetChildren()) do
			if not seen[mob] and not mob:GetAttribute("IsBoat") then
				local hum = mob:FindFirstChildOfClass("Humanoid")
				local hrp = mob:FindFirstChild("HumanoidRootPart")
				if hum and hum.Health > 0 and hrp and (hrp.Position - root.Position).Magnitude <= range then
					add(mob, hrp)
				end
			end
		end
	end
	if not firstPart then
		return false
	end
	local id = tostring(t.UserId):sub(2, 4) .. tostring(coroutine.running()):sub(11, 15)
	n.ra:FireServer(0)
	n.rh:FireServer(firstPart, hitList, id)
	return true
end
local function m(E, l, Q)
	-- M1 fruit dung logic cua toggle Aura Fruit (LeftClickRemote:FireServer(dir, 1) -> RemoteEvent:FireServer(false))
	local d = t.Character
	local root = d and (d.PrimaryPart or d:FindFirstChild("HumanoidRootPart"))
	if not root or not E then
		return false
	end
	local pos = Q and E.Position or E.PrimaryPart and E.PrimaryPart.Position
	if not pos then
		return false
	end
	-- bao cho Aura Fruit biet farm dang dung fruit -> Aura Fruit tam dung
	getgenv().__FruitFarmAt = tick()
	-- uu tien fruit dang cam, sau do tool bat ky co LeftClickRemote (giong Aura Fruit)
	local tool
	local fruitName = NameWeapon("Blox Fruit")
	local held = fruitName and d:FindFirstChild(fruitName)
	if held and (fruitName == "Ice-Ice" or fruitName == "Light-Light") and (not Q or typeof(E) == "Instance") then
		local nowIL = tick()
		if nowIL - (getgenv().__FruitM1Last or 0) < 0.1 then
			return true
		end
		getgenv().__FruitM1Last = nowIL
		return getgenv().IceLightAttack(E, Q) == true
	end
	if held and held:FindFirstChild("LeftClickRemote") then
		tool = held
	else
		for _, v in ipairs(d:GetChildren()) do
			if v:IsA("Tool") and v:FindFirstChild("LeftClickRemote") then
				tool = v
				break
			end
		end
	end
	if not tool then
		-- fruit khong co LeftClickRemote: giu cach cu (TAP)
		if not held then
			return false
		end
		local rf, re = held:FindFirstChild("RemoteFunction"), held:FindFirstChild("RemoteEvent")
		if rf then
			if re then
				re:FireServer(pos)
			end
			rf:InvokeServer("TAP")
			return true
		end
		return false
	end
	-- Giong Aura Fruit: Blade-Blade / Gas-Gas ban theo huong mob, fruit thuong (Ice, Light, ...) ban xuong dat
	local name = tool.Name
	local isGas, isBlade = name == "Gas-Gas", name == "Blade-Blade"
	local now = tick()
	if now - (getgenv().__FruitM1Last or 0) < (isGas and 0.03 or 0.08) then
		return true
	end
	getgenv().__FruitM1Last = now
	local remote = tool.LeftClickRemote
	if isGas or isBlade or Q then
		local offset = pos - root.Position
		local unit = offset.Magnitude < 0.01 and Vector3.new(0.01, -0.8, 0.01) or offset.Unit
		if isBlade then
			local st = getgenv().__BladeCombo
			if not st or now - st.last > 0.65 then
				st = { n = 0, last = now }
				getgenv().__BladeCombo = st
			end
			st.n = st.n >= 5 and 1 or st.n + 1
			st.last = now
			remote:FireServer(unit, st.n)
		else
			remote:FireServer(unit, 1)
		end
	else
		remote:FireServer(Vector3.new(0.01, -500, 0.01), 1, true)
	end
	return true
end
getgenv().UseFruitM1 = function(g, E)
	return m(g, E, false)
end
getgenv().UseFruitM1Boat = function(g, E)
	return m(g, E, true)
end
getgenv().PathClickM1 = {}
local function g(m)
	__KDC(m.ChildAdded, function(m)
		if m:IsA("Tool") then
			task.wait(0.5)
			local E = m:FindFirstChild("RemoteFunction")
			if E then
				getgenv().PathClickM1[m.Name] = E
			end
		end
	end)
end
if t.Character then
	g(t.Character)
end
__KDC(t.CharacterAdded, g)
local function m(E)
	return t.Character
		and (t.Character:FindFirstChild("HumanoidRootPart"))
		and E
		and (E:FindFirstChild("HumanoidRootPart"))
		and E.Humanoid.Health > 0
		and (t.Character.HumanoidRootPart.Position - E.HumanoidRootPart.Position).Magnitude < 70
end
AutoSkillVMelees = { ["Black Leg"] = true, ["Death Step"] = true }
function IsMeleeSkillReady(meleeName, key)
	local main = game.Players.LocalPlayer.PlayerGui:FindFirstChild("Main")
	local skills = main and main:FindFirstChild("Skills")
	local list = skills and skills:FindFirstChild(meleeName)
	local frame = list and list:FindFirstChild(key)
	if not frame or not frame:IsA("Frame") then
		return false
	end
	local cooldown = frame:FindFirstChild("Cooldown")
	if not cooldown or cooldown.Size.X.Scale > 0 then
		return false
	end
	local title = frame:FindFirstChild("Title")
	if title and title:IsA("TextLabel") and title.TextColor3.R <= 0.9 then
		return false
	end
	return true
end
local legVRunning, legVRetryAt = false, 0
getgenv().LegVSkillEnsure = function()
	if legVRunning or getgenv().Sky3Climbing or tick() < legVRetryAt then
		return
	end
	local meleeName = NameWeapon("Melee")
	if not meleeName or not AutoSkillVMelees[meleeName] then
		return
	end
	local ch = t.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or hum.Sit then
		return
	end
	legVRunning = true
	pcall(function()
		local skills = t.PlayerGui:FindFirstChild("Main") and t.PlayerGui.Main:FindFirstChild("Skills")
		if skills and not skills:FindFirstChild(meleeName) then
			equiptool(meleeName)
			task.wait(0.3)
			if not skills:FindFirstChild(meleeName) then
				legVRetryAt = tick() + 5
				return
			end
		end
		if not IsMeleeSkillReady(meleeName, "V") then
			return
		end
		if not ch:FindFirstChild(meleeName) then
			equiptool(meleeName)
			task.wait(0.15)
		end
		if ch:FindFirstChild(meleeName) then
			local vim = game:GetService("VirtualInputManager")
			vim:SendKeyEvent(true, "V", false, game)
			if Settings["Use skill fast dont hold"] then
				task.wait(0.05)
			else
				task.wait(HoldDelay("V", meleeName))
			end
			vim:SendKeyEvent(false, "V", false, game)
		end
	end)
	legVRunning = false
end
getgenv().ClickM1 = function(E, l)
	if E and getgenv().BuddhaFarmEnsure then
		getgenv().BuddhaFarmEnsure()
	end
	if E and getgenv().LegVSkillEnsure and (Settings["Select Weapon"] or "Melee") == "Melee" then
		getgenv().LegVSkillEnsure()
	end
	if not m(E) then
		return
	end
	if Settings["Select Weapon"] == "Blox Fruit" then
		if getgenv().UseFruitM1(E) then
			return
		end
	end
	AttackFunction(l and 80 or 30)
end
getgenv().ClickM1Dungeon = function(E, l)
	if E and getgenv().BuddhaFarmEnsure then
		getgenv().BuddhaFarmEnsure()
	end
	if E and getgenv().LegVSkillEnsure and (Settings["Select Weapon Dungeon"] or "Melee") == "Melee" then
		getgenv().LegVSkillEnsure()
	end
	if not m(E) then
		return
	end
	if Settings["Select Weapon Dungeon"] == "Blox Fruit" then
		if getgenv().UseFruitM1(E) then
			return
		end
	end
	AttackFunction(l and 80 or 30)
end
getgenv().ClickM1Volcano = function(E, l)
	if E and getgenv().BuddhaFarmEnsure then
		getgenv().BuddhaFarmEnsure()
	end
	if E and getgenv().LegVSkillEnsure and (Settings["Select Weapon Kill Golem"] or "Melee") == "Melee" then
		getgenv().LegVSkillEnsure()
	end
	if not m(E) then
		return
	end
	if Settings["Select Weapon Kill Golem"] and Settings["Select Weapon Kill Golem"] == "Blox Fruit" then
		if getgenv().UseFruitM1(E) then
			return
		end
	end
	AttackFunction(l and 80 or 30)
end
local m = L:WaitForChild("Modules")
getgenv().SpamGunDragonStorm = function(E)
	local l, Q = require(m.CombatUtil), t.Character
	local d = Q and (Q:FindFirstChild("Dragonstorm"))
	if not d or (l:IsGunReloading(d)) then
		return
	end
	l = getupvalues(require(L.Controllers.CombatController).Attack)[9]
	local I, _, o, V, N, y, P =
		debug.getupvalue(l, 15),
		debug.getupvalue(l, 13),
		debug.getupvalue(l, 16),
		debug.getupvalue(l, 17),
		debug.getupvalue(l, 14),
		debug.getupvalue(l, 12),
		debug.getupvalue(l, 18)
	Q = y * _
	d = ((N * _ + y * I) % o * o + Q) % V
	N = math.floor(d / o)
	y = d - N * o
	P = P + (1)
	debug.setupvalue(l, 15, I)
	debug.setupvalue(l, 13, _)
	debug.setupvalue(l, 16, o)
	debug.setupvalue(l, 17, V)
	debug.setupvalue(l, 14, N)
	debug.setupvalue(l, 12, y)
	debug.setupvalue(l, 18, P)
	L.Remotes.Validator2:FireServer(math.floor(d / V * 16777215), P)
	m.Net:FindFirstChild("RE/ShootGunEvent"):FireServer(E.Position, { E })
end
do
	local RS = game:GetService("ReplicatedStorage")
	local VIM = game:GetService("VirtualInputManager")
	local GuiService = game:GetService("GuiService")
	local lp = game:GetService("Players").LocalPlayer
	getgenv().ShootGunRange = getgenv().ShootGunRange or 500
	getgenv().ShootGunDelay = getgenv().ShootGunDelay or 0.02
	local function findNetRemote(name)
		local net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
		if not net then
			return
		end
		local r = net:FindFirstChild(name)
		if r then
			return r
		end
		for _, v in ipairs(net:GetDescendants()) do
			if v:IsA("RemoteEvent") and v.Name == name then
				return v
			end
		end
	end
	local function shootPart(m)
		if not m:IsA("Model") then
			return
		end
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum then
			if hum.Health <= 0 then
				return
			end
			return m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Head")
		end
		local hv = m:FindFirstChild("Health")
		if hv and hv:IsA("ValueBase") and hv.Value <= 0 then
			return
		end
		local n = m.Name
		if n:find("Leviathan", 1, true) then
			if n == "Leviathan" and m:GetAttribute("Armored") then
				return
			end
			if n == "Leviathan Tail" and not m:GetAttribute("HealthEnabled") then
				return
			end
			return m:FindFirstChild("Hitbox11") or m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
		end
		if m:FindFirstChild("Engine") and hv then
			return m.Engine
		end
		if m:FindFirstChild("HealthBBG") then
			return m:FindFirstChild("HumanoidRootPart")
		end
	end
	getgenv().GetShootGunTarget = function(range)
		local char = lp.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		local best, bd = nil, range or getgenv().ShootGunRange
		for _, folder in ipairs({ workspace:FindFirstChild("Enemies"), workspace:FindFirstChild("SeaBeasts") }) do
			if folder then
				for _, m in ipairs(folder:GetChildren()) do
					local part = shootPart(m)
					if part then
						local d = (root.Position - part.Position).Magnitude
						if d < bd then
							best, bd = part, d
						end
					end
				end
			end
		end
		return best
	end
	getgenv().ShootGunDS = function(part)
		if not part then
			return
		end
		local char = lp.Character
		if not (char and char:FindFirstChild("Dragonstorm")) then
			return
		end
		local ev = findNetRemote("RE/ShootGunEvent")
		if ev then
			pcall(function()
				ev:FireServer(part.Position, { part })
			end)
		end
		pcall(function()
			VIM:SendMouseButtonEvent(0, 0, 0, true, game, 1)
			VIM:SendMouseButtonEvent(0, 0, 0, false, game, 1)
		end)
	end
	local CombatUtilSupport
	pcall(function()
		CombatUtilSupport = require(RS.Modules.CombatUtil)
	end)
	getgenv().ShootAllGun = function(part, gun)
		if not part then
			return false
		end
		local char = lp.Character
		if not char then
			return false
		end
		if not gun then
			for _, v in ipairs(char:GetChildren()) do
				if v:IsA("Tool") and v.ToolTip == "Gun" then
					gun = v
					break
				end
			end
		end
		if not gun or gun.Parent ~= char then
			return false
		end
		if CombatUtilSupport then
			local ok, reloading = pcall(function()
				return CombatUtilSupport:IsGunReloading(gun)
			end)
			if ok and reloading then
				return true
			end
		end
		if gun.Name == "Skull Guitar" then
			local re = gun:FindFirstChild("RemoteEvent")
			if re then
				pcall(function()
					re:FireServer("TAP", part.Position)
				end)
			end
			FireHumanoidTap(part.Position)
			return true
		end
		local ev = findNetRemote("RE/ShootGunEvent")
		if ev then
			pcall(function()
				ev:FireServer(part.Position, { part })
			end)
		end
		return true
	end
end
getgenv().FireHumanoidTap = function(pos)
	pcall(function()
		local lpl = game:GetService("Players").LocalPlayer
		local chars = workspace:FindFirstChild("Characters")
		local ch = (chars and chars:FindFirstChild(lpl.Name)) or lpl.Character
		local hum = ch and ch:FindFirstChild("Humanoid")
		local obj = hum and hum:GetChildren()[19]
		if not obj then
			return
		end
		if obj:IsA("RemoteEvent") then
			obj:FireServer("TAP", pos)
		elseif obj:IsA("RemoteFunction") then
			obj:InvokeServer("TAP", pos)
		end
	end)
end
function ShootM1(E)
	spawn(function()
		local gunName = NameWeapon("Gun")
		local char = t.Character
		local gun = gunName and char and char:FindFirstChild(gunName)
		local hrp = E and E:FindFirstChild("HumanoidRootPart")
		if not gun or not hrp then
			return
		end
		local okCU, CombatUtil = pcall(function()
			return require(game:GetService("ReplicatedStorage").Modules.CombatUtil)
		end)
		if not okCU or not CombatUtil or CombatUtil:IsGunReloading(gun) then
			return
		end
		local function gunCooldown()
			local cd = gun:FindFirstChild("Cooldown")
			return cd and cd.Value or 0.3
		end
		if gunName ~= "Skull Guitar" then
			pcall(function()
				local l = getupvalues(require(game:GetService("ReplicatedStorage").Controllers.CombatController).Attack)[9]
				if type(l) ~= "function" then
					return
				end
				local Q, d, I, _, o, V, N =
					debug.getupvalue(l, 15),
					debug.getupvalue(l, 13),
					debug.getupvalue(l, 16),
					debug.getupvalue(l, 17),
					debug.getupvalue(l, 14),
					debug.getupvalue(l, 12),
					debug.getupvalue(l, 18)
				if
					type(Q) ~= "number"
					or type(d) ~= "number"
					or type(I) ~= "number"
					or type(_) ~= "number"
					or type(o) ~= "number"
					or type(V) ~= "number"
					or type(N) ~= "number"
				then
					return
				end
				local y = V * d
				local P = ((o * d + V * Q) % I * I + y) % _
				o = math.floor(P / I)
				V = P - o * I
				N = N + 1
				debug.setupvalue(l, 15, Q)
				debug.setupvalue(l, 13, d)
				debug.setupvalue(l, 16, I)
				debug.setupvalue(l, 17, _)
				debug.setupvalue(l, 14, o)
				debug.setupvalue(l, 12, V)
				debug.setupvalue(l, 18, N)
				game.ReplicatedStorage.Remotes.Validator2:FireServer(math.floor(P / _ * 16777215), N)
			end)
			if gunName == "Cannon" then
				game:GetService("ReplicatedStorage").Modules.Net
					:FindFirstChild("RE/ShootGunEvent")
					:FireServer(unpack({ [1] = E }))
			else
				local args = { [1] = hrp.Position, [2] = { [1] = hrp } }
				game:GetService("ReplicatedStorage").Modules.Net
					:FindFirstChild("RE/ShootGunEvent")
					:FireServer(unpack(args))
			end
			task.wait(gunCooldown())
		else
			local re = gun:FindFirstChild("RemoteEvent")
			if re then
				re:FireServer("TAP", hrp.Position)
			end
			FireHumanoidTap(hrp.Position)
			task.wait(gunCooldown())
		end
	end)
end
getgenv().SpamGunSkullGuitar = function(E)
	local l, Q = require(m.CombatUtil), t.Character
	local m = Q and (Q:FindFirstChild("Skull Guitar"))
	if not m or (l:IsGunReloading(m)) then
		return
	end
	m.RemoteEvent:FireServer("TAP", E.Position)
	FireHumanoidTap(E.Position)
end
local function m(E, l)
	local Q, d, I, _, o, V, N =
		require(game:GetService("ReplicatedStorage").Modules.CombatUtil),
		getgenv().getBladeHits,
		E.Character,
		{ E.Character.HumanoidRootPart },
		1 / 0
	for y, P in d(I, _, l, true) do
		y = Q:GetRigOfHitPart(P)
		if y and (Q:IsVulnerable(y)) then
			local l = (E.Character.HumanoidRootPart.Position - P.Position).Magnitude
			if l < o then
				o, V, N = l, y, P
			end
		end
	end
	if V and N then
		return { V, N }
	end
	return nil
end
end

-- ============================ FRUIT ATTACK + AURA FRUIT (logic mới, thay bản cũ của core) ============================
-- Dùng LeftClickRemote:FireServer(hướng, COMBO), xoay vòng qua từng mob trong RANGE mỗi lần bắn.
do
	local RANGE = 60
	local DELAY = 0.1
	local COMBO = 1
	local index = 0
	local lastFire = 0
	local plr = game.Players.LocalPlayer

	local function findRemote(container)
		if not container then
			return
		end
		for _, tool in ipairs(container:GetChildren()) do
			if tool:IsA("Tool") then
				local remote = tool:FindFirstChild("LeftClickRemote")
				if remote and remote:IsA("RemoteEvent") then
					return remote
				end
			end
		end
	end

	local function getRemote()
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			return
		end
		local remote = findRemote(char) or findRemote(plr:FindFirstChildOfClass("Backpack"))
		return remote, char:FindFirstChild("HumanoidRootPart")
	end

	-- trả về true nếu đã bắn (hoặc vừa bắn trong DELAY giây)
	function KD.FruitAttack()
		if tick() - lastFire < DELAY then
			return true
		end
		local remote, root = getRemote()
		local enemies = workspace:FindFirstChild("Enemies")
		if not (remote and root and enemies) then
			return false
		end
		local directions = {}
		for _, mob in ipairs(enemies:GetChildren()) do
			local hum = mob:FindFirstChildOfClass("Humanoid")
			local hrp = mob:FindFirstChild("HumanoidRootPart")
			if hum and hrp and hum.Health > 0 then
				local offset = hrp.Position - root.Position
				if offset.Magnitude > 0 and offset.Magnitude <= RANGE then
					table.insert(directions, offset.Unit)
				end
			end
		end
		if #directions == 0 then
			return false
		end
		index = index % #directions + 1
		lastFire = tick()
		remote:FireServer(directions[index], COMBO)
		return true
	end

	-- weapon = Blox Fruit: ClickM1Dungeon gọi UseFruitM1 -> dùng logic mới
	getgenv().UseFruitM1 = function()
		return KD.FruitAttack()
	end
	getgenv().UseFruitM1Boat = getgenv().UseFruitM1

	-- Aura Fruit (toggle ở tab Setting): bắn fruit liên tục vào mob trong RANGE khi đang farm dungeon
	task.spawn(function()
		while task.wait(DELAY) do
			if Settings["Aura T-rex"] and Settings["KD Auto Farm"] and KD.InDungeon then
				pcall(KD.FruitAttack)
			end
		end
	end)
end

-- ===== FFCMatch / TurnOnV4 nguyên văn từ haki.lua =====
-- ----- core.lua:8952-8959 -----
function FFCMatch(m, I)
	for _, _ in pairs(m:GetChildren()) do
		if string.match(_.Name, I) then
			return _
		end
	end
	return nil
end
-- ----- core.lua:8993-9003 -----
function TurnOnV4()
	local m = t.Character
	local I, _ = m and (m:FindFirstChild("RaceEnergy")), m and (m:FindFirstChild("RaceTransformed"))
	if not I or I.Value < 1 or not _ or _.Value then
		return
	end
	_ = t.Backpack:FindFirstChild("Awakening") or (m:FindFirstChild("Awakening"))
	if _ then
		_.RemoteFunction:InvokeServer(true)
	end
end
-- ============================ SECTION: HAKI + TỘC ============================
-- FFCMatch và TurnOnV4 là bản nguyên văn từ core (haki.lua). Phần còn lại viết lại.
do
	local RS = game:GetService("ReplicatedStorage")
	local CommE = RS:WaitForChild("Remotes"):WaitForChild("CommE")

	local function IsFarmingMob()
		return tick() - KD.FarmAt < 1.5
	end
	KD.IsFarmingMob = IsFarmingMob

	-- Buso: bật khi đang farm mob (gọi từ vòng đánh)
	local lastBuso = 0
	function KD.EnsureBuso()
		if tick() - lastBuso < 3 then
			return
		end
		local c = t.Character
		if not c then
			return
		end
		if FFCMatch(c, "_BusoLayer1") or c:FindFirstChild("HasBuso") then
			return
		end
		lastBuso = tick()
		pcall(function()
			CommF:InvokeServer("Buso")
		end)
	end

	-- V4: tự bật khi đầy năng lượng (TurnOnV4 gốc), chỉ chạy trong dungeon
	task.spawn(function()
		while task.wait(1) do
			if KD.InDungeon and Settings["KD Auto Farm"] and Settings["KD V4"] then
				pcall(TurnOnV4)
			end
		end
	end)

	-- V3 (ActivateAbility) theo tộc
	local function GetRace()
		local ok, race = pcall(function()
			return t.Data.Race.Value
		end)
		return ok and race or nil
	end
	KD.GetRace = GetRace
	local function HealthRatio()
		local c = t.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if not h or h.MaxHealth <= 0 then
			return 1
		end
		return h.Health / h.MaxHealth
	end
	local function ShouldActivateV3()
		local race = GetRace()
		if race == "Mink" then -- thỏ: luôn bật
			return true
		elseif race == "Fishman" or race == "Skypiea" then -- cá, thiên thần: máu < 50%
			return HealthRatio() < 0.5
		end
		-- người máy, quỷ, rồng, người (và tộc khác): khi đang farm mob
		return IsFarmingMob()
	end
	task.spawn(function()
		while task.wait(1) do
			pcall(function()
				local c = t.Character
				local h = c and c:FindFirstChildOfClass("Humanoid")
				if not h or h.Health <= 0 then
					return
				end
				if Settings["KD Auto Farm"] and Settings["KD V3"] and ShouldActivateV3() then
					CommE:FireServer("ActivateAbility")
					task.wait(2)
				end
			end)
		end
	end)

	-- Tộc thỏ (Mink) đang bật V4 và đang farm mob: spam Q (lướt) để ra lốc xoáy
	local VIM = game:GetService("VirtualInputManager")
	task.spawn(function()
		while task.wait(0.25) do
			pcall(function()
				if GetRace() ~= "Mink" then
					return
				end
				local c = t.Character
				local h = c and c:FindFirstChildOfClass("Humanoid")
				local rt = c and c:FindFirstChild("RaceTransformed")
				if not h or h.Health <= 0 or not rt or rt.Value ~= true then
					return
				end
				if not (Settings["KD Auto Farm"] and Settings["KD V4"]) or not IsFarmingMob() then -- không có mob thì không lướt
					return
				end
				VIM:SendKeyEvent(true, "Q", false, game)
				VIM:SendKeyEvent(false, "Q", false, game)
			end)
		end
	end)
end

-- ============================ SECTION: DUNGEON ============================
do
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
do
	local waited = 0
	while not (RS:FindFirstChild("DungeonShared") and RS:FindFirstChild("DungeonReplicationObjects")) do
		task.wait(1)
		waited = waited + 1
		if waited == 15 then
			warn("[KaitunDungeon] chưa thấy DungeonShared, hãy chắc chắn acc đang ở Sea 3")
		end
	end
end
-- ===== hàm dungeon nguyên văn từ dungeon.lua =====
-- ----- core.lua:19911-19996 -----
function GetInfoDungeon(b)
	local E = game.ReplicatedStorage:WaitForChild("DungeonReplicationObjects"):FindFirstChild(b, true)
	if E then
		return E
	end
end
function GetCurrentFloor()
	local b = t:GetAttribute("ExplorerGUID")
	local E = b and (GetInfoDungeon(b))
	if E then
		return E:GetAttribute("FloorId")
	end
end
function GetHightFloor()
	local b = t:GetAttribute("ExplorerGUID")
	local E = b and (GetInfoDungeon(b))
	if E then
		return E.Parent.Parent:GetAttribute("CurrentExploredLevel")
	end
end
function IsPointInsideModel(b, E)
	if not b or not b:IsA("Model") then
		return false
	end
	local l, y = b:GetBoundingBox()
	local b, P = l:PointToObjectSpace(E), y * 0.5
	return math.abs(b.X) <= P.X and math.abs(b.Y) <= P.Y and math.abs(b.Z) <= P.Z
end
function DetectMobDungeon()
	local b = t.Character
	local E = b and (b:FindFirstChild("HumanoidRootPart"))
	if not E then
		return nil
	end
	b = GetHightFloor()
	if not b then
		return nil
	end
	local l = workspace.Map.Dungeon:FindFirstChild(tostring(b))
	if not l then
		return nil
	end
	local y, P = 1 / 0
	for Y, H in ipairs(workspace.Enemies:GetChildren()) do
		if IsMobAlive(H) and H.Name ~= "Blank Buddy" then
			Y = H:FindFirstChild("HumanoidRootPart")
			H:FindFirstChildOfClass("Humanoid")
			if IsPointInsideModel(l, Y.Position) then
				b = (Y.Position - E.Position).Magnitude
				if b < y then
					y, P = b, H
				end
			end
		end
	end
	return P
end
function DetectPropHitboxPlaceholder()
	local b = t.Character
	local E = b and (b:FindFirstChild("HumanoidRootPart"))
	if not E then
		return nil
	end
	b = GetHightFloor()
	if not b then
		return nil
	end
	local l = workspace.Map.Dungeon:FindFirstChild(tostring(b))
	if not l then
		return nil
	end
	local y, P = 1 / 0
	for Y, H in ipairs(workspace.Enemies:GetChildren()) do
		if IsMobAlive(H) and H.Name == "PropHitboxPlaceholder" then
			b = H:FindFirstChild("HumanoidRootPart")
			H:FindFirstChildOfClass("Humanoid")
			if IsPointInsideModel(l, b.Position) then
				Y = (b.Position - E.Position).Magnitude
				if Y < y then
					y, P = Y, H
				end
			end
		end
	end
	return P
end
-- ----- core.lua:19997-20006 -----
ExplorerBuffs = require(game:GetService("ReplicatedStorage").DungeonShared.ExplorerBuffs)
function stripFont(b)
	return (b:gsub("<.->", ""))
end
DisplayNameToKey = {}
for b, E in pairs(ExplorerBuffs.ExplorerBuffs) do
	if E.DisplayName then
		DisplayNameToKey[stripFont(E.DisplayName)] = b
	end
end
-- ----- core.lua:20064-20132 -----
local function ClickCardButton(btn)
	if not btn or not btn.Parent or not btn:IsA("GuiButton") then
		return false
	end
	local size = btn.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return false
	end
	-- Chon bang GuiService.SelectedObject + phim Return (nhu chon phe):
	-- khong phu thuoc toa do chuot nen UI/vat chan o tren van pick duoc
	local gs = game:GetService("GuiService")
	local vim = game:GetService("VirtualInputManager")
	local ok = pcall(function()
		btn.Selectable = true
		gs.SelectedObject = btn
		task.wait(0.05)
		vim:SendKeyEvent(true, "Return", false, btn)
		task.wait(0.03)
		vim:SendKeyEvent(false, "Return", false, btn)
		task.wait(0.1)
	end)
	-- bo khung chon mau xanh
	pcall(function()
		if gs.SelectedObject == btn then
			gs.SelectedObject = nil
		end
	end)
	return ok
end
function GetDungeonCards()
	local cards, seen = {}, {}
	local pg = t:FindFirstChild("PlayerGui")
	if not pg then
		return cards
	end
	for _, lbl in ipairs(pg:GetDescendants()) do
		if lbl.Name == "DisplayName" and lbl:IsA("TextLabel") and lbl.Visible and lbl.Text ~= "" then
			local key = DisplayNameToKey[stripFont(lbl.Text)]
			if key then
				local node, btn = lbl.Parent, nil
				for _ = 1, 8 do
					if not node or node == pg then
						break
					end
					if node:FindFirstChild("BuffDescription", true) then
						local count = 0
						for _, d in ipairs(node:GetDescendants()) do
							if d.Name == "DisplayName" and d:IsA("TextLabel") then
								count = count + 1
							end
						end
						if count == 1 then
							btn = node:IsA("GuiButton") and node or node:FindFirstChildWhichIsA("GuiButton", true)
							if btn then
								break
							end
						end
					end
					node = node.Parent
				end
				if btn and not seen[btn] then
					seen[btn] = true
					cards[#cards + 1] = { key = key, btn = btn }
				end
			end
		end
	end
	return cards
end

	-- ===== phần viết lại cho kaitun =====
	local function GetOwner()
		local o = Settings["KD Owner"]
		return (type(o) == "string" and o ~= "") and o or nil
	end
	local function GetRole()
		local o = GetOwner()
		if not o then
			return nil
		end
		return (o == t.Name) and "owner" or "join"
	end
	local function GetJoins()
		local out, o = {}, GetOwner()
		for _, n in ipairs(Settings["KD Joins"] or {}) do
			if n ~= o and n ~= t.Name and #out < 3 then
				out[#out + 1] = n
			end
		end
		return out
	end
	local function TotalPlayers()
		return 1 + #GetJoins()
	end

	-- Y farm: melee/kiếm = +30 (thiên thần bật V4 = +10); fruit hoặc bật aura fruit = như cũ (FruitFarmY = 15)
	local function KFarmY()
		if Settings["Select Weapon"] == "Blox Fruit" or Settings["Aura T-rex"] then
			return FruitFarmY()
		end
		-- tộc thiên thần đang bật V4: hạ xuống 10
		local ok, v4 = pcall(function()
			local c = t.Character
			local rt = c and c:FindFirstChild("RaceTransformed")
			return KD.GetRace() == "Skypiea" and rt ~= nil and rt.Value == true
		end)
		if ok and v4 then
			return 10
		end
		return 30
	end

	-- Thứ tự ưu tiên card: acc tự chọn (KD Cards) hoặc mặc định theo weapon / aura
	local function KCardPriority()
		return KD.CardOrder()
	end

	-- Click card: (1) bắn thẳng signal của nút, (2) click chuột ảo vào giữa nút, (3) ClickCardButton gốc
	-- (GuiService + phím Return). Trả về true nếu có ít nhất 1 cách chạy không lỗi, kèm số signal đã bắn.
	local function KClickCard(btn)
		local nsig = 0
		pcall(function()
			if not btn or not btn.Parent then
				return
			end
			local sigs = { btn.Activated, btn.MouseButton1Click, btn.MouseButton1Down, btn.MouseButton1Up }
			if typeof(getconnections) == "function" then
				for _, sig in ipairs(sigs) do
					for _, c in ipairs(getconnections(sig)) do
						if pcall(function() c:Fire() end) then
							nsig = nsig + 1
						end
					end
				end
			end
			if nsig == 0 and typeof(firesignal) == "function" then
				for _, sig in ipairs(sigs) do
					if pcall(firesignal, sig) then
						nsig = nsig + 1
					end
				end
			end
		end)
		local mouseOk = pcall(function()
			local vim = game:GetService("VirtualInputManager")
			local inset = game:GetService("GuiService"):GetGuiInset()
			local pos, size = btn.AbsolutePosition, btn.AbsoluteSize
			local x, y = pos.X + size.X / 2, pos.Y + size.Y / 2 + inset.Y
			vim:SendMouseButtonEvent(x, y, 0, true, game, 0)
			task.wait(0.05)
			vim:SendMouseButtonEvent(x, y, 0, false, game, 0)
		end)
		local keyOk = ClickCardButton(btn)
		print(("[KD-Card] click: signal=%d mouse=%s key=%s"):format(nsig, tostring(mouseOk), tostring(keyOk)))
		return nsig > 0 or mouseOk or keyOk
	end

	-- AutoPickDungeonCard: giống core nhưng rank theo key thay vì tên hiển thị
	function AutoPickDungeonCard()
		local rank = {}
		for i, key in ipairs(KCardPriority()) do
			if not rank[key] then
				rank[key] = i
			end
		end
		local cards = GetDungeonCards()
		if #cards == 0 then
			return false
		end
		local best, bestRank = nil, math.huge
		for _, c in ipairs(cards) do
			local r = rank[c.key]
			if r and r < bestRank then
				best, bestRank = c, r
			end
		end
		if best then
			print("AUTO PICK (PRIORITY INDEX):", bestRank, best.key)
		else
			best = cards[math.random(1, #cards)]
			print("AUTO PICK (RANDOM):", best.key)
		end
		return KClickCard(best.btn)
	end

	local function InDungeon()
		if not RS:FindFirstChild("DungeonReplicationObjects") then
			return false
		end
		local ok1, cur = pcall(GetCurrentFloor)
		local ok2, high = pcall(GetHightFloor)
		return ok1 and ok2 and cur ~= nil and high ~= nil
	end

	-- ===== trong dungeon: farm =====
	local function HitTarget(E)
		KD.EnsureBuso()
		local w = Settings["Select Weapon"]
		equiptool(NameWeapon(w))
		ClickM1Dungeon(E)
		sizepart(E)
		toTarget(FarmCF(E.HumanoidRootPart, KFarmY()))
		KD.FarmAt = tick()
	end

	local function FarmStep()
		if t.Character.Humanoid.Health <= 0 then
			return
		end
		local E, l = GetCurrentFloor(), GetHightFloor()
		if not E or not l then
			return
		end
		if E ~= l then
			getgenv().AutoDungeonNextFloor = true
			local y = l - 1
			local P = workspace.Map.Dungeon:FindFirstChild(tostring(y))
			if
				P
				and (P:FindFirstChild("ExitTeleporter"))
				and (P.ExitTeleporter:FindFirstChild("Root"))
				and (P.ExitTeleporter.Root:FindFirstChild("TouchInterest"))
			then
				if t:DistanceFromCharacter(P.ExitTeleporter.Root.Position) > 15 then
					task.wait(1)
					toTarget(P.ExitTeleporter.Root.CFrame * CFrame.new(0, 5, 0))
				else
					task.wait(3)
				end
			end
			return
		end
		if getgenv().AutoDungeonNextFloor then
			TweenManager.CancelCurrent()
			getgenv().AutoDungeonNextFloor = false
		end
		l, E = DetectMobDungeon(), DetectPropHitboxPlaceholder()
		if not l or not IsMobAlive(l) then
			return
		end
		if E then
			repeat
				task.wait()
				if not Settings["Auto Attack Dungeon"] then
					break
				end
				if not IsMobAlive(E) then
					break
				end
				if not GetCurrentFloor() or GetCurrentFloor() ~= GetHightFloor() then
					break
				end
				HitTarget(E)
			until t.Character.Humanoid.Health <= 0
		else
			repeat
				task.wait()
				if not Settings["Auto Attack Dungeon"] then
					break
				end
				if not IsMobAlive(l) then
					break
				end
				if not GetCurrentFloor() or GetCurrentFloor() ~= GetHightFloor() then
					break
				end
				HitTarget(l)
			until t.Character.Humanoid.Health <= 0 or (DetectPropHitboxPlaceholder())
		end
	end

	-- ===== ngoài sảnh: owner / join =====
	local function GetPads()
		local map = workspace:FindFirstChild("Map")
		local hub = map and map:FindFirstChild("Simulation Hub")
		local pads = hub and hub:FindFirstChild("Pads")
		return pads and pads:GetChildren() or {}
	end
	local function PadCF(pad)
		local pp = pad.PrimaryPart or pad:FindFirstChildWhichIsA("BasePart", true)
		return pp and (pp.CFrame * CFrame.new(0, 5, 0)) or nil
	end
	local function PadByInitiator(userId)
		for _, pad in ipairs(GetPads()) do
			if pad:GetAttribute("Initiator") == userId then
				return pad
			end
		end
	end
	local function EmptyPad()
		for _, pad in ipairs(GetPads()) do
			if pad:GetAttribute("NumPlayersOnPad") == 0 then
				return pad
			end
		end
	end
	local function MissingJoin()
		for _, n in ipairs(GetJoins()) do
			if not Players:FindFirstChild(n) then
				return n
			end
		end
	end
	local function DistTo(cf)
		local c = t.Character
		local hrp = c and c:FindFirstChild("HumanoidRootPart")
		return hrp and (hrp.Position - cf.Position).Magnitude or math.huge
	end

	local function OwnerLobbyStep()
		local missing = MissingJoin()
		local myPad = PadByInitiator(t.UserId)
		if missing and not myPad then
			KDStatus("Owner: đợi acc join vào server (" .. missing .. ")")
			return
		end
		if not myPad then
			local pad = EmptyPad()
			if not pad then
				KDStatus("Owner: chưa thấy pad trống (0/4) trong Simulation Hub")
				return
			end
			local cf = PadCF(pad)
			if cf then
				KDStatus("Owner: bay tới pad trống " .. pad.Name)
				toTarget(cf)
			end
			return
		end
		-- đã đứng trên pad của mình
		local cf = PadCF(myPad)
		if cf and DistTo(cf) > 12 then
			toTarget(cf)
			return
		end
		if myPad:GetAttribute("Difficulty") ~= Settings["KD Difficulty"] then
			local ev = myPad:FindFirstChild("DungeonSettingsChanged")
			if ev then
				ev:FireServer("Difficulty", Settings["KD Difficulty"])
			end
		end
		local n = myPad:GetAttribute("NumPlayersOnPad") or 0
		if missing then
			KDStatus("Owner: đang trên pad, đợi acc join vào server (" .. missing .. ")")
			return
		end
		if n >= TotalPlayers() then
			KDStatus("Owner: đủ " .. n .. "/" .. TotalPlayers() .. ", bắt đầu dungeon độ khó " .. Settings["KD Difficulty"])
			local ev = myPad:FindFirstChild("DungeonSettingsChanged")
			if ev then
				ev:FireServer("Start")
			end
			task.wait(2)
		else
			KDStatus("Owner: đợi acc join lên pad (" .. n .. "/" .. TotalPlayers() .. ")")
		end
	end

	local WAIT_CF = CFrame.new(-363, 256, -342) -- chỗ đứng chờ khi owner chưa lên pad
	local function GoWait(why)
		if DistTo(WAIT_CF) > 8 then
			KDStatus("Join: " .. why .. ", bay tới điểm chờ")
			toTarget(WAIT_CF)
		else
			KDStatus("Join: " .. why .. ", đứng chờ ở điểm chờ")
		end
	end

	local function JoinLobbyStep()
		local ownerName = GetOwner()
		local owner = ownerName and Players:FindFirstChild(ownerName)
		if not owner then
			GoWait("đợi owner (" .. tostring(ownerName) .. ") vào server")
			return
		end
		local pad = PadByInitiator(owner.UserId)
		if not pad then
			GoWait("owner chưa đứng lên pad")
			return
		end
		local cf = PadCF(pad)
		if cf and DistTo(cf) > 8 then
			KDStatus("Join: bay tới pad của owner " .. pad.Name)
			toTarget(cf)
		else
			KDStatus("Join: đã ở trên pad, đợi owner bấm Start")
		end
	end

	-- ===== vòng chạy =====
	task.spawn(function() -- cập nhật trạng thái dungeon
		while task.wait(0.5) do
			local was = KD.InDungeon
			KD.InDungeon = InDungeon()
			Settings["Auto Attack Dungeon"] = KD.InDungeon and Settings["KD Auto Farm"] == true
			if KD.InDungeon and not was then
				KDStatus("Đã vào dungeon, bắt đầu farm")
			elseif was and not KD.InDungeon then
				KDStatus("Đã ra khỏi dungeon, quay lại sảnh")
			end
		end
	end)
	task.spawn(function() -- farm
		while task.wait() do
			if KD.InDungeon and Settings["KD Auto Farm"] then
				local ok, err = pcall(FarmStep)
				if not ok then
					warn("[KaitunDungeon] lỗi farm:", err)
				end
			end
		end
	end)
	task.spawn(function() -- pick card
		while task.wait(0.3) do
			if KD.InDungeon and Settings["KD Auto Farm"] then
				local okc, cards = pcall(GetDungeonCards)
				if okc and #cards > 0 then
					if tick() - (KD.LastCardLog or 0) > 5 then
						KD.LastCardLog = tick()
						local names = {}
						for _, c in ipairs(cards) do
							names[#names + 1] = c.key
						end
						print("[KD-Card] " .. t.Name .. " thấy " .. #cards .. " card: " .. table.concat(names, ", "))
					end
				elseif tick() - (KD.LastNoCardLog or 0) > 20 then
					KD.LastNoCardLog = tick()
					print("[KD-Card] " .. t.Name .. " đang trong dungeon, chưa thấy card nào")
				end
				local ok, res = pcall(AutoPickDungeonCard)
				if not ok then
					warn("[KaitunDungeon] lỗi pick card:", res)
				elseif res then
					task.wait(1.5)
				end
			end
		end
	end)
	task.spawn(function() -- sảnh
		while task.wait(0.5) do
			local role = GetRole()
			if Settings["KD Auto Farm"] and not KD.InDungeon and role then
				local ok, err = pcall(role == "owner" and OwnerLobbyStep or JoinLobbyStep)
				if not ok then
					warn("[KaitunDungeon] lỗi sảnh:", err)
				end
			end
		end
	end)

	task.spawn(function() -- cứ 1s bắn remote ReturnToHub 1 lần (luôn bật)
		local ev = RS:WaitForChild("DungeonShared"):WaitForChild("ReturnToHub")
		while task.wait(1) do
			pcall(function()
				ev:FireServer()
			end)
		end
	end)

	print("[KaitunDungeon] sẵn sàng — chỉnh Owner / Join / Weapon trong UI rồi bật Auto Farm")
end
