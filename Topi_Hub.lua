TopiLightAt = 0
function TopiLightTap(pos, range)
	local character = game:GetService("Players").LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = character and character:FindFirstChild("Light-Light")
	local remote = tool and tool:FindFirstChild("") or humanoid and humanoid:FindFirstChild("")
	if not (root and remote and (remote:IsA("RemoteFunction") or remote:IsA("RemoteEvent"))) then
		return false
	end
	if not pos then
		local best = range or 60
		local enemies = workspace:FindFirstChild("Enemies")
		for _, mob in ipairs(enemies and enemies:GetChildren() or {}) do
			local hum = mob:FindFirstChildOfClass("Humanoid")
			local hrp = mob:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and hrp then
				local d = (hrp.Position - root.Position).Magnitude
				if d <= best then
					best, pos = d, hrp.Position
				end
			end
		end
		if not pos then
			return false
		end
	end
	if tick() - TopiLightAt < 0.04 then
		return true
	end
	local combo = 2
	TopiLightAt = tick()
	local offset = pos - root.Position
	local direction = offset.Magnitude > 0.1 and offset.Unit or Vector3.new(0, -1, 0)
	task.spawn(function()
		if remote:IsA("RemoteEvent") then
			pcall(remote.FireServer, remote, "TAP", direction, combo)
		else
			pcall(remote.InvokeServer, remote, "TAP", direction, combo)
		end
	end)
	return true
end
function TopiSkillKey(isDown, key)
	local character = game:GetService("Players").LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local remote = humanoid and humanoid:FindFirstChild("")
	if not Settings["Use skill fast dont hold"] or not (remote and remote:IsA("RemoteFunction")) then
		game:GetService("VirtualInputManager"):SendKeyEvent(isDown, key, false, game)
		return
	end
	if not isDown then
		return
	end
	local tool = character:FindFirstChildOfClass("Tool")
	local aim = tool and tool:FindFirstChild("RemoteEvent")
	local pos = getgenv().AimPos
	if aim and aim:IsA("RemoteEvent") and pos then
		aim:FireServer(pos.Position)
	end
	task.spawn(function()
		pcall(remote.InvokeServer, remote, key, false)
	end)
end
do
	local RunService = game:GetService("RunService")
	local player = game:GetService("Players").LocalPlayer
	local NAME = "TopiHubBoatCamera"
	pcall(function()
		RunService:UnbindFromRenderStep(NAME)
	end)
	RunService:BindToRenderStep(NAME, Enum.RenderPriority.Camera.Value - 1, function()
		local camera = workspace.CurrentCamera
		local subject = camera and camera.CameraSubject
		if not subject or subject.Name ~= "BoatCameraFocus" then
			return
		end
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end)
end
do
	local player = game:GetService("Players").LocalPlayer
	local function watch(character)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid then
			humanoid:GetPropertyChangedSignal("Sit"):Connect(function()
				if not humanoid.Sit then
					return
				end
				task.wait()
				local seat = GetSeatPart(humanoid)
				if not seat or seat.Name ~= "VehicleSeat" then
					return
				end
				pcall(function()
					TweenManager.CancelCurrent()
				end)
				local root = character:FindFirstChild("HumanoidRootPart")
				local float = root and root:FindFirstChild("FloatForce")
				if float then
					float:Destroy()
				end
				getgenv().noclip = false
			end)
		end
	end
	if player.Character then
		task.spawn(watch, player.Character)
	end
	player.CharacterAdded:Connect(watch)
end
function GetSeatPart(hum)
	if not hum then
		return nil
	end
	if hum.SeatPart then
		return hum.SeatPart
	end
	if not hum.Sit then
		return nil
	end
	local root = hum.Parent and hum.Parent:FindFirstChild("HumanoidRootPart")
	local boats = workspace:FindFirstChild("Boats")
	if not root or not boats then
		return nil
	end
	local best, bestDistance = nil, 8
	local welded
	local function check(seat)
		if seat and seat:IsA("BasePart") then
			local weld = seat:FindFirstChild("ServerSeatWeld")
			if weld and weld.Part1 == root then
				welded = seat
			end
			local distance = (seat.Position - root.Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = seat, distance
			end
		end
	end
	for _, boat in ipairs(boats:GetChildren()) do
		check(boat:FindFirstChild("VehicleSeat"))
		for _, child in ipairs(boat:GetChildren()) do
			check(child:FindFirstChild("Seat"))
		end
	end
	return welded or best
end
function IsBoatGunSeat(seat, boat)
	local model = seat and seat.Parent
	return model ~= nil
		and seat.Name == "Seat"
		and model.Name ~= "Harpoon"
		and model.Parent ~= nil
		and (boat == nil and model.Parent.Parent == workspace:FindFirstChild("Boats") or model.Parent == boat)
		and (seat:IsA("Seat") or seat:IsA("VehicleSeat"))
end
function GetBoatGunSeats(boat)
	local seats = {}
	if boat then
		for _, child in ipairs(boat:GetChildren()) do
			local seat = child:FindFirstChild("Seat")
			if seat and IsBoatGunSeat(seat, boat) then
				seats[#seats + 1] = seat
			end
		end
	end
	return seats
end
function IsSeatTaken(seat)
	local myChar = game:GetService("Players").LocalPlayer.Character
	local occupant = seat.Occupant
	if occupant and occupant.Parent ~= myChar then
		return true
	end
	for _, v in ipairs(seat:GetChildren()) do
		if v.Name == "SeatWeld" or v.Name == "ServerSeatWeld" then
			if not (v:IsA("JointInstance") or v:IsA("WeldConstraint")) then
				return true
			end
			if v.Part1 and not (myChar and v.Part1:IsDescendantOf(myChar)) then
				return true
			end
		end
	end
	return false
end
-- acc khac (UserId nho hon) dang treo tren ghe nay thi nhuong, de cac acc khong tranh 1 ghe
function SeatClaimedByOther(seat)
	local Players = game:GetService("Players")
	local me = Players.LocalPlayer
	local above = seat.Position + Vector3.new(0, 5, 0)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= me and plr.UserId < me.UserId then
			local ch = plr.Character
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			local root = ch and ch:FindFirstChild("HumanoidRootPart")
			if hum and root and not hum.Sit and (root.Position - above).Magnitude < 4 then
				return true
			end
		end
	end
	return false
end
function GetFreeBoatGunSeat(boat)
	local free = {}
	for _, seat in ipairs(GetBoatGunSeats(boat)) do
		if not IsSeatTaken(seat) then
			free[#free + 1] = seat
		end
	end
	local picked = getgenv().__GunSeatPick
	if picked and table.find(free, picked) and not SeatClaimedByOther(picked) then
		return picked
	end
	picked = free[1]
	for _, seat in ipairs(free) do
		if not SeatClaimedByOther(seat) then
			picked = seat
			break
		end
	end
	getgenv().__GunSeatPick = picked
	return picked
end
-- Tween toi diem tren ghe 5 stud roi goi remote ngoi
function SitBoatSeat(seat)
	local char = game:GetService("Players").LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not seat or not seat.Parent or not hum or hum.Health <= 0 or not root then
		return false
	end
	if hum.Sit then
		return true
	end
	local above = CFrame.new(seat.Position + Vector3.new(0, 5, 0)) * (seat.CFrame - seat.CFrame.Position)
	if (root.Position - above.Position).Magnitude > 10 then
		toTarget(above)
		return false
	end
	if tick() - (getgenv().__LastSeatFire or 0) < 0.5 then
		return false
	end
	getgenv().__LastSeatFire = tick()
	TweenManager.CancelCurrent()
	root.CFrame = above
	root.AssemblyLinearVelocity = Vector3.zero
	game:GetService("ReplicatedStorage").Modules.Net["RE/ServerSeat"]:FireServer("Sit", seat)
	local t0 = tick()
	while not hum.Sit and tick() - t0 < 0.5 do
		task.wait()
	end
	return hum.Sit
end
do
	local g = getgenv()
	if type(g.__BF_Shutdown) == "function" then
		pcall(g.__BF_Shutdown)
	end
	local realEnv = (getfenv and getfenv(1)) or _G
	local realTask = task
	local rt = { alive = true, ui = {}, conns = {}, threads = setmetatable({}, { __mode = "k" }), main = coroutine.running() }
	g.__BF_RT = rt
	function rt.track(c)
		if c then
			rt.conns[#rt.conns + 1] = c
		end
		return c
	end
	g.__BF_Track = rt.track
	local STALE = {
		"BananaCatMainLoop", "__DSAuraRunning", "__SeaEventDSAuraRunning", "__KillAuraRaidRunning",
		"LoadScript", "LoadScriptJob", "LoadScriptAt", "__BF_LOADED", "__BF_RESULT", "TopiHub", "QuestTrainer",
		"QuestHunterDragon", "QuestDraco", "KilledTerroshark", "DesIdk", "DesIdk2", "DaBringMob", "KillMobRaid",
		"GoCollectChest", "PathSeaBeast", "PathTerrorshark", "PathSpinBoat", "AimPos", "noclip",
		"BuddhaRemoteHold", "Sky3Climbing", "FarmingTabActive", "DodgeSkillMobActive", "DodgeAnchor", "DodgeCakePrinceMob", "DodgeTero", "DodgeTeroDown",
		"RepairShipHoldUntil", "ReadyToDodge", "Doding", "__BF_TELEPORTING",
	}
	local function destroyGuis()
		local names = { TopiHubStatusUI = true, BananaCatStatusUI = true, TopiDiscordCard = true, SB_UI = true, ScreenGuiFly = true, SCGUI = true }
		local parents = {}
		pcall(function() parents[#parents + 1] = game:GetService("CoreGui") end)
		pcall(function() parents[#parents + 1] = game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui") end)
		pcall(function() if gethui then parents[#parents + 1] = gethui() end end)
		for _, p in ipairs(parents) do
			pcall(function()
				for _, c in ipairs(p:GetChildren()) do
					if names[c.Name] then
						c:Destroy()
					end
				end
			end)
		end
	end
	local function shutdown()
		if not rt.alive then
			return
		end
		rt.alive = false
		if g.__BF_Shutdown == shutdown then
			g.__BF_Shutdown = nil
		end
		if g.__BF_RT == rt then
			g.__BF_RT = nil
		end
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
		pcall(function() g.TweenManager.CancelTweenOnly() end)
		for _, c in ipairs(rt.conns) do
			pcall(function() c:Disconnect() end)
		end
		rt.conns = {}
		for _, k in ipairs({ "__BF_MainConn", "__NOCLIP_STEPPED" }) do
			pcall(function()
				if g[k] then
					g[k]:Disconnect()
				end
				g[k] = nil
			end)
		end
		for _, k in ipairs(STALE) do
			g[k] = nil
			pcall(function() realEnv[k] = nil end)
		end
		pcall(function()
			local lp = game:GetService("Players").LocalPlayer
			local char = lp.Character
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
			local ww = workspace:FindFirstChild("WaterWalk")
			if ww then ww:Destroy() end
		end)
		pcall(function() game:GetService("RunService"):Set3dRenderingEnabled(true) end)
		pcall(function() if cleardrawcache then cleardrawcache() end end)
		pcall(function()
			local L = rt.ui.Library
			if L then
				if type(L.Unload) == "function" then
					L:Unload()
				elseif type(L.Destroy) == "function" then
					L:Destroy()
				end
			end
		end)
		pcall(function() if rt.ui.Gui then rt.ui.Gui:Destroy() end end)
		destroyGuis()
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
	rt.shutdown = shutdown
	g.__BF_Shutdown = shutdown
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
		warn("[BF] executor khong co setfenv: logic cu co the khong dung het khi xoa UI")
	end
end
repeat
	wait()
until game:IsLoaded() and game.Players.LocalPlayer
LPH_ATTRIBUTES = LPH_ATTRIBUTES or function(...)
	return ...
end
VM = VM or function(...)
	return ...
end
function ElevateIdentity()
	pcall(function()
		local f = setthreadidentity or setidentity or set_thread_identity or (syn and syn.set_thread_identity) or setthreadcontext
		if f then
			f(8)
		end
	end)
end
ElevateIdentity()
if type(getgenv().limit_type) ~= "function" then
	getgenv().limit_type = function() end
end
getgenv().__BF_TELEPORTING = false
local __streamOrig = {}
pcall(function()
	__streamOrig.min = workspace.StreamingMinRadius
	__streamOrig.target = workspace.StreamingTargetRadius
end)
task.spawn(function()
	local lp = game.Players.LocalPlayer
	repeat
		task.wait(1)
	until lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
	task.wait(15)
	if getgenv().__BF_TELEPORTING then
		return
	end
	pcall(function()
		workspace.StreamingMinRadius = 4000
		workspace.StreamingTargetRadius = 6000
	end)
end)
pcall(function()
	game.Players.LocalPlayer.OnTeleport:Connect(function()
		getgenv().__BF_TELEPORTING = true
		pcall(function()
			if __streamOrig.min then
				workspace.StreamingMinRadius = __streamOrig.min
			end
			if __streamOrig.target then
				workspace.StreamingTargetRadius = __streamOrig.target
			end
		end)
	end)
end)
task.spawn(function()
	local env = getgenv()
	local need = {
		"getconnections", "fireclickdetector", "fireproximityprompt", "firetouchinterest", "newcclosure",
		"getrawmetatable", "getnamecallmethod", "setclipboard", "isfolder", "makefolder", "writefile",
		"readfile", "delfile", "sethiddenproperty", "getupvalues", "getupvalue", "setupvalue",
		"queue_on_teleport", "getnilinstances", "Drawing", "hookmetamethod", "request",
	}
	local miss = {}
	for _, n in ipairs(need) do
		if env[n] == nil then
			table.insert(miss, n)
		end
	end
	if not (env.setthreadidentity or env.setidentity or env.set_thread_identity) then
		table.insert(miss, "setthreadidentity")
	end
	local ok, name = pcall(function()
		return identifyexecutor and identifyexecutor() or "unknown"
	end)
	print("[TopiHubFix] executor:", ok and name or "unknown", "| thieu ham:", #miss > 0 and table.concat(miss, ", ") or "khong")
end)
local function uiStub()
	return setmetatable({}, {
		__index = function()
			return function() end
		end,
		__call = function() end,
	})
end
local function guardUI(obj, label)
	if type(obj) ~= "table" then
		return obj
	end
	return setmetatable({}, {
		__index = function(_, k)
			local v = obj[k]
			if type(v) ~= "function" then
				return v
			end
			return function(...)
				local res = table.pack(pcall(v, ...))
				if not res[1] then
					ElevateIdentity()
					res = table.pack(pcall(v, ...))
				end
				if not res[1] then
					warn(("[TopiHubFix] %s.%s failed: %s"):format(label, tostring(k), tostring(res[2])))
					return uiStub()
				end
				return guardUI(res[2], label .. "." .. tostring(k)), unpack(res, 3, res.n)
			end
		end,
		__newindex = function(_, k, v)
			obj[k] = v
		end,
	})
end
local function readText(inst)
	if not inst then
		return nil
	end
	if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
		return inst.Text ~= "" and inst.Text or nil
	end
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("TextLabel") and d.Text ~= "" then
			return d.Text
		end
	end
	return nil
end
local function getHudQuestWindow(pg)
	local ok, w = pcall(function()
		return pg.HUDRoot.Root.HUD.CoreSafeArea.QuestWindow
	end)
	if not ok or not w then
		return nil
	end
	local on = true
	if w:IsA("GuiObject") then
		on = w.Visible
	elseif w:IsA("ScreenGui") then
		on = w.Enabled
	end
	return on and w or nil
end
function GetQuestTitle()
	local lp = game:GetService("Players").LocalPlayer
	local pg = lp and lp:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local main = pg:FindFirstChild("Main") or pg:FindFirstChild("Main (minimal)")
	local q = main and main:FindFirstChild("Quest")
	if q and q.Visible then
		local c = q:FindFirstChild("Container")
		local qt = c and c:FindFirstChild("QuestTitle")
		local txt = readText(qt and qt:FindFirstChild("Title"))
		if txt then
			return txt
		end
	end
	local tr = pg:FindFirstChild("TrackedQuestFrame")
	if tr then
		local on = (tr:IsA("ScreenGui") and tr.Enabled) or (tr:IsA("GuiObject") and tr.Visible)
		local fr = tr:FindFirstChild("Frame")
		if on and fr and fr.Visible then
			return readText(fr:FindFirstChild("header"))
		end
	end
	local hq = getHudQuestWindow(pg)
	if hq then
		local txt = readText(hq)
		if txt then
			return txt
		end
	end
	return nil
end
local _rawHasQuest = function()
	return GetQuestTitle() ~= nil
end
local _questSeenUntil = 0
function HasQuest()
	if _rawHasQuest() then
		_questSeenUntil = tick() + 1
		return true
	end
	return tick() < _questSeenUntil
end
local function collectText(root)
	local out = {}
	if not root then
		return out
	end
	local function add(i)
		if (i:IsA("TextLabel") or i:IsA("TextButton") or i:IsA("TextBox")) and i.Text ~= "" then
			out[#out + 1] = i.Text
		end
	end
	add(root)
	for _, d in ipairs(root:GetDescendants()) do
		add(d)
	end
	return out
end
function GetQuestText()
	local lp = game:GetService("Players").LocalPlayer
	local pg = lp and lp:FindFirstChild("PlayerGui")
	if not pg then
		return ""
	end
	local parts = {}
	local main = pg:FindFirstChild("Main") or pg:FindFirstChild("Main (minimal)")
	local q = main and main:FindFirstChild("Quest")
	if q and q.Visible then
		for _, t in ipairs(collectText(q)) do
			parts[#parts + 1] = t
		end
	end
	local tr = pg:FindFirstChild("TrackedQuestFrame")
	if tr then
		local on = (tr:IsA("ScreenGui") and tr.Enabled) or (tr:IsA("GuiObject") and tr.Visible)
		if on then
			for _, t in ipairs(collectText(tr)) do
				parts[#parts + 1] = t
			end
		end
	end
	local hq = getHudQuestWindow(pg)
	if hq then
		for _, t in ipairs(collectText(hq)) do
			parts[#parts + 1] = t
		end
	end
	return table.concat(parts, " | ")
end
function QuestHas(name)
	if not name then
		return false
	end
	name = tostring(name):lower()
	if GetQuestText():lower():find(name, 1, true) then
		return true
	end
	if GetQuestTitle() and GetQuestTitle():lower():find(name, 1, true) then
		return true
	end
	return false
end
local _lastEliteTake = 0
function EnsureEliteQuest(name)
	if QuestHas(name) then
		return true
	end
	if tick() - _lastEliteTake < 6 then
		return true
	end
	_lastEliteTake = tick()
	local CF = game:GetService("ReplicatedStorage").Remotes.CommF_
	pcall(function()
		if HasQuest() then
			CF:InvokeServer("AbandonQuest")
		end
		CF:InvokeServer("EliteHunter")
	end)
	task.wait(1)
	return QuestHas(name)
end
Settings = {}
HttpService = game:GetService("HttpService")
FolderName = "TopiHub"
SaveFileNameGame = "-BloxFruitBNNC.json"
SaveFileName = game.Players.LocalPlayer.Name .. SaveFileNameGame
function SaveSettings(b, t, A)
	if A ~= nil then
		Settings[b] = Settings[b] or {}
		Settings[b][t] = A
	elseif b ~= nil then
		Settings[b] = t
	end
	if t == false or A == false then
		getgenv().__BoatOffAt = tick()
	end
	if not isfolder(FolderName) then
		makefolder(FolderName)
	end
	writefile(FolderName .. "/" .. SaveFileName, HttpService:JSONEncode(Settings))
end
if getgenv().Config then
	Settings = getgenv().Config
	SaveSettings()
end
function ReadSetting(tries)
	tries = tries or 0
	local b, t = pcall(function()
		if not isfolder(FolderName) then
			makefolder(FolderName)
		end
		return HttpService:JSONDecode(readfile(FolderName .. "/" .. SaveFileName))
	end)
	if b and type(t) == "table" then
		return t
	else
		if tries >= 3 then
			return {}
		end
		SaveSettings()
		return ReadSetting(tries + 1)
	end
end
Settings = ReadSetting()
for k, v in pairs({
	["Attack No Animation "] = true,
	["Bring Mob Count"] = 10,
	["Value Speed Tween Boat"] = 280,
}) do
	if Settings[k] == nil then
		Settings[k] = v
	end
end
getgenv().Settings = Settings
BuyMeleeSecretForce = false
function IsSecretQuestOn()
	return (Settings and Settings["Auto Secret Quest"]) or BuyMeleeSecretForce
end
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
function BuddhaFarmOn()
	return Settings ~= nil
		and Settings["Use Buddha with farming"] == true
		and getgenv().FarmingTabActive == true
		and tick() - (getgenv().BuddhaBossAt or 0) > 1.5
		and not getgenv().BuddhaRemoteHold
end
function TRexAuraOn()
	return Settings ~= nil and Settings["Aura T-rex"] == true
end
function IsIceLightFruit()
	local ok, name = pcall(NameWeapon, "Blox Fruit")
	return ok and (name == "Ice-Ice" or name == "Light-Light")
end
function IsLightFruit()
	local ok, name = pcall(NameWeapon, "Blox Fruit")
	return ok and name == "Light-Light"
end
function FruitFarmY()
	if IsIceLightFruit() then
		return 10
	end
	return 15
end
function BuddhaFarmY()
	if Settings["Select Weapon"] == "Blox Fruit" then
		return FruitFarmY()
	end
	return 30
end
function FarmCF(root, yOffset)
	local p = root.Position
	return CFrame.new(p.X, p.Y + yOffset, p.Z)
end
function BuddhaOffBeforeRemote(keepAlive)
	local f = getgenv().BuddhaOffForRemote
	if f then
		pcall(f, keepAlive)
	end
end
function PrepareMultiSelectList(b, t, A)
	local a = {}
	for s in pairs(b) do
		local b = t and t[s]
		if b == nil then
			a[s] = A and true or false
		else
			a[s] = b
		end
	end
	return a
end
function EnsureAllTrueDefaults(b, t)
	if type(Settings[b]) ~= "table" then
		Settings[b] = {}
	end
	local A = false
	for a, a in ipairs(t) do
		if Settings[b][a] == nil then
			Settings[b][a] = true
			A = true
		end
	end
	if A then
		for t, A in pairs(Settings[b]) do
			SaveSettings(b, t, A)
		end
	end
end
repeat
	wait()
until game:FindFirstChild("CoreGui")
do
	local tw = tick()
	repeat
		wait()
	until not game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("LoadingScreen") or tick() - tw > 60
	tw = tick()
	repeat
		wait()
	until game:IsLoaded() and (game.Players.LocalPlayer:FindFirstChild("DataLoaded")) or tick() - tw > 90
end
function FireButton(b)
	b.Selectable = true
	game:GetService("GuiService").SelectedObject = b
	game:GetService("VirtualInputManager"):SendKeyEvent(true, "Return", false, b)
	game:GetService("VirtualInputManager"):SendKeyEvent(false, "Return", false, b)
	b.Activated:Connect(function()
		game:GetService("GuiService").SelectedObject = nil
	end)
end
local function HasTeam()
	local t = game:GetService("Players").LocalPlayer.Team
	return t ~= nil and (t.Name == "Pirates" or t.Name == "Marines")
end
do
	local t0 = tick()
	repeat
		wait(0.25)
	until HasTeam() or tick() - t0 > 1
end
if not HasTeam() then
	local tMain = tick()
	repeat
		wait()
	until game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("Main (minimal)")
		or (game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("Main"))
		or tick() - tMain > 30
	local b = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("Main (minimal)")
		or (game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("Main"))
		or Instance.new("Folder")
	local waitUI = tick()
	repeat
		wait()
	until b:FindFirstChild("ChooseTeam") or HasTeam() or tick() - waitUI > 15
	local tTeam = tick()
	repeat
		task.wait()
		pcall(function()
			local choose = b:FindFirstChild("ChooseTeam")
			if choose and not HasTeam() then
				local isPirate = Settings["Select Team"] == "Pirate"
				FireButton(choose.Container[isPirate and "Pirates" or "Marines"].Frame.TextButton)
				wait(1)
			end
		end)
	until HasTeam() or not b.Parent or not b:FindFirstChild("ChooseTeam") or not b.ChooseTeam.Visible or tick() - tTeam > 25
	if not HasTeam() then
		pcall(function()
			local isPirate = Settings["Select Team"] == "Pirate"
			game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("SetTeam", isPirate and "Pirates" or "Marines")
		end)
		local t1 = tick()
		repeat
			wait(0.25)
		until HasTeam() or tick() - t1 > 5
	end
	game:GetService("GuiService").SelectedObject = nil
end
repeat
	wait()
until game:IsLoaded() and game.Players.LocalPlayer
repeat
	wait()
until game:FindFirstChild("CoreGui")
getgenv().ExploitReq = (syn and syn.request)
	or (identifyexecutor and identifyexecutor() == "Fluxus" and request)
	or http_request
	or (http and http.request)
	or request
	or requests
getgenv().request = getgenv().request or getgenv().ExploitReq
task.spawn(function()
	pcall(function()
		local DISCORD_LINK = "https://discord.gg/XTBcrRA5ae"
		local AUTO_REMOVE_AFTER = 15
		local TweenService = game:GetService("TweenService")
		local parent = (gethui and gethui()) or game:GetService("CoreGui")
		local old = parent:FindFirstChild("TopiDiscordCard")
		if old then
			old:Destroy()
		end
		local gui = Instance.new("ScreenGui")
		gui.Name = "TopiDiscordCard"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 999
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		pcall(function()
			if syn and syn.protect_gui then
				syn.protect_gui(gui)
			end
		end)
		gui.Parent = parent
		local card = Instance.new("Frame")
		card.Name = "Card"
		card.AnchorPoint = Vector2.new(0.5, 0)
		card.Position = UDim2.new(0.5, 0, 0, -240)
		card.Size = UDim2.new(0.9, 0, 0, 0)
		card.AutomaticSize = Enum.AutomaticSize.Y
		card.BackgroundColor3 = Color3.fromRGB(24, 26, 33)
		card.BorderSizePixel = 0
		card.Parent = gui
		Instance.new("UICorner", card).CornerRadius = UDim.new(0, 12)
		local stroke = Instance.new("UIStroke", card)
		stroke.Color = Color3.fromRGB(88, 101, 242)
		stroke.Thickness = 1.5
		local limit = Instance.new("UISizeConstraint", card)
		limit.MaxSize = Vector2.new(340, math.huge)
		local pad = Instance.new("UIPadding", card)
		pad.PaddingTop = UDim.new(0, 12)
		pad.PaddingBottom = UDim.new(0, 12)
		pad.PaddingLeft = UDim.new(0, 14)
		pad.PaddingRight = UDim.new(0, 14)
		local list = Instance.new("UIListLayout", card)
		list.Padding = UDim.new(0, 8)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		local title = Instance.new("TextLabel")
		title.LayoutOrder = 1
		title.BackgroundTransparency = 1
		title.Size = UDim2.new(1, -28, 0, 20)
		title.Font = Enum.Font.SourceSansBold
		title.TextSize = 19
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = Color3.fromRGB(255, 255, 255)
		title.Text = "Hỗ trợ & Cập nhật"
		title.Parent = card
		local msg = Instance.new("TextLabel")
		msg.LayoutOrder = 2
		msg.BackgroundTransparency = 1
		msg.Size = UDim2.new(1, 0, 0, 0)
		msg.AutomaticSize = Enum.AutomaticSize.Y
		msg.Font = Enum.Font.SourceSans
		msg.TextSize = 16
		msg.TextWrapped = true
		msg.TextXAlignment = Enum.TextXAlignment.Left
		msg.TextYAlignment = Enum.TextYAlignment.Top
		msg.TextColor3 = Color3.fromRGB(200, 204, 214)
		msg.Text = "Script lỗi hoặc cần cập nhật? Vào server Discord.\n"
			.. "Đây là Server của TopiHub."
		msg.Parent = card
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = 3
		btn.Size = UDim2.new(1, 0, 0, 38)
		btn.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
		btn.AutoButtonColor = true
		btn.Font = Enum.Font.SourceSansBold
		btn.TextSize = 17
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Text = "Join server"
		btn.Parent = card
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
		local close = Instance.new("TextButton")
		close.Name = "Close"
		close.AnchorPoint = Vector2.new(1, 0)
		close.Position = UDim2.new(1, -8, 0, 8)
		close.Size = UDim2.new(0, 28, 0, 28)
		close.BackgroundTransparency = 1
		close.Font = Enum.Font.GothamBold
		close.TextSize = 16
		close.TextColor3 = Color3.fromRGB(160, 164, 176)
		close.Text = "X"
		close.ZIndex = 5
		close.Parent = card
		local function removeUI()
			if gui and gui.Parent then
				gui:Destroy()
			end
		end
		btn.MouseButton1Click:Connect(function()
			local copy = setclipboard or toclipboard or (Clipboard and Clipboard.set)
			local ok = copy and pcall(copy, DISCORD_LINK)
			if ok then
				removeUI()
			else
				btn.Text = DISCORD_LINK
			end
		end)
		close.MouseButton1Click:Connect(removeUI)
		task.delay(AUTO_REMOVE_AFTER, removeUI)
		TweenService:Create(
			card,
			TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = UDim2.new(0.5, 0, 0, 60) }
		):Play()
	end)
end)
getgenv().CheckPlaceId = game.PlaceId == 100117331123089 and 100117331123089 or 7449423635
getgenv().CheckPlaceId2 = game.PlaceId == 4442272183 and 4442272183 or 79091703265657
getgenv().CheckPlaceId3 = game.PlaceId == 2753915549 and 2753915549 or 85211729168715
getgenv().LoadScript = true
getgenv().LoadScriptJob = game.JobId
getgenv().LoadScriptAt = tick()
local t = game.Players.LocalPlayer
getgenv().getupvalue = debug.getupvalue
getgenv().getupvalues = debug.getupvalues
wOrigin = game:GetService("Workspace"):WaitForChild("_WorldOrigin")
CommF = game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("CommF_")
vu = game:GetService("VirtualUser")
getgenv().__BF_Track(game:GetService("Players").LocalPlayer.Idled:Connect(function()
	vu:Button2Down(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
	wait(1)
	vu:Button2Up(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
end))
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
	local okc0, cached0 = pcall(readfile, CACHE)
	if okc0 then
		local lib0 = build(cached0)
		if lib0 then
			task.spawn(function()
				local okh, fresh = pcall(function()
					return game:HttpGet(URL, true)
				end)
				if okh and type(fresh) == "string" and #fresh >= 200 then
					local h = fresh:sub(1, 300):lower()
					if not h:find("<!doctype", 1, true) and not h:find("<html", 1, true) then
						pcall(writefile, CACHE, fresh)
					end
				end
			end)
			return lib0
		end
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
local A = (function()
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
getgenv().TopiTranslator = (function()
	local HttpService = game:GetService("HttpService")
	local CoreGui = game:GetService("CoreGui")
	local BASE = "https://raw.githubusercontent.com/46ggihut-beep/topi-lang/main/lang/"
	local CACHE_DIR = "TopiHub/lang"
	local T = { Enabled = false }
	local exact, patterns = {}, {}
	local weak = { __mode = "k" }
	local state = {
		Text = { orig = setmetatable({}, weak), out = setmetatable({}, weak) },
		PlaceholderText = { orig = setmetatable({}, weak), out = setmetatable({}, weak) },
	}
	local hooked = setmetatable({}, weak)
	local function notify(desc)
		pcall(function()
			A.CreateNoti({ Title = "Auto Translate", Description = desc })
		end)
	end
	local function escape(s)
		return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
	end
	local function build(data)
		exact, patterns = {}, {}
		for k, v in pairs(data) do
			if type(k) == "string" and type(v) == "string" and v ~= "" and k:sub(1, 1) ~= "_" then
				if k:find("{}", 1, true) then
					local pat = "^" .. (escape(k):gsub("{}", "(.-)")) .. "$"
					patterns[#patterns + 1] = { pat = pat, to = v, len = #(k:gsub("{}", "")) }
				else
					exact[k] = v
				end
			end
		end
		table.sort(patterns, function(x, y)
			return x.len > y.len
		end)
	end
	local translate
	function translate(text)
		if exact[text] then
			return exact[text]
		end
		for _, p in ipairs(patterns) do
			local caps = { text:match(p.pat) }
			if #caps > 0 then
				local i = 0
				return (p.to:gsub("{}", function()
					i = i + 1
					return caps[i] and (translate(caps[i]) or caps[i]) or ""
				end))
			end
		end
		local head, tail = text:match("^(.-: )(.+)$")
		local r = tail and translate(tail)
		if r then
			return head .. r
		end
	end
	local function lookup(text)
		local lead, core, trail = text:match("^(%s*)(.-)(%s*)$")
		if not core or core == "" then
			return nil
		end
		local r = translate(core)
		if r then
			return lead .. r .. trail
		end
	end
	local function propOf(inst)
		if inst:IsA("TextBox") then
			return "PlaceholderText"
		end
		if inst:IsA("TextLabel") or inst:IsA("TextButton") then
			return "Text"
		end
	end
	local function apply(inst, prop)
		local o = state[prop]
		local cur = inst[prop]
		if cur == o.out[inst] or cur == "" then
			return
		end
		o.orig[inst] = cur
		o.out[inst] = nil
		if not T.Enabled then
			return
		end
		local r = lookup(cur)
		if r and r ~= cur then
			o.out[inst] = r
			inst[prop] = r
		end
	end
	local function hook(inst)
		local prop = propOf(inst)
		if not prop or hooked[inst] then
			return
		end
		hooked[inst] = true
		inst:GetPropertyChangedSignal(prop):Connect(function()
			pcall(apply, inst, prop)
		end)
		pcall(apply, inst, prop)
	end
	local attached = {}
	local function attach(gui)
		if attached[gui] then
			return
		end
		attached[gui] = true
		for _, d in ipairs(gui:GetDescendants()) do
			hook(d)
		end
		gui.DescendantAdded:Connect(function(d)
			task.defer(hook, d)
		end)
	end
	local function ensureAttached()
		local g = A.Gui
		if g and g.Parent then
			attach(g)
		end
	end
	local function retranslate()
		for prop, o in pairs(state) do
			for inst, text in pairs(o.orig) do
				pcall(function()
					local r = T.Enabled and lookup(text) or nil
					local show = r or text
					local cur = inst[prop]
					if cur ~= show and (cur == text or cur == o.out[inst]) then
						o.out[inst] = r
						inst[prop] = show
					end
				end)
			end
		end
	end
	T.Langs = { Vietnamese = "vi", Japanese = "jp", Thai = "th", Chinese = "cn" }
	T.LangList = { "Vietnamese", "Japanese", "Thai", "Chinese" }
	T.LangName, T.Code = nil, nil
	local function cachePath(code)
		return CACHE_DIR .. "/" .. code .. ".json"
	end
	local function readCache(code)
		local p = cachePath(code)
		if isfile and isfile(p) then
			local ok, raw = pcall(readfile, p)
			if ok then
				local ok2, d = pcall(function()
					return HttpService:JSONDecode(raw)
				end)
				if ok2 and type(d) == "table" then
					return d, raw
				end
			end
		end
	end
	local function writeCache(code, raw)
		pcall(function()
			if not isfolder(FolderName) then
				makefolder(FolderName)
			end
			if not isfolder(CACHE_DIR) then
				makefolder(CACHE_DIR)
			end
			writefile(cachePath(code), raw)
		end)
	end
	local function fetch(code)
		local ok, body = pcall(function()
			return game:HttpGet(BASE .. code .. ".json")
		end)
		if ok and type(body) == "string" and body:sub(1, 1) == "{" then
			local ok2, d = pcall(function()
				return HttpService:JSONDecode(body)
			end)
			if ok2 and type(d) == "table" then
				return d, body
			end
		end
	end
	local function loadLang(code)
		if not code then
			return false
		end
		local data, raw = readCache(code)
		if data then
			build(data)
			retranslate()
			task.spawn(function()
				local fresh, freshRaw = fetch(code)
				if fresh and freshRaw ~= raw then
					writeCache(code, freshRaw)
					if T.Enabled and T.Code == code then
						build(fresh)
						retranslate()
					end
				end
			end)
			return true
		end
		local fresh, freshRaw = fetch(code)
		if T.Code ~= code then
			return true
		end
		if fresh then
			writeCache(code, freshRaw)
			build(fresh)
			retranslate()
			return true
		end
		build({})
		retranslate()
		return false
	end
	function T.SelectLang(name)
		local code = T.Langs[name]
		if not code or code == T.Code then
			return
		end
		T.LangName, T.Code = name, code
		if T.Enabled then
			task.spawn(function()
				if not loadLang(code) then
					notify("Can't load language file '" .. code .. ".json'")
				end
			end)
		end
	end
	function T.SetEnabled(on)
		T.Enabled = on and true or false
		if T.Enabled then
			ensureAttached()
			task.spawn(function()
				if not loadLang(T.Code) then
					notify("Can't load language file '" .. tostring(T.Code) .. ".json'")
				end
			end)
		else
			retranslate()
		end
	end
	function T.Translate(text)
		if not T.Enabled or type(text) ~= "string" then
			return text
		end
		return lookup(text) or text
	end
	function T.Dump()
		ensureAttached()
		local tpl, n = {}, 0
		for _, o in pairs(state) do
			for _, text in pairs(o.orig) do
				local core = text:match("^%s*(.-)%s*$")
				if core ~= "" and tpl[core] == nil and core:find("%a") then
					tpl[core] = ""
					n = n + 1
				end
			end
		end
		pcall(function()
			if not isfolder(CACHE_DIR) then
				makefolder(CACHE_DIR)
			end
			writefile(CACHE_DIR .. "/_template.json", HttpService:JSONEncode(tpl))
		end)
		return n
	end
	return T
end)()
Main = guardUI(A.CreateMain({ Title = "Blox Fruit", Desc = " - Blox Fruit By wzarii" }), "Main")
PageShop = Main.CreatePage({ Page_Name = "Shop", Page_Title = "Shop" })
getgenv().Options = A.Options
SectionShopMisc = PageShop.CreateSection("Misc Shop")
function Remote(a, s, X)
	if not a and X then
		game.ReplicatedStorage.Remotes.CommF_:InvokeServer(s, true)
	else
		game.ReplicatedStorage.Remotes.CommF_:InvokeServer(a, s, X)
	end
end
getgenv().tablefruitausea3 = {}
whitelistedfruit = {}
TableDevilFruit = {}
local a, s, X = next, game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("GetFruits", false)
for g, g in a, s, X do
	if g.Price >= 1000000 then
		table.insert(whitelistedfruit, string.split(g.Name, "-")[1] .. " Fruit")
		getgenv().tablefruitausea3[g.Name] = g.Price
	end
	TableDevilFruit[g.Name] = false
end
getgenv().tablefruitausea3["Dragon (East)-Dragon (East)"] = 15000000
getgenv().tablefruitausea3["Dragon (West)-Dragon (West)"] = 15000000
ItemId = require(game.ReplicatedStorage.Economy.ItemId)
function CheckFruitReal(g)
	local G, f, K = next, game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("GetFruits", false)
	for R, R in G, f, K do
		if R.Name == g then
			return R
		end
	end
end
SkinFruit = {}
NameWorldMaterials = {
	Ectoplasm = { [getgenv().CheckPlaceId2] = "TravelDressrosa" },
	["Magma Ore"] = { [getgenv().CheckPlaceId2] = "TravelDressrosa" },
	Leather = { [getgenv().CheckPlaceId] = "TravelZou" },
	["Scrap Metal"] = { [getgenv().CheckPlaceId] = "TravelZou" },
	["Angel Wings"] = { [getgenv().CheckPlaceId3] = "TravelMain" },
	["Fish Tail"] = { [getgenv().CheckPlaceId] = "TravelZou" },
	["Radioactive Material"] = { [getgenv().CheckPlaceId2] = "TravelDressrosa" },
	["Vampire Fang"] = { [getgenv().CheckPlaceId2] = "TravelDressrosa" },
	["Mystic Droplet"] = { [getgenv().CheckPlaceId2] = "TravelDressrosa" },
	["Mini Tusk"] = { [getgenv().CheckPlaceId] = "TravelZou" },
	Gunpowder = { [getgenv().CheckPlaceId] = "TravelZou" },
	["Demonic Wisp"] = { [getgenv().CheckPlaceId] = "TravelZou" },
	["Dragon Scale"] = { [getgenv().CheckPlaceId] = "TravelZou" },
	["Conjured Cocoa"] = { [getgenv().CheckPlaceId] = "TravelZou" },
	Bones = { [getgenv().CheckPlaceId] = "TravelZou" },
}
NameMaterials = {
	Ectoplasm = { "Ship Deckhand", "Ship Engineer", "Ship Steward", "Ship Officer", "Cursed Captain" },
	["Magma Ore"] = { "Lava Pirate", "Magma Ninja" },
	Leather = { "Jungle Pirate", "Musketeer Pirate" },
	["Scrap Metal"] = { "Jungle Pirate" },
	["Angel Wings"] = { "God's Guard", "Shanda", "Royal Squad", "Royal Soldier" },
	["Fish Tail"] = { "Fishman Raider", "Fishman Captain" },
	["Radioactive Material"] = { "Factory Staff" },
	["Vampire Fang"] = { "Vampire" },
	["Mystic Droplet"] = { "Sea Soldier", "Water Fighter" },
	["Mini Tusk"] = { "Mythological Pirate" },
	Gunpowder = { "Pistol Billionaire" },
	["Demonic Wisp"] = { "Demonic Soul" },
	["Dragon Scale"] = { "Dragon Crew Archer", "Dragon Crew Warrior" },
	["Conjured Cocoa"] = { "Cocoa Warrior", "Chocolate Bar Battler" },
	Bones = { "Reborn Skeleton", "Demonic Soul", "Living Zombie", "Posessed Mummy" },
}
TableMaterials = {}
for g, G in next, NameMaterials, nil do
	table.insert(TableMaterials, g)
end
REDEEM_CODES = {
	"EASTEREXP",
	"BANEXPLOIT",
	"NOMOREHACKS",
	"WildDares",
	"BossBuild",
	"GetPranked",
	"EARN_FRUITS",
	"Sub2UncleKizaru",
	"FIGHT4FRUIT",
	"kittgaming",
	"TRIPLEABUSE",
	"Sub2CaptainMaui",
	"Sub2Fer999",
	"Enyu_is_Pro",
	"Magicbus",
	"JCWK",
	"Starcodeheo",
	"Bluxxy",
	"SUB2GAMERROBOT_EXP1",
	"Sub2NoobMaster123",
	"Sub2Daigrock",
	"Axiore",
	"TantaiGaming",
	"StrawHatMaine",
	"Sub2OfficialNoobie",
	"TheGreatAce",
	"SEATROLLIN",
	"24NOADMIN",
	"ADMIN_TROLL",
	"NEWTROLL",
	"SECRET_ADMIN",
	"staffbattle",
	"NOEXPLOIT",
	"NOOB2ADMIN",
	"CODESLIDE",
	"fruitconcepts",
}
SectionShopMisc.CreateButton({ Title = "Redeem Code" }, function()
	LPH_ATTRIBUTES(VM(NONE))
	for _, v in REDEEM_CODES do
		game.ReplicatedStorage.Remotes.Redeem:InvokeServer(v)
	end
end)
SectionShopMisc.CreateButton({ Title = "Teleport Old World" }, function()
	game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer(unpack({ [1] = "TravelMain" }))
end)
SectionShopMisc.CreateButton({ Title = "Teleport New World" }, function()
	game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer(unpack({ [1] = "TravelDressrosa" }))
end)
SectionShopMisc.CreateButton({ Title = "Teleport Thid Sea" }, function()
	game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer(unpack({ [1] = "TravelZou" }))
end)
SectionShopMisc.CreateButton({ Title = "Buy Dual Flintlock" }, function()
	game.ReplicatedStorage.Remotes.CommF_:InvokeServer("BuyItem", "Dual Flintlock")
end)
SectionShopMisc.CreateButton({ Title = "Reroll Race" }, function()
	game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("BlackbeardReward", "Reroll", "2")
end)
SectionShopMisc.CreateButton({ Title = "Reset Stats" }, function()
	game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("BlackbeardReward", "Refund", "1")
	game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("BlackbeardReward", "Refund", "2")
end)
SectionShopMisc.CreateButton({ Title = "Buy Race Cyborg" }, function()
	game.ReplicatedStorage.Remotes.CommF_:InvokeServer("CyborgTrainer", "Buy")
end)
SectionShopMisc.CreateButton({ Title = "Buy Race Ghoul" }, function()
	game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("Ectoplasm", "BuyCheck", 4)
	game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("Ectoplasm", "Change", 4)
end)
local BuyRaceDragonOn = false
SectionShopMisc.CreateToggle({ Title = "Buy Race Dragon", Desc = nil, Default = false }, function(f)
	BuyRaceDragonOn = f
	if f then
		spawn(function()
			while BuyRaceDragonOn and (task.wait()) do
				local ok, err = pcall(function()
					local target = Vector3.new(5772, 1209, 804)
					if t:DistanceFromCharacter(target) < 8 then
						game:GetService("ReplicatedStorage").Modules.Net["RF/InteractDragonQuest"]:InvokeServer({
							NPC = "Dragon Wizard",
							Command = "DragonRace",
						})
					else
						getgenv().BackupTween(CFrame.new(target))
					end
				end)
				if not ok then
					print(err)
				end
			end
		end)
	end
end)
SectionShopFighting = PageShop.CreateSection("Fighting Shop")
local g = {}
getgenv().notsave = g
local G = {
	BuyBlackLeg = "Dark Step Teacher",
	BuySuperhuman = "Martial Arts Master",
	BuySharkmanKarate = "Sharkman Teacher",
	DragonClaw = "Sabi",
	BuyDragonTalon = "Uzoth",
	BuyElectro = "Mad Scientist",
	BuyFishmanKarate = "Water Kung-fu Teacher",
	BuyDeathStep = "Phoeyu, the Reformed",
	BuyGodhuman = "Ancient Monk",
	BuyElectricClaw = "Previous Hero",
	BuySanguineArt = "Shafi",
}
NPCManager = require(game:GetService("ReplicatedStorage").NPCManager)
function DetectNpc(f)
	local K = t.Character and (t.Character:FindFirstChild("HumanoidRootPart"))
	if not K then
		return
	end
	local R, m, E, l = next, { workspace.NPCs, game:GetService("ReplicatedStorage").NPCs }, 1 / 0
	for Q, Q in R, m, nil do
		local R, m, S = next, Q:GetChildren()
		for Q, L in R, m, S do
			if
				L:GetAttribute("NPCLoaded")
				and (L:GetAttribute("NPCReady"))
				and L.Name == f
				and (L:FindFirstChild("HumanoidRootPart"))
			then
				Q = (K.Position - L.HumanoidRootPart.Position).Magnitude
				if Q < E then
					E, l = Q, L
				end
			end
		end
	end
	if not l then
		return NPCManager.getNPCsByName(f)[1]._modelState._instance
	end
	return l, E
end
SectionShopFighting.CreateToggle({ Title = "Black Leg", Desc = nil, Default = false }, function(f)
	if f then
		spawn(function()
			while g["Black Leg"] and (task.wait()) do
				local K, K = pcall(function()
					local R = DetectNpc(G.BuyBlackLeg)
					if t:DistanceFromCharacter(R.HumanoidRootPart.Position) < 8 then
						game.ReplicatedStorage.Remotes.CommF_:InvokeServer("BuyBlackLeg")
					end
					getgenv().BackupTween(R.HumanoidRootPart.CFrame * CFrame.new(0, 4, 4))
				end)
				if K then
					print(K)
				end
			end
		end)
	end
	g["Black Leg"] = f
end)
SectionShopFighting.CreateToggle({ Title = "Fishman Karate", Desc = nil, Default = Settings["Buy Fishman Karate"] == true }, function(f)
	g["Fishman Karate"] = f
	SaveSettings("Buy Fishman Karate", f)
	if not f then
		pcall(function()
			if BuyMeleeCancel then
				BuyMeleeCancel("Fishman Karate")
			end
		end)
		return
	end
	spawn(function()
		while g["Fishman Karate"] and (task.wait()) do
			local ok, canBuy = pcall(function()
				return BuyMeleeGate and BuyMeleeGate("Fishman Karate")
			end)
			if ok and canBuy then
				local K, K = pcall(function()
					local R = DetectNpc(G.BuyFishmanKarate)
					if t:DistanceFromCharacter(R.HumanoidRootPart.Position) < 8 then
						game.ReplicatedStorage.Remotes.CommF_:InvokeServer("BuyFishmanKarate")
					end
					getgenv().BackupTween(R.HumanoidRootPart.CFrame * CFrame.new(0, 4, 4))
				end)
				if K then
					print(K)
				end
			else
				task.wait(0.5)
			end
		end
	end)
end)
SectionShopFighting.CreateToggle({ Title = "Electro", Desc = nil, Default = Settings["Buy Electro"] == true }, function(f)
	g.Electro = f
	SaveSettings("Buy Electro", f)
	if not f then
		pcall(function()
			if BuyMeleeCancel then
				BuyMeleeCancel("Electro")
			end
		end)
		return
	end
	spawn(function()
		while g.Electro and (task.wait()) do
			local ok, canBuy = pcall(function()
				return BuyMeleeGate and BuyMeleeGate("Electro")
			end)
			if ok and canBuy then
				pcall(function()
					local K = DetectNpc(G.BuyElectro)
					if t:DistanceFromCharacter(K.HumanoidRootPart.Position) < 8 then
						game.ReplicatedStorage.Remotes.CommF_:InvokeServer("BuyElectro")
					end
					getgenv().BackupTween(K.HumanoidRootPart.CFrame * CFrame.new(0, 4, 4))
				end)
			else
				task.wait(0.5)
			end
		end
	end)
end)
SectionShopFighting.CreateToggle({ Title = "Dragon Breath", Desc = nil, Default = false }, function(f)
	if f then
		spawn(function()
			while g.DragonClaw and (task.wait()) do
				pcall(function()
					local K = DetectNpc(G.DragonClaw)
					if t:DistanceFromCharacter(K.HumanoidRootPart.Position) < 8 then
						game.ReplicatedStorage.Remotes.CommF_:InvokeServer("BlackbeardReward", "DragonClaw", "1")
						game.ReplicatedStorage.Remotes.CommF_:InvokeServer("BlackbeardReward", "DragonClaw", "2")
					end
					getgenv().BackupTween(K.HumanoidRootPart.CFrame * CFrame.new(0, 4, 4))
				end)
			end
		end)
	end
	g.DragonClaw = f
end)
SectionShopFighting.CreateToggle({ Title = "SuperHuman", Desc = nil, Default = false }, function(f)
	if f then
		spawn(function()
			while g.SuperHuman and (task.wait()) do
				pcall(function()
					local K = DetectNpc(G.BuySuperhuman)
					if t:DistanceFromCharacter(K.HumanoidRootPart.Position) < 8 then
						Remote("BuySuperhuman")
					end
					getgenv().BackupTween(K.HumanoidRootPart.CFrame * CFrame.new(0, 4, 4))
				end)
			end
		end)
	end
	g.SuperHuman = f
end)
SectionShopFighting.CreateToggle({ Title = "Death Step", Desc = nil, Default = false }, function(f)
	if f then
		spawn(function()
			while g["Death Step"] and (task.wait()) do
				pcall(function()
					local K = DetectNpc(G.BuyDeathStep)
					if t:DistanceFromCharacter(K.HumanoidRootPart.Position) < 8 then
						Remote("BuyDeathStep")
					end
					getgenv().BackupTween(K.HumanoidRootPart.CFrame * CFrame.new(0, 4, 4))
				end)
			end
		end)
	end
	g["Death Step"] = f
end)
SectionShopFighting.CreateToggle({ Title = "Sharkman Karate", Desc = nil, Default = false }, function(f)
	if f then
		spawn(function()
			while g["Sharkman Karate"] and (task.wait()) do
				pcall(function()
					local K = DetectNpc(G.BuySharkmanKarate)
					if t:DistanceFromCharacter(K.HumanoidRootPart.Position) < 8 then
						Remote("BuySharkmanKarate")
					end
					getgenv().BackupTween(K.HumanoidRootPart.CFrame * CFrame.new(0, 4, 4))
				end)
			end
		end)
	end
	g["Sharkman Karate"] = f
end)
SectionShopFighting.CreateToggle({ Title = "Electric Claw", Desc = nil, Default = false }, function(f)
	if f then
		spawn(function()
			while g["Electric Claw"] and (task.wait()) do
				pcall(function()
					local K = DetectNpc(G.BuyElectricClaw)
					if t:DistanceFromCharacter(K.HumanoidRootPart.Position) < 8 then
						Remote("BuyElectricClaw")
					end
					getgenv().BackupTween(K.HumanoidRootPart.CFrame * CFrame.new(0, 4, 4))
				end)
			end
		end)
	end
	g["Electric Claw"] = f
end)
SectionShopFighting.CreateToggle({ Title = "Dragon Talon", Desc = nil, Default = false }, function(f)
	if f then
		spawn(function()
			while g["Dragon Talon"] and (task.wait()) do
				pcall(function()
					local K = DetectNpc(G.BuyDragonTalon)
					if t:DistanceFromCharacter(K.HumanoidRootPart.Position) < 8 then
						Remote("BuyDragonTalon")
					end
					getgenv().BackupTween(K.HumanoidRootPart.CFrame * CFrame.new(0, 4, 4))
				end)
			end
		end)
	end
	g["Dragon Talon"] = f
end)
SectionShopFighting.CreateToggle({ Title = "God Human", Desc = nil, Default = false }, function(f)
	if f then
		spawn(function()
			while g["God Human"] and (task.wait()) do
				pcall(function()
					local K = DetectNpc(G.BuyGodhuman)
					if t:DistanceFromCharacter(K.HumanoidRootPart.Position) < 8 then
						Remote("BuyGodhuman")
					end
					getgenv().BackupTween(K.HumanoidRootPart.CFrame * CFrame.new(0, 4, 4))
				end)
			end
		end)
	end
	g["God Human"] = f
end)
SectionShopFighting.CreateToggle({ Title = "Sanguine Art", Desc = nil, Default = false }, function(f)
	if f then
		spawn(function()
			while g["Sanguine Art"] and (task.wait()) do
				pcall(function()
					local K = DetectNpc(G.BuySanguineArt)
					if t:DistanceFromCharacter(K.HumanoidRootPart.Position) < 8 then
						Remote("BuySanguineArt")
					end
					getgenv().BackupTween(K.HumanoidRootPart.CFrame * CFrame.new(0, 4, 4))
				end)
			end
		end)
	end
	g["Sanguine Art"] = f
end)
SectionShopAbilities = PageShop.CreateSection("Abilities Shop")
SectionShopAbilities.CreateButton({ Title = "Skyjump [ $10,000 Beli ]" }, function()
	game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("BuyHaki", "Geppo")
end)
SectionShopAbilities.CreateButton({ Title = "Buso Haki [ $25,000 Beli ]" }, function()
	game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("BuyHaki", "Buso")
end)
SectionShopAbilities.CreateButton({ Title = "Observation haki [ $750,000 Beli ]" }, function()
	game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("KenTalk", "Buy")
end)
SectionShopAbilities.CreateButton({ Title = "Soru [ $100,000 Beli ]" }, function()
	game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer("BuyHaki", "Soru")
end)
PageStatusAndServer = Main.CreatePage({ Page_Name = "Status And Server", Page_Title = "Status And Server" })
do
	local Players = game:GetService("Players")
	local lp = Players.LocalPlayer
	local env = getgenv()
	local UI_KEY = "Show TopiHub Status UI"
	local PURPLE = Color3.fromRGB(150, 90, 255)
	local BG = Color3.fromRGB(18, 12, 30)
	local function tr(s)
		local T = getgenv().TopiTranslator
		if T and T.Translate then
			local ok, r = pcall(T.Translate, s)
			if ok and type(r) == "string" then
				return r
			end
		end
		return s
	end
	local function fmt(key, arg)
		return (tr(key):gsub("{}", function()
			return tostring(arg)
		end))
	end
	local function actLabel(act)
		local head, rest = act:match("^(Start Farm) : (.+)$")
		if not head then
			head, rest = act:match("^(Farm Material) : (.+)$")
		end
		if head then
			return tr(head) .. " : " .. tr(rest)
		end
		return tr(act)
	end
	local CHAIN = {
		"Auto New World",
		"Collect Chest When Server Spawn God's Chalice or Fist of Darkness",
		"Auto Third World", "Attack Darkbeard", "Summon Darkbeard",
		"Attack Rip Indra", "Auto Touch Pad Haki", "Auto Summon Rip Indra",
		"Attack Soul Reaper", "Summon Soul Reaper", "Attack Dough King", "Summon Dough King",
		"Auto Elite Hunter", "Auto Factory", "Auto Pirate Raid", "Teleport To Fruit",
		"Auto Quest Dojo Trainer",
	}
	local GATED_OTHER = {
		"Auto Secret Quest", "Auto Fishing", "Auto Accept Quest Fishing",
		"Auto Attack All Mob and Boss", "Auto Chest", "Kill Mob",
	}
	local INDEPENDENT = {
		"Auto Quest Dragon Hunter", "Auto Collect Berry", "Auto Chest Hop",
		"Auto Buy Chip and Attack Law", "Auto UP Observation V2", "Farm Observation",
		"Farm Observation [ Hop Server ]", "Kill Boss", "Kill All Boss",
		"Auto Raid", "Auto Multi Raid", "Auto Awake Fruit",
		"Auto Sea Event", "Auto Sea Event With Friend", "Auto Find Mirage", "Auto Spawn Kitsune Island",
		"Auto Summon Soul Ember", "Auto Collect Soul Ember", "Auto Trade Azure Ember",
		"Auto Find Leviathan", "Multi Find Leviathan", "Auto Start Leviathan", "Auto Attack Leviathan",
		"Auto Destroy IDK", "Auto Upgrade Race V2-V3", "Auto Upgrade Race V2-V3 Draco",
		"Auto Trial", "Auto Trial Draco", "Multi Trial", "Auto Pull Lever",
		"Auto Get Fully Cyborg", "Auto Get Cyborg", "Auto Get Ghoul",
		"Auto Finish Train Quest", "Auto Finish Train Draco Quest",
		"Auto Trade Bone", "Auto Get Rainbow Haki", "Auto Soul Guitar", "Auto CDK", "Auto Yama",
		"Auto Tushita", "Auto TTK", "Auto Saber", "Auto Craft Item Shark Anchor", "Auto Yoru Mini",
		"Auto Farm Mastery 600 Melees", "Auto Farm Mastery 600 Sword In Inventory",
		"Auto Upgrade Sword Inventory", "Auto Upgrade Gun Inventory",
		"Auto Crafting Volcanic Magnet", "Auto Find Prehistoric Island", "Auto Event Prehistoric Island",
		"Auto Collect Bone", "Auto Collect Egg",
	}
	local owner
	function env.BananaOwner(name)
		owner = name
	end
	BananaOwner = env.BananaOwner
	local override, overrideUntil = nil, 0
	function env.SetBananaStatus(text, ttl)
		override = text and tostring(text) or nil
		overrideUntil = tick() + (ttl or 4)
	end
	local hopDepth, teleportUntil = 0, 0
	pcall(function()
		lp.OnTeleport:Connect(function()
			teleportUntil = tick() + 8
		end)
	end)
	local wrapped = {}
	local function hookHop()
		for _, name in ipairs({ "HopServer", "HopLessAll" }) do
			local cur = env[name]
			if type(cur) == "function" and wrapped[name] ~= cur then
				local orig = cur
				local new = function(...)
					hopDepth = hopDepth + 1
					local r = table.pack(pcall(orig, ...))
					hopDepth = math.max(0, hopDepth - 1)
					if not r[1] then
						error(r[2], 0)
					end
					return table.unpack(r, 2, r.n)
				end
				wrapped[name] = new
				env[name] = new
			end
		end
	end
	local lastMoveCF, lastMoveT = nil, 0
	local lastBoatCF, lastBoatT = nil, 0
	local lastMob, lastMobT = nil, 0
	local lastFind, lastFindT = nil, 0
	local function mobName(E)
		if typeof(E) ~= "Instance" then
			return nil
		end
		if E:IsA("Model") then
			return E.Name
		end
		local p = E.Parent
		if p and p:IsA("Model") then
			return p.Name
		end
		return E.Name
	end
	local function onAttack(E)
		local n = mobName(E)
		if n then
			lastMob, lastMobT = n, tick()
		end
	end
	local function onMove(P)
		if typeof(P) == "CFrame" then
			lastMoveCF, lastMoveT = P, tick()
		end
	end
	local function onBoat(_, F)
		if typeof(F) == "CFrame" then
			lastBoatCF, lastBoatT = F, tick()
		end
	end
	local function onFind(Q)
		local txt
		if type(Q) == "string" then
			txt = Q
		elseif type(Q) == "table" then
			local names = {}
			for i = 1, math.min(#Q, 2) do
				if type(Q[i]) == "string" then
					names[#names + 1] = Q[i]
				end
			end
			if #names > 0 then
				txt = table.concat(names, "/")
			end
		end
		if txt then
			lastFind, lastFindT = txt, tick()
		end
	end
	local function wrap(orig, pre)
		return function(...)
			pcall(pre, ...)
			return orig(...)
		end
	end
	local wTo, wBackup, wSize, wClick, wShoot, wDetect, wBoat
	local function hookMovement()
		if type(toTarget) == "function" and toTarget ~= wTo then
			wTo = wrap(toTarget, onMove)
			toTarget = wTo
		end
		if type(env.BackupTween) == "function" and env.BackupTween ~= wBackup then
			wBackup = wrap(env.BackupTween, onMove)
			env.BackupTween = wBackup
		end
		if type(sizepart) == "function" and sizepart ~= wSize then
			wSize = wrap(sizepart, onAttack)
			sizepart = wSize
		end
		if type(env.ClickM1) == "function" and env.ClickM1 ~= wClick then
			wClick = wrap(env.ClickM1, onAttack)
			env.ClickM1 = wClick
		end
		if type(ShootM1) == "function" and ShootM1 ~= wShoot then
			wShoot = wrap(ShootM1, onAttack)
			ShootM1 = wShoot
		end
		if type(DetectMob) == "function" and DetectMob ~= wDetect then
			wDetect = wrap(DetectMob, onFind)
			DetectMob = wDetect
		end
		if type(manageTween) == "function" and manageTween ~= wBoat then
			wBoat = wrap(manageTween, onBoat)
			manageTween = wBoat
		end
	end
	local locCache, locT = {}, 0
	local function placeName(cf)
		if typeof(cf) ~= "CFrame" then
			return "?"
		end
		if tick() - locT > 5 then
			locT = tick()
			locCache = {}
			pcall(function()
				for _, p in ipairs(workspace._WorldOrigin.Locations:GetChildren()) do
					if p:IsA("BasePart") then
						locCache[#locCache + 1] = { p.Name, p.Position }
					end
				end
			end)
		end
		local pos = cf.Position
		local best, bd = nil, math.huge
		for _, e in ipairs(locCache) do
			local dx, dz = e[2].X - pos.X, e[2].Z - pos.Z
			local d = math.sqrt(dx * dx + dz * dz)
			if d < bd then
				best, bd = e[1], d
			end
		end
		if best and bd < 1500 then
			return best
		end
		return string.format("%d, %d, %d", math.floor(pos.X), math.floor(pos.Y), math.floor(pos.Z))
	end
	local function on(k)
		return Settings[k] == true
	end
	local function computeActive()
		local out = {}
		local stackFarm = StackFarm ~= false
		local stackOther = StackFarmOther ~= false
		if not stackFarm or not stackOther then
			local name = owner
			if not (name and on(name)) then
				name = nil
				for _, k in ipairs(CHAIN) do
					if on(k) then
						name = k
						break
					end
				end
			end
			if name then
				out[#out + 1] = name
			end
		end
		if stackFarm and on("Start Farm") then
			if on("Farm Material") then
				out[#out + 1] = "Farm Material : " .. tostring(Settings["Select Material"] or "?")
			else
				out[#out + 1] = "Start Farm : " .. tostring(Settings["Select Method Farm"] or "Level Farm")
			end
			if on("Farm Mastery") then
				out[#out + 1] = "Farm Mastery"
			end
		end
		if stackOther then
			for _, k in ipairs(GATED_OTHER) do
				if on(k) then
					out[#out + 1] = k
				end
			end
		end
		for _, k in ipairs(INDEPENDENT) do
			if on(k) then
				out[#out + 1] = k
			end
		end
		return out
	end
	local function autoStatus(active)
		if hopDepth > 0 then
			return tr("Hopping server...")
		end
		if tick() < teleportUntil then
			return tr("Teleporting...")
		end
		local char = lp.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			return tr("Waiting for respawn...")
		end
		local now = tick()
		local act = active[1]
		local suffix = act and (" | " .. actLabel(act)) or ""
		if lastMob and now - lastMobT < 1.5 then
			return fmt("Fighting {}", tr(lastMob)) .. suffix
		end
		if lastBoatCF and now - lastBoatT < 1.5 then
			return fmt("Sailing boat to {}", tr(placeName(lastBoatCF))) .. suffix
		end
		if lastMoveCF and now - lastMoveT < 1.0 then
			local find = (lastFind and now - lastFindT < 2) and (" (" .. fmt("find {}", tr(lastFind)) .. ")") or ""
			return fmt("Traveling to {}", tr(placeName(lastMoveCF))) .. find .. suffix
		end
		if not act then
			return tr("Idle")
		end
		if string.sub(act, 1, 10) == "Start Farm" then
			local okQ, quest = pcall(GetQuestTitle)
			if okQ and quest then
				return actLabel(act) .. " | " .. fmt("waiting mob : {}", string.sub(tostring(quest), 1, 50))
			end
			return actLabel(act) .. " | " .. tr("taking quest...")
		end
		return fmt("Running : {}", actLabel(act))
	end
	local function getParent()
		if gethui then
			local ok, ui = pcall(gethui)
			if ok and ui then
				return ui
			end
		end
		local ok, core = pcall(function()
			return game:GetService("CoreGui")
		end)
		if ok and core then
			return core
		end
		return lp:WaitForChild("PlayerGui")
	end
	local parent = getParent()
	for _, n in ipairs({ "BananaCatStatusUI", "TopiHubStatusUI" }) do
		local old = parent:FindFirstChild(n)
		if old then
			old:Destroy()
		end
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "TopiHubStatusUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 999
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = Settings[UI_KEY] == true
	gui.Parent = parent
	local frame = Instance.new("Frame")
	frame.Name = "Main"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, 12)
	frame.Size = UDim2.new(0.9, 0, 0, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundColor3 = BG
	frame.BackgroundTransparency = 0.05
	frame.BorderSizePixel = 0
	frame.Parent = gui
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(480, math.huge)
	sizeLimit.Parent = frame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = PURPLE
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 22)
	padding.PaddingRight = UDim.new(0, 22)
	padding.PaddingTop = UDim.new(0, 14)
	padding.PaddingBottom = UDim.new(0, 14)
	padding.Parent = frame
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = frame
	local function makeLabel(text, color, size, order)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.new(1, 0, 0, 0)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.Font = Enum.Font.GothamBold
		l.Text = text
		l.TextColor3 = color
		l.TextSize = size
		l.TextWrapped = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.LayoutOrder = order
		l.Parent = frame
		return l
	end
	local titleLabel = makeLabel(tr("TopiHub Status"), PURPLE, 20, 1)
	local statusLabel = makeLabel("Status : ...", Color3.fromRGB(255, 255, 255), 18, 2)
	local lastStatus
	local function refresh()
		local active = computeActive()
		local text = (override and tick() < overrideUntil) and tr(override) or autoStatus(active)
		local st = tr("Status") .. " : " .. text
		local title = tr("TopiHub Status")
		if titleLabel.Text ~= title then
			titleLabel.Text = title
		end
		if st ~= lastStatus then
			lastStatus = st
			statusLabel.Text = st
		end
	end
	task.spawn(function()
		while gui.Parent do
			pcall(hookHop)
			pcall(hookMovement)
			pcall(refresh)
			task.wait(0.3)
		end
	end)
	local SectionStatusUI = PageStatusAndServer.CreateSection("TopiHub Status UI")
	SectionStatusUI.CreateToggle({
		Title = "Show TopiHub Status UI",
		Desc = "Show what the script is doing at the top of the screen",
		Default = Settings[UI_KEY] == true,
	}, function(v)
		SaveSettings(UI_KEY, v)
		gui.Enabled = v
	end)
end
SectionStatus = PageStatusAndServer.CreateSection("Status")
TimerLabel = SectionStatus.CreateLabel({ Title = "Timer" })
TimerServerLabel = SectionStatus.CreateLabel({ Title = "Timer Server" })
NextTimerServerLabel = SectionStatus.CreateLabel({ Title = "Next Time Spawn Fist of Darkness or God's Chalice" })
StatusEliteHunter = SectionStatus.CreateLabel({ Title = "Elite" })
StatusTyrant = SectionStatus.CreateLabel({ Title = "Eyes Summon Tyrant" })
StatusKatakuri = SectionStatus.CreateLabel({ Title = "Summon Katakuri" })
Statusspy = SectionStatus.CreateLabel({ Title = "Status SPY" })
StatusMirage = SectionStatus.CreateLabel({ Title = "Mirage" })
StatusPrehistoricIsland = SectionStatus.CreateLabel({ Title = "Prehistoric Island" })
StatusFrozenDimension = SectionStatus.CreateLabel({ Title = "Frozen Dimension" })
StatusMoon = SectionStatus.CreateLabel({ Title = "Moon" })
StatusGear = SectionStatus.CreateLabel({ Title = "Acient One Status" })
SectionServer = PageStatusAndServer.CreateSection("Server")
SectionServer.CreateButton({ Title = "Open Gui Server Browser (Low Player and Ping)" }, function()
	local G = game:GetService("HttpService")
	game:GetService("TeleportService")
	local f, K = game:GetService("Players"), game:GetService("TweenService")
	local R, R, m = f.LocalPlayer, game.PlaceId, syn and syn.request or http_request or request
	if not m then
		warn("[ServerBrowser] Executor does not support http_request")
		return
	end
	if game.CoreGui:FindFirstChild("SB_UI") then
		game.CoreGui.SB_UI:Destroy()
	end
	local E, l, Q =
		{ servers = {}, cursor = nil, finished = false, lastUpdate = 0, pages = 0 },
		{
			CACHE_TIME = 60,
			MAX_SHOW = 50,
			PAGE_DELAY = 5,
			RETRY_MAX = 4,
			RETRY_BASE = 2,
			RETRY_JITTER = 5,
			RATE_COOLDOWN = 30,
		},
		{
			BG = Color3.fromRGB(10, 11, 16),
			SURFACE = Color3.fromRGB(13, 14, 20),
			ROW = Color3.fromRGB(16, 17, 26),
			ROW_HOVER = Color3.fromRGB(20, 22, 35),
			ROW_TOP = Color3.fromRGB(10, 22, 34),
			BORDER = Color3.fromRGB(28, 31, 48),
			BORDER_HOV = Color3.fromRGB(0, 80, 120),
			CYAN = Color3.fromRGB(0, 212, 255),
			CYAN_DIM = Color3.fromRGB(0, 80, 120),
			GREEN = Color3.fromRGB(0, 204, 102),
			GREEN_GLOW = Color3.fromRGB(0, 255, 136),
			AMBER = Color3.fromRGB(255, 170, 0),
			RED = Color3.fromRGB(255, 68, 85),
			TEXT_PRI = Color3.fromRGB(232, 234, 240),
			TEXT_SEC = Color3.fromRGB(80, 90, 120),
			TEXT_DIM = Color3.fromRGB(45, 52, 82),
		}
	local function S(L, d, I)
		local _ = Instance.new(L)
		for L, o in pairs(d or {}) do
			_[L] = o
		end
		if I then
			_.Parent = I
		end
		return _
	end
	local function L(d, I)
		return S("UICorner", { CornerRadius = UDim.new(0, d) }, I)
	end
	local function d(I, _, o, V)
		return S("UIStroke", { Thickness = I, Color = _, Transparency = o or 0 }, V)
	end
	local function I(_, o, V, N, y)
		K:Create(_, TweenInfo.new(V or 0.15, N or Enum.EasingStyle.Quad, y or Enum.EasingDirection.Out), o):Play()
	end
	local function K(_, o, V)
		_.MouseEnter:Connect(function()
			I(_, { BackgroundColor3 = V })
		end)
		_.MouseLeave:Connect(function()
			I(_, { BackgroundColor3 = o })
		end)
	end
	local function _()
		return math.random() * l.RETRY_JITTER
	end
	local o = S(
		"ScreenGui",
		{ Name = "SB_UI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true },
		game.CoreGui
	)
	local V = S(
		"Frame",
		{
			Name = "Window",
			Size = UDim2.new(0, 580, 0, 500),
			Position = UDim2.new(0.5, -290, 0.5, -250),
			BackgroundColor3 = Q.SURFACE,
			BorderSizePixel = 0,
			ClipsDescendants = true,
		},
		o
	)
	L(4, V)
	d(1, Q.BORDER, 0, V)
	do
		local N, y, x
		V.InputBegan:Connect(function(k)
			if k.UserInputType == Enum.UserInputType.MouseButton1 then
				N = true
				y = k.Position
				x = V.Position
			end
		end)
		V.InputEnded:Connect(function(k)
			local P, e = k.UserInputType, Enum.UserInputType.MouseButton1
			if P == e then
				N = false
			end
		end)
		game:GetService("UserInputService").InputChanged:Connect(function(k)
			if N and k.UserInputType == Enum.UserInputType.MouseMovement then
				local N = k.Position - y
				V.Position = UDim2.new(x.X.Scale, x.X.Offset + N.X, x.Y.Scale, x.Y.Offset + N.Y)
			end
		end)
	end
	f = S("Frame", { Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = Q.BG, BorderSizePixel = 0 }, V)
	S(
		"TextLabel",
		{
			Size = UDim2.new(0, 300, 0, 18),
			Position = UDim2.new(0, 18, 0, 9),
			BackgroundTransparency = 1,
			Text = "SERVER BROWSER",
			TextColor3 = Q.TEXT_PRI,
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
		},
		f
	)
	S(
		"TextLabel",
		{
			Size = UDim2.new(0, 360, 0, 14),
			Position = UDim2.new(0, 18, 0, 30),
			BackgroundTransparency = 1,
			Text = "CACHE PAGE \194\183 LOAD MORE \194\183 LOWEST PLAYER / PING",
			TextColor3 = Q.TEXT_DIM,
			Font = Enum.Font.Gotham,
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Left,
		},
		f
	)
	local N = S(
		"TextButton",
		{
			Size = UDim2.new(0, 28, 0, 28),
			Position = UDim2.new(1, -42, 0, 12),
			BackgroundColor3 = Color3.fromRGB(26, 13, 13),
			BorderSizePixel = 0,
			Text = "X",
			TextColor3 = Q.RED,
			Font = Enum.Font.GothamBold,
			TextSize = 11,
		},
		f
	)
	L(3, N)
	K(N, Color3.fromRGB(26, 13, 13), Color3.fromRGB(60, 20, 20))
	N.MouseButton1Click:Connect(function()
		o:Destroy()
	end)
	f = S(
		"Frame",
		{
			Size = UDim2.new(1, 0, 0, 42),
			Position = UDim2.new(0, 0, 0, 52),
			BackgroundColor3 = Color3.fromRGB(11, 12, 17),
			BorderSizePixel = 0,
		},
		V
	)
	local o = S(
		"Frame",
		{
			Size = UDim2.new(0, 6, 0, 6),
			Position = UDim2.new(0, 14, 0.5, -3),
			BackgroundColor3 = Q.TEXT_DIM,
			BorderSizePixel = 0,
		},
		f
	)
	L(99, o)
	local N, y =
		S(
			"TextLabel",
			{
				Size = UDim2.new(1, -300, 1, 0),
				Position = UDim2.new(0, 26, 0, 0),
				BackgroundTransparency = 1,
				Text = "READY",
				TextColor3 = Q.TEXT_SEC,
				Font = Enum.Font.Gotham,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Left,
			},
			f
		),
		S(
			"TextButton",
			{
				Size = UDim2.new(0, 82, 0, 26),
				Position = UDim2.new(1, -270, 0.5, -13),
				BackgroundColor3 = Color3.fromRGB(14, 22, 40),
				BorderSizePixel = 0,
				Text = "REFRESH",
				TextColor3 = Color3.fromRGB(100, 140, 200),
				Font = Enum.Font.GothamBold,
				TextSize = 10,
			},
			f
		)
	L(3, y)
	K(y, Color3.fromRGB(14, 22, 40), Color3.fromRGB(10, 30, 55))
	local x = S(
		"TextButton",
		{
			Size = UDim2.new(0, 82, 0, 26),
			Position = UDim2.new(1, -182, 0.5, -13),
			BackgroundColor3 = Color3.fromRGB(16, 32, 24),
			BorderSizePixel = 0,
			Text = "LOAD MORE",
			TextColor3 = Q.GREEN,
			Font = Enum.Font.GothamBold,
			TextSize = 10,
		},
		f
	)
	L(3, x)
	K(x, Color3.fromRGB(16, 32, 24), Color3.fromRGB(10, 48, 28))
	local k = S(
		"TextButton",
		{
			Size = UDim2.new(0, 82, 0, 26),
			Position = UDim2.new(1, -94, 0.5, -13),
			BackgroundColor3 = Color3.fromRGB(38, 18, 18),
			BorderSizePixel = 0,
			Text = "RESET",
			TextColor3 = Q.RED,
			Font = Enum.Font.GothamBold,
			TextSize = 10,
		},
		f
	)
	L(3, k)
	K(k, Color3.fromRGB(38, 18, 18), Color3.fromRGB(60, 20, 20))
	local P = S(
		"Frame",
		{
			Size = UDim2.new(1, 0, 0, 24),
			Position = UDim2.new(0, 0, 0, 94),
			BackgroundColor3 = Color3.fromRGB(11, 12, 17),
			BorderSizePixel = 0,
		},
		V
	)
	local function e(Y, H, B)
		S(
			"TextLabel",
			{
				Size = UDim2.new(0, B, 1, 0),
				Position = UDim2.new(0, H, 0, 0),
				BackgroundTransparency = 1,
				Text = Y,
				TextColor3 = Q.TEXT_DIM,
				Font = Enum.Font.GothamBold,
				TextSize = 9,
				TextXAlignment = Enum.TextXAlignment.Left,
			},
			P
		)
	end
	e("#", 14, 28)
	e("JOB ID", 42, 170)
	e("PLAYERS", 220, 80)
	e("PING", 310, 60)
	local P = S(
		"ScrollingFrame",
		{
			Size = UDim2.new(1, -8, 1, -172),
			Position = UDim2.new(0, 4, 0, 118),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = Q.CYAN_DIM,
			CanvasSize = UDim2.new(0, 0, 0, 0),
		},
		V
	)
	local e = S("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, P)
	S(
		"UIPadding",
		{
			PaddingTop = UDim.new(0, 6),
			PaddingLeft = UDim.new(0, 4),
			PaddingRight = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 6),
		},
		P
	)
	f = S(
		"Frame",
		{
			Size = UDim2.new(1, 0, 0, 30),
			Position = UDim2.new(0, 0, 1, -30),
			BackgroundColor3 = Color3.fromRGB(10, 11, 15),
			BorderSizePixel = 0,
		},
		V
	)
	local Y, H, B =
		S(
			"TextLabel",
			{
				Size = UDim2.new(0.5, 0, 1, 0),
				Position = UDim2.new(0, 14, 0, 0),
				BackgroundTransparency = 1,
				Text = "PLACE \194\183 " .. tostring(R),
				TextColor3 = Q.TEXT_DIM,
				Font = Enum.Font.Gotham,
				TextSize = 9,
				TextXAlignment = Enum.TextXAlignment.Left,
			},
			f
		),
		S(
			"TextLabel",
			{
				Size = UDim2.new(0.5, -14, 1, 0),
				Position = UDim2.new(0.5, 0, 0, 0),
				BackgroundTransparency = 1,
				Text = "SHOWING 0 / 0",
				TextColor3 = Q.TEXT_DIM,
				Font = Enum.Font.Gotham,
				TextSize = 9,
				TextXAlignment = Enum.TextXAlignment.Right,
			},
			f
		),
		S(
			"Frame",
			{
				Size = UDim2.new(1, 0, 1, -52),
				Position = UDim2.new(0, 0, 0, 52),
				BackgroundColor3 = Q.SURFACE,
				BackgroundTransparency = 0.05,
				ZIndex = 20,
				Visible = false,
			},
			V
		)
	local f, Z =
		S(
			"TextLabel",
			{
				Size = UDim2.new(1, -20, 0, 36),
				Position = UDim2.new(0, 10, 0.5, 10),
				BackgroundTransparency = 1,
				Text = "SCANNING SERVERS...",
				TextColor3 = Q.CYAN,
				Font = Enum.Font.GothamBold,
				TextSize = 10,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextWrapped = true,
				ZIndex = 21,
			},
			B
		),
		S(
			"Frame",
			{
				Size = UDim2.new(1, -8, 0, 28),
				Position = UDim2.new(0, 4, 0, 118),
				BackgroundColor3 = Color3.fromRGB(38, 24, 6),
				BorderSizePixel = 0,
				ZIndex = 15,
				Visible = false,
			},
			V
		)
	L(3, Z)
	d(1, Q.AMBER, 0.4, Z)
	local C = S(
		"TextLabel",
		{
			Size = UDim2.new(1, -12, 1, 0),
			Position = UDim2.new(0, 6, 0, 0),
			BackgroundTransparency = 1,
			Text = "\226\143\179 429 RATE LIMITED \226\128\148 WAITING...",
			TextColor3 = Q.AMBER,
			Font = Enum.Font.GothamBold,
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 16,
		},
		Z
	)
	local function J(F)
		C.Text = F
		Z.Visible = true
		P.Position = UDim2.new(0, 4, 0, 150)
		P.Size = UDim2.new(1, -8, 1, -204)
	end
	local function F()
		Z.Visible = false
		P.Position = UDim2.new(0, 4, 0, 118)
		P.Size = UDim2.new(1, -8, 1, -172)
	end
	local q = S(
		"Frame",
		{
			Size = UDim2.new(0, 360, 0, 36),
			Position = UDim2.new(0.5, -180, 1, -50),
			BackgroundColor3 = Color3.fromRGB(10, 26, 40),
			BorderSizePixel = 0,
			ZIndex = 30,
			Visible = false,
		},
		V
	)
	L(3, q)
	local V = S(
		"TextLabel",
		{
			Size = UDim2.new(1, -12, 1, 0),
			Position = UDim2.new(0, 6, 0, 0),
			BackgroundTransparency = 1,
			Text = "READY",
			TextColor3 = Q.CYAN,
			Font = Enum.Font.GothamBold,
			TextSize = 10,
			TextWrapped = true,
			ZIndex = 31,
		},
		q
	)
	local c
	local function D(r, n)
		if c then
			task.cancel(c)
		end
		V.Text = r
		V.TextColor3 = n or Q.CYAN
		q.Visible = true
		c = task.delay(3.5, function()
			q.Visible = false
		end)
	end
	local function V(q, c)
		N.Text = q
		o.BackgroundColor3 = c or Q.TEXT_DIM
	end
	local function o(N)
		return ({
			RATE_LIMIT = "429 RATE LIMITED \226\128\148 TOO MANY REQUESTS",
			FORBIDDEN = "403 FORBIDDEN \226\128\148 ACCESS BLOCKED",
			UNAUTHORIZED = "401 UNAUTHORIZED",
			SERVER_ERROR = "5xx ROBLOX SERVER ERROR",
			NETWORK_ERROR = "NETWORK / EXECUTOR ERROR",
			INVALID_JSON = "INVALID JSON RESPONSE",
			EMPTY_BODY = "EMPTY RESPONSE BODY",
		})[N] or "REQUEST FAILED: " .. tostring(N)
	end
	local function N(q, c)
		local r = 0
		for n = 0, l.RETRY_MAX, 1 do repeat
			local u, W = pcall(function()
				return m({
					Url = q,
					Method = "GET",
					Headers = { ["User-Agent"] = "Mozilla/5.0", Accept = "application/json" },
				})
			end)
			if not u or not W then
				return nil, "NETWORK_ERROR"
			end
			u = W.StatusCode or W.Status or 0
			if u == 429 then
				r = r + (1)
				if n >= l.RETRY_MAX then
					return nil, "RATE_LIMIT"
				end
				local m = (function() if r >= 2 then return l.RATE_COOLDOWN + _() else return math.pow(l.RETRY_BASE, n + 1) + _() end end)()
				local _ = string.format(
					"\226\143\179 429 RATE LIMITED \226\128\148 WAITING %.0fs THEN RETRYING (%d/%d)",
					m,
					n + 1,
					l.RETRY_MAX
				)
				if c then
					J(_)
					B.Visible = false
				else
					B.Visible = true
					f.Text = _
				end
				V("RATE LIMITED \226\128\148 WAITING " .. math.floor(m) .. "s", Q.AMBER)
				D(string.format("\226\143\179 429 \226\128\148 RETRYING IN %.0fs", m), Q.AMBER)
				warn(
					string.format(
						"[ServerBrowser] 429 \226\128\148 waiting %.1fs (attempt %d/%d)",
						m,
						n + 1,
						l.RETRY_MAX
					)
				)
				local _ = math.floor(m)
				task.spawn(function()
					while _ > 0 do
						task.wait(1)
						_ = _ - (1)
						local q = string.format(
							"\226\143\179 429 RATE LIMITED \226\128\148 %.0fs REMAINING (%d/%d)",
							_,
							n + 1,
							l.RETRY_MAX
						)
						if c then
							if Z.Visible then
								C.Text = q
							end
						elseif B.Visible then
							f.Text = q
						end
					end
				end)
				task.wait(m)
				if c then
					F()
				end
				break
			end
			if u == 403 then
				return nil, "FORBIDDEN"
			end
			if u == 401 then
				return nil, "UNAUTHORIZED"
			end
			if u >= 500 then
				return nil, "SERVER_ERROR"
			end
			if u ~= 200 and u ~= 0 then
				return nil, "HTTP_" .. tostring(u)
			end
			if not W.Body or W.Body == "" then
				return nil, "EMPTY_BODY"
			end
			local m, _ = pcall(G.JSONDecode, G, W.Body)
			if not m or not _ then
				return nil, "INVALID_JSON"
			end
			return _, nil
		until true end
		return nil, "RATE_LIMIT"
	end
	local function m()
		for _, _ in ipairs(P:GetChildren()) do
			if _:IsA("Frame") then
				_:Destroy()
			end
		end
	end
	local function _()
		table.sort(E.servers, function(Z, C)
			local q, c = Z.playing or 999, C.playing or 999
			if q ~= c then
				return q < c
			end
			return (Z.ping or 999) < (C.ping or 999)
		end)
	end
	local function Z(C)
		if C < 100 then
			return Q.GREEN_GLOW
		elseif C < 200 then
			return Q.AMBER
		else
			return Q.RED
		end
	end
	local function C(q)
		if q > 0.8 then
			return Q.RED
		elseif q > 0.5 then
			return Q.AMBER
		else
			return Q.CYAN
		end
	end
	local function q(c, r)
		local n = r == 1
		local u = n and Q.ROW_TOP or Q.ROW
		local W =
			S("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = u, BorderSizePixel = 0, LayoutOrder = r }, P)
		L(3, W)
		local O = d(1, n and Q.CYAN_DIM or Q.BORDER, 0, W)
		W.MouseEnter:Connect(function()
			I(W, { BackgroundColor3 = Q.ROW_HOVER })
			I(O, { Color = Q.BORDER_HOV })
		end)
		W.MouseLeave:Connect(function()
			I(W, { BackgroundColor3 = u })
			I(O, { Color = n and Q.CYAN_DIM or Q.BORDER })
		end)
		S(
			"TextLabel",
			{
				Size = UDim2.new(0, 28, 1, 0),
				Position = UDim2.new(0, 10, 0, 0),
				BackgroundTransparency = 1,
				Text = string.format("%02d", r),
				TextColor3 = n and Q.CYAN or Q.TEXT_DIM,
				Font = Enum.Font.GothamBold,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Left,
			},
			W
		)
		S(
			"TextLabel",
			{
				Size = UDim2.new(0, 160, 0, 14),
				Position = UDim2.new(0, 44, 0, 8),
				BackgroundTransparency = 1,
				Text = tostring(c.id):sub(1, 18) .. "...",
				TextColor3 = Color3.fromRGB(60, 75, 110),
				Font = Enum.Font.Code,
				TextSize = 10,
				TextXAlignment = Enum.TextXAlignment.Left,
			},
			W
		)
		local d, I = c.playing or 0, c.maxPlayers or 20
		r = d / math.max(I, 1)
		S(
			"TextLabel",
			{
				Size = UDim2.new(0, 80, 0, 14),
				Position = UDim2.new(0, 44, 0, 26),
				BackgroundTransparency = 1,
				Text = d .. "/" .. I .. " players",
				TextColor3 = Q.TEXT_DIM,
				Font = Enum.Font.Gotham,
				TextSize = 9,
				TextXAlignment = Enum.TextXAlignment.Left,
			},
			W
		)
		S(
			"TextLabel",
			{
				Size = UDim2.new(0, 50, 0, 20),
				Position = UDim2.new(0, 210, 0, 4),
				BackgroundTransparency = 1,
				Text = tostring(d),
				TextColor3 = Q.TEXT_PRI,
				Font = Enum.Font.GothamBold,
				TextSize = 15,
				TextXAlignment = Enum.TextXAlignment.Left,
			},
			W
		)
		d = S(
			"Frame",
			{
				Size = UDim2.new(0, 50, 0, 2),
				Position = UDim2.new(0, 210, 0, 28),
				BackgroundColor3 = Color3.fromRGB(22, 24, 36),
				BorderSizePixel = 0,
			},
			W
		)
		L(1, d)
		L(
			1,
			S(
				"Frame",
				{ Size = UDim2.new(math.clamp(r, 0, 1), 0, 1, 0), BackgroundColor3 = C(r), BorderSizePixel = 0 },
				d
			)
		)
		d = c.ping or 999
		S(
			"TextLabel",
			{
				Size = UDim2.new(0, 55, 1, 0),
				Position = UDim2.new(0, 278, 0, 0),
				BackgroundTransparency = 1,
				Text = d .. "ms",
				TextColor3 = Z(d),
				Font = Enum.Font.GothamBold,
				TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Left,
			},
			W
		)
		d = S(
			"TextButton",
			{
				Size = UDim2.new(0, 72, 0, 28),
				Position = UDim2.new(1, -82, 0.5, -14),
				BackgroundColor3 = Color3.fromRGB(10, 30, 18),
				BorderSizePixel = 0,
				Text = "JOIN",
				TextColor3 = Q.GREEN,
				Font = Enum.Font.GothamBold,
				TextSize = 10,
			},
			W
		)
		L(3, d)
		K(d, Color3.fromRGB(10, 30, 18), Color3.fromRGB(8, 44, 24))
		d.MouseButton1Click:Connect(function()
			D("TELEPORTING TO " .. tostring(c.id):sub(1, 16) .. "...", Q.CYAN)
			local K, S = pcall(function()
				game:GetService("ReplicatedStorage").__ServerBrowser:InvokeServer("teleport", c.id)
			end)
			if not K then
				D("TELEPORT FAILED: " .. tostring(S), Q.RED)
				V("TELEPORT FAILED", Q.RED)
			end
		end)
	end
	local function K()
		m()
		_()
		local S = #E.servers
		local L = math.min(S, l.MAX_SHOW)
		for d = 1, L, 1 do
			q(E.servers[d], d)
		end
		P.CanvasSize = UDim2.new(0, 0, 0, e.AbsoluteContentSize.Y + 16)
		H.Text = "SHOWING " .. L .. " / " .. S
		Y.Text = "PLACE \194\183 " .. tostring(R) .. " \194\183 PAGE " .. tostring(E.pages)
		if E.finished then
			V("CACHE DONE \226\128\148 " .. S .. " SERVERS", Q.GREEN_GLOW)
		else
			V("CACHE SAVED \226\128\148 " .. S .. " SERVERS \226\128\148 PAGE " .. E.pages, Q.CYAN)
		end
	end
	local function S()
		E.servers = {}
		E.cursor = nil
		E.finished = false
		E.lastUpdate = 0
		E.pages = 0
		F()
		m()
		H.Text = "SHOWING 0 / 0"
		Y.Text = "PLACE \194\183 " .. tostring(R)
		V("CACHE RESET", Q.RED)
		D("CACHE RESET", Q.RED)
	end
	local m = false
	local function L(d, I)
		if m then
			return
		end
		m = true
		if I then
			S()
		end
		y.Active = false
		x.Active = false
		k.Active = false
		y.Text = "LOADING"
		x.Text = "WAIT"
		local _, P = 0
		repeat
			if E.finished then
				break
			end
			_ = _ + (1)
			E.pages = E.pages + 1
			I = #E.servers > 0
			if I then
				B.Visible = false
			else
				B.Visible = true
				f.Text = "SCANNING PAGE " .. E.pages .. "\226\128\166"
			end
			V("PAGE " .. E.pages .. " \226\128\148 " .. #E.servers .. " FOUND", Q.AMBER)
			local e = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(R)
			local R, Y = N((function() if E.cursor then return e .. "&cursor=" .. G:UrlEncode(E.cursor) else return e end end)(), I)
			if not R then
				e = o(Y)
				if not I then
					f.Text = e
				end
				V(e, Q.RED)
				D(e, Q.RED)
				warn("[ServerBrowser] " .. e .. " | Page: " .. E.pages)
				P = Y
				break
			end
			for G, G in ipairs(R.data or {}) do
				if G.id and G.id ~= game.JobId then
					e, Y = G.playing or 0, G.maxPlayers or 0
					if Y == 0 or e < Y then
						table.insert(E.servers, G)
					end
				end
			end
			E.cursor = R.nextPageCursor
			E.lastUpdate = tick()
			if not E.cursor or E.cursor == "" then
				E.finished = true
				E.cursor = nil
			end
			if not E.finished and _ < d then
				R = string.format("PAGE %d DONE \226\128\148 WAITING %.1fs\226\128\166", E.pages, l.PAGE_DELAY)
				if #E.servers > 0 then
					K()
			
