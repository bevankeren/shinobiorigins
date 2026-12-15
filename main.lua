-- ============================================================================
-- FLUFFY (SHINOBI ORIGINS) — 01 CORE STATE, LOADER, BLINK ADAPTER & TRAVEL
-- ============================================================================
if not game:IsLoaded() then
	pcall(function() game.Loaded:Wait() end)
end

-- Unload previous instance cleanly on re-execute
do
	local e = type(getgenv) == "function" and getgenv() or _G
	local seenPrev = {}
	for _, envTbl in ipairs({ e, _G, shared }) do
		if type(envTbl) == "table" then
			local prev = rawget(envTbl, "__FluffyShinobiOriginsCtx") or rawget(envTbl, "ClientCtx")
			if type(prev) == "table" and not seenPrev[prev] then
				seenPrev[prev] = true
				local unloadFn = prev.Unload or prev.unload
				if type(unloadFn) == "function" and prev.Unloaded ~= true then
					pcall(unloadFn, { isReexec = true })
					task.wait(0.05)
				end
				if prev.Unloaded ~= true then
					prev.Unloading = true
					prev.Unloaded = true
					for _, th in ipairs(prev.Threads or {}) do pcall(task.cancel, th) end
					for _, fn in ipairs(prev.Cleanups or {}) do pcall(fn) end
					for _, conn in ipairs(prev.Connections or {}) do pcall(function() conn:Disconnect() end) end
				end
			end
		end
	end
end

local ENV = (type(getgenv) == "function" and getgenv()) or _G
local EPOCH = (tonumber(ENV.__FluffyShinobiOriginsEpoch) or 0) + 1
ENV.__FluffyShinobiOriginsEpoch = EPOCH
if type(setthreadidentity) == "function" then
	pcall(setthreadidentity, 8)
end

local Players               = game:GetService("Players")
local RunService            = game:GetService("RunService")
local Workspace             = game:GetService("Workspace")
local ReplicatedStorage     = game:GetService("ReplicatedStorage")
local UserInputService      = game:GetService("UserInputService")
local Lighting              = game:GetService("Lighting")
local HttpService           = game:GetService("HttpService")
local CollectionService     = game:GetService("CollectionService")
local TeleportService       = game:GetService("TeleportService")
local Stats                 = game:GetService("Stats")
local CoreGui               = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	LocalPlayer = Players.LocalPlayer
end
if not LocalPlayer:FindFirstChild("PlayerGui") then
	pcall(function() LocalPlayer:WaitForChild("PlayerGui", 5) end)
end

-- Clean orphaned Fluffy / UI overlays across gethui(), CoreGui & PlayerGui
do
	local names = {
		ClientRadarGui = true,
		ClientChatLoggerGui = true,
		ClientLowPowerOverlay = true,
		FluffyVersionWarning = true,
		ShinobiEspGui = true,
	}
	local roots = {}
	if type(gethui) == "function" then
		local okH, hui = pcall(gethui)
		if okH and hui then roots[#roots + 1] = hui end
	end
	roots[#roots + 1] = CoreGui
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	if pg then roots[#roots + 1] = pg end
	for _, root in ipairs(roots) do
		if root then
			for _, ch in ipairs(root:GetChildren()) do
				if names[ch.Name] then
					pcall(function() ch:Destroy() end)
				elseif ch:IsA("ScreenGui") and (
					ch:GetAttribute("FluffyOwner") == "ShinobiOrigins"
					or ch.Name == "BeverlyLib"
					or ch.Name == "Obsidian"
					or ch.Name == "ObsidianOverlay"
					or ch.Name == "ObsidianLoading"
				) then
					pcall(function() ch:Destroy() end)
				end
			end
		end
	end
end

-- ============================================================================
-- VERSION GUARD (VERIFIED PLACE & BUILD SAFETY)
-- Verified live on GaringKriuks @ Shinobi Origins [RELEASE] (2026-12-15, Patch v86)
-- ============================================================================
local SUPPORTED_PLACE_VERSIONS = {
	[134359460940511] = { name = "Shinobi Origins [RELEASE]", gameId = 10773435967, version = 86 },
}

local BUILD_VERIFIED = false
do
	local entry = SUPPORTED_PLACE_VERSIONS[game.PlaceId]
	BUILD_VERIFIED = (entry ~= nil and entry.version ~= nil and game.PlaceVersion == entry.version)
	if not BUILD_VERIFIED then
		warn(("[Fluffy ShinobiOrigins] Build version mismatch: PlaceId=%s PlaceVersion=%s (expected 134359460940511 v86)"):format(
			tostring(game.PlaceId), tostring(game.PlaceVersion)
		))
	end
end

-- ============================================================================
-- VERIFIED SERVER LIMITS & STAFF METADATA (Build PlaceVersion 86)
-- Provenance: ReplicatedStorage.shared.config.anticheat & admin_roles
-- ============================================================================
local AC_LIMITS = {
	buildVersion = 86,
	autoban = { enabled = false, kicks = 3, windowHours = 24, strongKicks = 2, strongWindowHours = 720 },
	reach = { flagStuds = 20 },
	npcFar = { flagStuds = 30 },
	movement = {
		sampleSeconds = 0.1,
		rate = 90,
		burst = 200,
		safeGlideDefault = 75,
		safeGlideMax = 84,
		lowHoverMax = 10,
		castStillStuds = 12,
		flySeconds = 4,
		groundStuds = 12,
		noclipThickness = 0.6,
		kickAfter = 5,
		kickWindow = 60,
	},
	chakra = { enforce = true, chargeMove = 8, chargeCheckSeconds = 0.25 },
	cooldown = { enforce = true, latency = 0.35, slack = 0.1 },
	spam = { enforce = true, rate = 20, safeRate = 16, burst = 40, aimRate = 30, aimSafeRate = 24, floodPerSecond = 100 },
	perfectBlock = { sample = 10, reflex = 9, humanReaction = 0.15, safeMinReaction = 0.165, offSeconds = 60 },
	farm = { missionsPerHour = 90, safeMissionsPerHour = 82, nonstopHours = 6, safeHours = 5.5, breakMinutes = 10 },
}

local STAFF_META = {
	buildVersion = 85,
	groupId = 175661976,
	devRank = 250,
	developers = { [1783226619] = true },
	seededStaff = { [1853407341] = true },
	permsAttribute = "admin_perms",
	viewAsAttribute = "admin_view_as",
}

-- ============================================================================
-- LOAD BEVERLYLIB (OBSIDIAN-PLATINUM), THEMEMANAGER & SAVEMANAGER
-- ============================================================================
local Library, ThemeManager, SaveManager
do
	local LIB_REPO = "https://raw.githubusercontent.com/bevankeren/BeverlyLIB/refs/heads/main/"
	local LIB_PIN  = "https://raw.githubusercontent.com/bevankeren/BeverlyLIB/b2dc65c/"
	local LIB_REV  = "b2dc65c"
	local LIB_URL  = LIB_REPO .. "Library.lua?v=" .. LIB_REV
	local TM_URL   = LIB_REPO .. "addons/ThemeManager.lua?v=" .. LIB_REV
	local SM_URL   = LIB_REPO .. "addons/SaveManager.lua?v=" .. LIB_REV

	if type(_G.__ClientUISrcCacheByUrl) ~= "table" then
		_G.__ClientUISrcCacheByUrl = {}
	end
	local urlCache = _G.__ClientUISrcCacheByUrl

	local function safeFetchCode(url, fallbackPath)
		if type(urlCache[url]) == "string" and #urlCache[url] > 200 then
			return urlCache[url]
		end
		local ok, src = pcall(function() return game:HttpGet(url) end)
		if ok and type(src) == "string" and #src > 200 then
			urlCache[url] = src
			return src
		end
		if fallbackPath and type(isfile) == "function" and type(readfile) == "function" then
			local okF, ex = pcall(isfile, fallbackPath)
			if okF and ex then
				local okR, raw = pcall(readfile, fallbackPath)
				if okR and type(raw) == "string" and #raw > 200 then
					return raw
				end
			end
		end
		return nil
	end

	local libSrc = safeFetchCode(LIB_URL, "ClientUI/Library.lua")
	if type(libSrc) == "string" and not libSrc:find("ObsidianOverlay", 1, true) then
		local pinSrc = safeFetchCode(LIB_PIN .. "Library.lua", nil)
		if type(pinSrc) == "string" and #pinSrc > 200 then
			libSrc = pinSrc
		end
	end
	assert(libSrc, "[Fluffy ShinobiOrigins] Failed to load BeverlyLIB Library.lua")
	Library = loadstring(libSrc)()
	assert(type(Library) == "table", "[Fluffy ShinobiOrigins] UI Library returned invalid table")

	local tmSrc = safeFetchCode(TM_URL, "ClientUI/addons/ThemeManager.lua")
	if tmSrc then
		local okTm, mod = pcall(function() return loadstring(tmSrc)() end)
		if okTm and type(mod) == "table" then ThemeManager = mod end
	end

	local smSrc = safeFetchCode(SM_URL, "ClientUI/addons/SaveManager.lua")
	if smSrc then
		local okSm, mod = pcall(function() return loadstring(smSrc)() end)
		if okSm and type(mod) == "table" then SaveManager = mod end
	end
end

-- ============================================================================
-- SHARED CLIENT CONTEXT & CONFIGURATION TABLE
-- ============================================================================
local ClientCtx = {
	Version        = "1.5",
	Edition        = "Premium", -- "Premium" (main.lua) | "Free" (main_free.lua)
	AllowInstaKill = true,      -- Automatically forced false in main_free.lua
	BuildVerified  = BUILD_VERIFIED,
	Epoch          = EPOCH,
	Unloading      = false,
	Unloaded       = false,
	Connections    = {},
	Threads        = {},
	Cleanups       = {},
	Toggles        = {},
	Library        = Library,
	ThemeManager   = ThemeManager,
	SaveManager    = SaveManager,
	Window         = nil,
	AC_LIMITS      = AC_LIMITS,
	STAFF_META     = STAFF_META,
	ACStats        = {
		pullbacks      = 0,
		msgTimestamps  = {},
		aimTimestamps  = {},
		msgPerSec      = 0,
		missionsHourTs = {},
		missionsPerHr  = 0,
		sessionStart   = os.clock(),
		inBreakUntil   = 0,
		effectiveSpeed = AC_LIMITS.movement.safeGlideDefault,
	},
}

local S = {
	version = ClientCtx.Version,
	farm = {
		enabled       = false,
		mode          = "Mission Mobs", -- "Mission Mobs" | "Nearest Enemy" | "Training Posts" | "Selected Mob"
		selectedMob   = "rogue_ninja",
		maxRange      = 240,
		positionMode  = "Behind",       -- "Behind" | "Orbit" | "Front"
		attackDist    = 3.5,
		attachSpeed   = 75,
		orbitSpeed    = 2.6,
		autoM1        = true,
		autoEquip     = "weapon",       -- "weapon" | "fists" | "off"
		autoJutsu     = true,
		jutsuSlots    = { ["1"] = true, ["2"] = true, ["3"] = true, ["4"] = true, ["5"] = true, ["6"] = true, ["7"] = true, ["8"] = true, ["9"] = true },
		autoChakra    = true,
		chakraMinPct  = 35,
		autoMode      = false,
		mobPull       = false,          -- Groups netOwner mission mobs into melee range
		physicsFinish = false,          -- Premium gated Insta-Kill: requires verified netOwner + HP threshold + damage share
		instaKillHpPct = 99,            -- Trigger Insta-Kill when target HP% <= this threshold (99% = after 1st hit)
	},
	level = {
		enabled          = false,
		targetLevel      = 100,
		priority         = "Optimal XP/hr", -- "Optimal XP/hr" | "Special 2x First" | "Boss Missions"
		positionMode     = "Behind",
		attackDist       = 3.5,
		attachSpeed      = 75,
		orbitSpeed       = 2.6,
		autoParryLock    = true,
		autoRepeat       = true,
		autoStats        = "Off",           -- "Off" | "Balanced" | "Taijutsu" | "Ninjutsu" | "Weapon" | "Defense" | "Chakra"
		autoRankExam     = false,
		maxMissionsPerHr = 82,
		afkBreakEnabled  = true,
	},
	boss = {
		enabled       = false,
		selected      = { Kisumo = true, Zaruto = true, Zabuzo = true, Hidano = true, Harashi = true, Orochimura = true },
		autoBossQuest = true,
		minShare      = 0.05,
		avoidCrowded  = true,
		crowdMaxPlrs  = 1,
		positionMode  = "Behind",
		attackDist    = 4.2,
		kuromuEnabled = false,
		kuromuAwaken  = false,
	},
	parry = {
		enabled          = false,
		mode             = "Smart (Block+Dodge)", -- "Smart (Block+Dodge)" | "Block Only"
		humanizer        = true,                  -- Prevents 9/10 < 0.15s PERFECT_BLOCK bot streak
		minReactionMs    = 165,
		maxReactionMs    = 225,
		faceAttacker     = true,
		range            = 26,
	},
	missions = {
		enabled     = false,
		ranks       = { F = true, E = true, D = true, C = true, B = true, A = true, S = true },
		includeSpec = true,
		autoRepeat  = true,
		autoCollect = true,
	},
	world = {
		autoRedeemCodes = false,
		autoClaimDaily  = false,
		autoClaimFree   = false,
		spinKind        = "bloodline",            -- "bloodline" | "element"
		spinSlot        = 1,
		spinTargetTier  = "legendary",            -- "epic" | "legendary" | "mythic"
		spinEnabled     = false,
		autoBuyRamen    = false,
		ramenMinCount   = 3,
	},
	travel = {
		glideSpeed  = 75, -- Safe sustained speed below server rate=90
		lowHover    = 6,  -- <= 10 studs above solid ground (below ground_studs=12)
		selectedLair = "hidan",
	},
	player = {
		autoRamen    = true,
		ramenHpPct   = 55,
		autoSub      = false, -- Auto Substitution (Blink substitute(Vector3), 35s CD) when stunned/ragdolled
		idleChakra   = false,
		antiAfk      = true,
		customFov    = false,
		fov          = 70,
		unlockZoom   = true,
		fullbright   = false,
		noFog        = false,
	},
	guard = {
		staffGuard      = true,
		staffAction     = "Pause", -- "Pause" | "Hop" | "Notify"
		playerProximity = false,
		proximityRange  = 80,
		webhookEnabled  = false,
		webhookUrl      = "",
	},
	esp = {
		enabled       = false,
		players       = true,
		bosses        = true,
		questEnemies  = true,
		instaKillNet  = false,          -- Green highlight + tag on mobs/bosses where client is NetworkOwner
		questGivers   = false,
		trainingPosts = false,
		maxDistance   = 2500,
	},
	hud = {
		radar      = false,
		chatLogger = false,
	},
	perf = {
		lowPower  = false,
		fpsCap    = 0,
		disable3d = false,
	},
	ui = {
		hideName   = false,
		autoReexec = false,
		theme      = "Default",
	},
}
ClientCtx.S = S
ENV.__FluffyShinobiOriginsCtx = ClientCtx
ENV.ClientCtx = ClientCtx
_G.ClientCtx = ClientCtx
shared.ClientCtx = ClientCtx

-- ============================================================================
-- LIFECYCLE, THEME & NOTIFICATIONS
-- ============================================================================
local function isAliveEpoch()
	return (not ClientCtx.Unloading) and (not ClientCtx.Unloaded) and ENV.__FluffyShinobiOriginsEpoch == EPOCH
end
ClientCtx.isAliveEpoch = isAliveEpoch

local function regConn(conn)
	if conn then table.insert(ClientCtx.Connections, conn) end
	return conn
end
ClientCtx.regConn = regConn

local function regTask(th)
	if th then table.insert(ClientCtx.Threads, th) end
	return th
end
ClientCtx.regTask = regTask

local function spawnLoop(name, fn)
	local th = task.spawn(function()
		while isAliveEpoch() do
			local ok, err = pcall(fn)
			if not ok then
				warn(("[Fluffy ShinobiOrigins][%s] %s"):format(tostring(name), tostring(err)))
				task.wait(0.5)
			end
		end
	end)
	return regTask(th)
end
ClientCtx.spawnLoop = spawnLoop

local function getSchemeColor(key, fallback)
	if Library and type(Library.GetSchemeColor) == "function" then
		local ok, col = pcall(Library.GetSchemeColor, Library, key)
		if ok and typeof(col) == "Color3" then return col end
	end
	return fallback
end
ClientCtx.getSchemeColor = getSchemeColor

local function notify(title, text, dur)
	if not isAliveEpoch() then return end
	if Library and type(Library.Notify) == "function" then
		pcall(Library.Notify, Library, {
			Title = tostring(title or "Fluffy"),
			Description = tostring(text or ""),
			Time = tonumber(dur) or 3.5,
		})
	end
end
ClientCtx.notify = notify

local function getPingMs()
	local best = 0
	local ok1, np = pcall(function() return LocalPlayer:GetNetworkPing() * 1000 end)
	if ok1 and type(np) == "number" and np > 0 and np < 2000 then best = np end
	local ok2, dp = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
	if ok2 and type(dp) == "number" and dp > 0 and dp < 2000 then
		best = best > 0 and ((best + dp) * 0.5) or dp
	end
	return math.floor(best + 0.5)
end
ClientCtx.getPingMs = getPingMs

-- ============================================================================
-- SHINOBI ORIGINS MODULE & BLINK RATE-LIMITED ADAPTER (SO)
-- Never re-initializes _G._BLINK and NEVER overwrites Blink .On listeners!
-- ============================================================================
local SO = {
	_net = nil,
	_uiState = nil,
	_cfgCache = {},
}
ClientCtx.SO = SO

function SO.sharedConfig(name)
	if SO._cfgCache[name] ~= nil then
		return SO._cfgCache[name] or nil
	end
	local sharedFolder = ReplicatedStorage:FindFirstChild("shared")
	local cfgFolder = sharedFolder and sharedFolder:FindFirstChild("config")
	local mod = cfgFolder and cfgFolder:FindFirstChild(name)
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok and res ~= nil then
			SO._cfgCache[name] = res
			return res
		end
	end
	SO._cfgCache[name] = false
	return nil
end

function SO.getNet()
	if type(SO._net) == "table" then return SO._net end
	local mod = ReplicatedStorage:FindFirstChild("network")
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok and type(res) == "table" then
			SO._net = res
			return res
		end
	end
	return nil
end

function SO.getUIState()
	if type(SO._uiState) == "table" then return SO._uiState end
	local ps = LocalPlayer:FindFirstChild("PlayerScripts")
	local cl = ps and ps:FindFirstChild("client")
	local ui = cl and cl:FindFirstChild("ui")
	local st = ui and ui:FindFirstChild("state")
	if st and st:IsA("ModuleScript") then
		local ok, res = pcall(require, st)
		if ok and type(res) == "table" then
			SO._uiState = res
			return res
		end
	end
	return nil
end

function SO.getClientCombat()
	if type(SO._clientCombat) == "table" then return SO._clientCombat end
	local ps = LocalPlayer:FindFirstChild("PlayerScripts")
	local cl = ps and ps:FindFirstChild("client")
	local mod = cl and cl:FindFirstChild("combat")
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok and type(res) == "table" then
			SO._clientCombat = res
			return res
		end
	end
	return nil
end

function SO.getClientJutsus()
	if type(SO._clientJutsus) == "table" then return SO._clientJutsus end
	local ps = LocalPlayer:FindFirstChild("PlayerScripts")
	local cl = ps and ps:FindFirstChild("client")
	local mod = cl and cl:FindFirstChild("jutsus")
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok and type(res) == "table" then
			SO._clientJutsus = res
			return res
		end
	end
	return nil
end

-- Pure sliding-window Blink rate limiter (enforces <= 16 msg/s global, <= 24/s aim_update)
local function pruneWindow(list, now, winSec)
	local writeIdx = 1
	for i = 1, #list do
		if (now - list[i]) <= winSec then
			list[writeIdx] = list[i]
			writeIdx = writeIdx + 1
		end
	end
	for i = writeIdx, #list do list[i] = nil end
	return #list
end

function SO.canSend(eventName, nowOpt)
	local now = nowOpt or os.clock()
	local st = ClientCtx.ACStats
	if eventName == "aim_update" then
		local cnt = pruneWindow(st.aimTimestamps, now, 1.0)
		return cnt < AC_LIMITS.spam.aimSafeRate
	end
	local cnt = pruneWindow(st.msgTimestamps, now, 1.0)
	st.msgPerSec = cnt
	return cnt < AC_LIMITS.spam.safeRate
end

function SO.recordSend(eventName, nowOpt)
	local now = nowOpt or os.clock()
	local st = ClientCtx.ACStats
	if eventName == "aim_update" then
		st.aimTimestamps[#st.aimTimestamps + 1] = now
		pruneWindow(st.aimTimestamps, now, 1.0)
	else
		st.msgTimestamps[#st.msgTimestamps + 1] = now
		st.msgPerSec = pruneWindow(st.msgTimestamps, now, 1.0)
	end
end

function SO.fire(eventName, payload)
	if not isAliveEpoch() then return false, "unloaded" end
	if not SO.canSend(eventName) then return false, "rate_limited" end
	local net = SO.getNet()
	local ev = net and net[eventName]
	if type(ev) ~= "table" or type(ev.Fire) ~= "function" then
		return false, "missing_event"
	end
	SO.recordSend(eventName)
	local ok, err = pcall(ev.Fire, payload)
	if not ok then return false, tostring(err) end
	return true
end

function SO.recordMissionComplete(nowOpt)
	local now = nowOpt or os.clock()
	local ts = ClientCtx.ACStats.missionsHourTs
	ts[#ts + 1] = now
	ClientCtx.ACStats.missionsPerHr = pruneWindow(ts, now, 3600)
	return ClientCtx.ACStats.missionsPerHr
end

function SO.canStartMission(nowOpt)
	local now = nowOpt or os.clock()
	local st = ClientCtx.ACStats
	st.missionsPerHr = pruneWindow(st.missionsHourTs, now, 3600)
	local cap = math.min(tonumber(S.level.maxMissionsPerHr) or 82, AC_LIMITS.farm.safeMissionsPerHour)
	if st.missionsPerHr >= cap then
		return false, ("Mission pace cap (%d/%d per hr)"):format(st.missionsPerHr, cap)
	end
	if S.level.afkBreakEnabled then
		if now < (st.inBreakUntil or 0) then
			return false, ("AFK Break (%ds left)"):format(math.ceil(st.inBreakUntil - now))
		end
		local runHours = (now - st.sessionStart) / 3600
		if runHours >= AC_LIMITS.farm.safeHours then
			st.inBreakUntil = now + (AC_LIMITS.farm.breakMinutes * 60)
			st.sessionStart = st.inBreakUntil
			return false, "Starting scheduled 10m AFK break"
		end
	end
	return true
end

-- ============================================================================
-- CHARACTER HELPERS & SAFE GROUNDED LOW-HOVER TRAVEL ENGINE
-- Respects AC_LIMITS.movement: rate<=84, lowHover<=10 (<12 ground_studs), no wall clip
-- ============================================================================
local function getChar()
	return LocalPlayer.Character
end
local function getHRP(ch)
	ch = ch or getChar()
	return ch and ch:FindFirstChild("HumanoidRootPart")
end
local function getHum(ch)
	ch = ch or getChar()
	return ch and ch:FindFirstChildOfClass("Humanoid")
end
local function isLocalAlive()
	local ch = getChar()
	local hrp = getHRP(ch)
	local hum = getHum(ch)
	return ch ~= nil and hrp ~= nil and hum ~= nil and hum.Health > 0
end
local function getStandHeight(ch)
	ch = ch or getChar()
	local hum = getHum(ch)
	local hrp = getHRP(ch)
	if hum and hum.RigType == Enum.HumanoidRigType.R6 then return 3.05 end
	if hum and hrp then return hum.HipHeight + hrp.Size.Y * 0.5 + 0.15 end
	return 3.05
end
ClientCtx.getChar = getChar
ClientCtx.getHRP = getHRP
ClientCtx.getHum = getHum
ClientCtx.isLocalAlive = isLocalAlive
ClientCtx.getStandHeight = getStandHeight

local activeMoveToken = 0
local moveActive = false

local function cancelMove()
	activeMoveToken = activeMoveToken + 1
	moveActive = false
end
local function isMoveActive()
	return moveActive
end
ClientCtx.cancelMove = cancelMove
ClientCtx.isMoveActive = isMoveActive

local function buildTerrainRayParams(ch)
	local excl = {}
	if ch then excl[#excl + 1] = ch end
	for _, folderName in ipairs({ "bosses", "quest_enemies", "training_posts", "client_trees" }) do
		local f = Workspace:FindFirstChild(folderName)
		if f then excl[#excl + 1] = f end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then excl[#excl + 1] = p.Character end
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.RespectCanCollide = true
	rp.FilterDescendantsInstances = excl
	return rp
end

local function findGroundY(x, z, refY, rp)
	local res = Workspace:Raycast(Vector3.new(x, refY + 95, z), Vector3.new(0, -260, 0), rp)
	if res then return res.Position.Y end
	res = Workspace:Raycast(Vector3.new(x, refY + 280, z), Vector3.new(0, -650, 0), rp)
	return res and res.Position.Y or nil
end
ClientCtx.findGroundY = findGroundY

function ClientCtx.moveToPos(goalPos, stopDist, shouldAbortFn)
	if typeof(goalPos) == "CFrame" then goalPos = goalPos.Position end
	if typeof(goalPos) ~= "Vector3" then return false end
	local ch = getChar()
	local hrp = getHRP(ch)
	local hum = getHum(ch)
	if not (ch and hrp and hum and hum.Health > 0) then return false end

	activeMoveToken = activeMoveToken + 1
	local myTok = activeMoveToken
	moveActive = true

	local standH = getStandHeight(ch)
	local rp = buildTerrainRayParams(ch)
	local reach = tonumber(stopDist) or 8
	local speed = math.clamp(tonumber(S.travel.glideSpeed) or AC_LIMITS.movement.safeGlideDefault, 24, AC_LIMITS.movement.safeGlideMax)
	local hover = math.clamp(tonumber(S.travel.lowHover) or 4, 0, AC_LIMITS.movement.lowHoverMax - standH)
	ClientCtx.ACStats.effectiveSpeed = speed

	local lastPos = hrp.Position
	local detourSign = 1
	local detourUntil = 0
	local lastT = os.clock()
	local startT = lastT
	local arrived = false

	while isAliveEpoch() and activeMoveToken == myTok do
		if type(shouldAbortFn) == "function" and shouldAbortFn() then break end
		if not (ch.Parent and hrp.Parent and hum.Health > 0) then break end
		if (os.clock() - startT) > 90 then break end

		RunService.Heartbeat:Wait()
		local now = os.clock()
		local dt = math.clamp(now - lastT, 0.008, 0.05)
		lastT = now

		-- Detect server pullback correction and back off speed automatically
		if (hrp.Position - lastPos).Magnitude > 14 then
			ClientCtx.ACStats.pullbacks = ClientCtx.ACStats.pullbacks + 1
			speed = math.max(38, speed - 10)
			ClientCtx.ACStats.effectiveSpeed = speed
			lastPos = hrp.Position
		end

		local flat = Vector3.new(goalPos.X - hrp.Position.X, 0, goalPos.Z - hrp.Position.Z)
		if flat.Magnitude <= reach then
			arrived = true
			break
		end

		local dir = flat.Unit
		local wallHit = Workspace:Raycast(hrp.Position + Vector3.new(0, 1.0, 0), dir * 5.5, rp)
		if wallHit then
			-- Check if we can step smoothly OVER a low obstacle/hill while staying grounded
			local aheadGy = findGroundY(hrp.Position.X + dir.X * 6, hrp.Position.Z + dir.Z * 6, hrp.Position.Y, rp)
			if aheadGy and (aheadGy + standH - hrp.Position.Y) <= 10 then
				-- Climb cleanly over ridge/wall
			else
				local leftDir = Vector3.new(-dir.Z, 0, dir.X)
				local rightDir = Vector3.new(dir.Z, 0, -dir.X)
				if now > detourUntil then
					local lHit = Workspace:Raycast(hrp.Position + Vector3.new(0, 1.0, 0), leftDir * 12, rp)
					local rHit = Workspace:Raycast(hrp.Position + Vector3.new(0, 1.0, 0), rightDir * 12, rp)
					detourSign = ((lHit and lHit.Distance or 12) >= (rHit and rHit.Distance or 12)) and 1 or -1
					detourUntil = now + 0.45
				end
				dir = (dir * 0.25 + (detourSign == 1 and leftDir or rightDir) * 0.96).Unit
			end
		elseif now < detourUntil then
			local side = (detourSign == 1) and Vector3.new(-dir.Z, 0, dir.X) or Vector3.new(dir.Z, 0, -dir.X)
			dir = (dir * 0.55 + side * 0.83).Unit
		end

		local effSpd = speed
		-- Short-distance burst inside server burst=200 budget
		if flat.Magnitude < 120 and ClientCtx.ACStats.pullbacks == 0 then
			effSpd = math.min(speed + 25, 108)
		end
		local step = math.min(flat.Magnitude, effSpd * dt, 1.85)
		local nx = hrp.Position.X + dir.X * step
		local nz = hrp.Position.Z + dir.Z * step
		local gy = findGroundY(nx, nz, hrp.Position.Y, rp)
		local ny = hrp.Position.Y
		if gy then
			local wantY = gy + standH + (flat.Magnitude > 20 and hover or 0)
			ny = hrp.Position.Y + math.clamp(wantY - hrp.Position.Y, -2.5, 2.5)
		end
		local nextPos = Vector3.new(nx, ny, nz)
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.CFrame = CFrame.lookAt(nextPos, nextPos + dir)
		lastPos = nextPos
	end

	if activeMoveToken == myTok then
		moveActive = false
	end
	if hrp and hrp.Parent then
		hrp.AssemblyLinearVelocity = Vector3.zero
		local gy = findGroundY(hrp.Position.X, hrp.Position.Z, hrp.Position.Y, rp)
		if gy then
			hrp.CFrame = CFrame.new(hrp.Position.X, gy + standH, hrp.Position.Z) * hrp.CFrame.Rotation
		end
	end
	return arrived
end

function ClientCtx.Unload()
	if ClientCtx.Unloaded then return end
	ClientCtx.Unloading = true
	cancelMove()
	for _, fn in ipairs(ClientCtx.Cleanups) do pcall(fn) end
	for _, c in ipairs(ClientCtx.Connections) do pcall(function() c:Disconnect() end) end
	for _, th in ipairs(ClientCtx.Threads) do pcall(task.cancel, th) end
	if Library and type(Library.Unload) == "function" then
		pcall(Library.Unload, Library)
	end
	ClientCtx.Connections = {}
	ClientCtx.Threads = {}
	ClientCtx.Cleanups = {}
	ClientCtx.Unloaded = true
end
ClientCtx.unload = ClientCtx.Unload
ENV.__FluffyShinobiOriginsUnload = ClientCtx.Unload

-- ============================================================================
-- FLUFFY (SHINOBI ORIGINS) — 02 ACTION LOOP, COMBAT ROTATION & AUTO FARM
-- ============================================================================
do
	local Combat = {
		status           = "Idle",
		targetName       = "None",
		currentTarget    = nil,
		comboStep        = 1,
		nextSwingAt      = 0,
		lastJutsuAt      = 0,
		jutsuCooldowns   = {},
		chargingChakra   = false,
		orbitAngle       = 0,
		lastLoopT        = os.clock(),
		swingsTotal      = 0,
		hitsSent         = 0,
		instaKills       = 0,
		equippedMode     = nil,
		blacklist        = {},
		stuckMob         = nil,
		stuckSince       = 0,
		stuckStartHp     = 0,
		followTarget     = nil,
		followOpts       = nil,
		followUntil      = 0,
	}
	ClientCtx.Combat = Combat

	local function isGuardPaused()
		return ClientCtx.Guards and ClientCtx.Guards.isPaused() == true
	end

	local function isBlacklisted(mob, now)
		if not mob then return true end
		local exp = Combat.blacklist[mob]
		if exp and now < exp then return true end
		if exp then Combat.blacklist[mob] = nil end
		return false
	end

	-- Pure positioning solver (shared by Auto Farm, Auto Leveling & Auto Boss)
	function Combat.computeTargetCF(target, dt, posOpts)
		local pos, cf = ClientCtx.Progression.getModelPos(target)
		if not (pos and cf) then return nil end
		local mode = (posOpts and posOpts.positionMode) or S.farm.positionMode or "Behind"
		local dist = math.clamp(tonumber(posOpts and posOpts.attackDist) or tonumber(S.farm.attackDist) or 3.5, 1.5, 14)
		local orbitSpd = tonumber(posOpts and posOpts.orbitSpeed) or tonumber(S.farm.orbitSpeed) or 2.6

		local flatLook = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
		local fwd = flatLook.Magnitude > 0.05 and flatLook.Unit or Vector3.new(0, 0, -1)
		local goalPos
		if mode == "Orbit" then
			Combat.orbitAngle = (Combat.orbitAngle + orbitSpd * dt) % (math.pi * 2)
			goalPos = pos + Vector3.new(math.cos(Combat.orbitAngle) * dist, 0, math.sin(Combat.orbitAngle) * dist)
		elseif mode == "Front" then
			goalPos = pos + fwd * dist
		else -- "Behind"
			goalPos = pos - fwd * dist
		end

		local lookAt = Vector3.new(pos.X, goalPos.Y, pos.Z)
		if (lookAt - goalPos).Magnitude < 0.1 then
			return CFrame.new(goalPos)
		end
		return CFrame.lookAt(goalPos, lookAt)
	end

	-- Optional Mob Pull/Stack (only touches client-owned unanchored mission mobs)
	local function pullNearbyOwnedMobs(anchorPos, aimDir)
		if not S.farm.mobPull then return end
		local prog = ClientCtx.Progression
		local pullPoint = anchorPos + aimDir * 3.2
		local qe = Workspace:FindFirstChild("quest_enemies")
		if not qe then return end
		for _, m in ipairs(qe:GetChildren()) do
			if prog.isAliveModel(m) and prog.isOwnMissionMob(m) and prog.isOwnedByClient(m) then
				local mhrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
				if mhrp and (mhrp.Position - anchorPos).Magnitude <= 34 and (mhrp.Position - pullPoint).Magnitude > 2.8 then
					mhrp.AssemblyLinearVelocity = Vector3.zero
					mhrp.CFrame = CFrame.new(pullPoint.X, mhrp.Position.Y, pullPoint.Z) * mhrp.CFrame.Rotation
				end
			end
		end
	end

	-- Premium-gated Insta-Kill (strictly requires verified netOwner + HP threshold + damage credit)
	local function tryPhysicsFinish(target, isBoss)
		if not (ClientCtx.AllowInstaKill == true and S.farm.physicsFinish == true) then return false end
		local prog = ClientCtx.Progression
		if not prog.isOwnedByClient(target) then return false end
		local hum = target:FindFirstChildOfClass("Humanoid")
		if not (hum and hum.Health > 0 and hum.MaxHealth > 0) then return false end
		local hpPct = (hum.Health / hum.MaxHealth) * 100
		local maxHpPct = math.clamp(tonumber(S.farm.instaKillHpPct) or 99, 10, 100)
		if hpPct > maxHpPct then return false end
		local share = prog.getDamageShare(target)
		local reqShare = isBoss and (tonumber(S.boss.minShare) or 0.05) or 0.001
		local hasCredit = (share >= reqShare) or ((not isBoss) and hum.Health < hum.MaxHealth)
		if not hasCredit then return false end
		local hrp = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
		if not (hrp and hrp:IsA("BasePart") and not hrp.Anchored) then return false end
		local dropY = (Workspace.FallenPartsDestroyHeight or -500) - 85
		hrp.CanCollide = false
		hrp.AssemblyLinearVelocity = Vector3.new(0, -240, 0)
		hrp.CFrame = CFrame.new(hrp.Position.X, dropY, hrp.Position.Z)
		Combat.instaKills = (Combat.instaKills or 0) + 1
		return true
	end
	Combat.tryPhysicsFinish = tryPhysicsFinish

	local function stopChakraCharge()
		if Combat.chargingChakra then
			Combat.chargingChakra = false
			SO.fire("chakra_charge", false)
		end
	end
	Combat.stopChakraCharge = stopChakraCharge

	local function collectMeleeTargets(hrpPos, primaryTarget)
		local out = {}
		local seen = {}
		local prog = ClientCtx.Progression
		local function tryAdd(m)
			if not m or seen[m] or not prog.isAliveModel(m) then return end
			local pos = prog.getModelPos(m)
			if pos and (pos - hrpPos).Magnitude <= 10.5 then
				seen[m] = true
				out[#out + 1] = m
			end
		end
		tryAdd(primaryTarget)
		local qe = Workspace:FindFirstChild("quest_enemies")
		if qe then
			for _, m in ipairs(qe:GetChildren()) do
				if #out >= 6 then break end
				if prog.isOwnMissionMob(m) or S.farm.mode == "Nearest Enemy" then
					tryAdd(m)
				end
			end
		end
		return out
	end

	local function fireCombatRotation(target, isBoss)
		local now = os.clock()
		local ch = ClientCtx.getChar()
		local hrp = ClientCtx.getHRP(ch)
		if not (ch and hrp and target and target.Parent) then return end

		-- Pause rotation only while actively blocking, casting a jutsu, or stunned/ragdolled
		local tr = ClientCtx.TimingRuntime
		if tr and tr.blocking then return end
		local jm = SO.getClientJutsus()
		if jm and type(jm.busy) == "function" then
			local okB, isBusy = pcall(jm.busy)
			if okB and isBusy then return end
		end
		local srvNow = Workspace:GetServerTimeNow()
		local stunUntil = tonumber(ch:GetAttribute("stun_until")) or 0
		local ragUntil = tonumber(ch:GetAttribute("ragdoll_until")) or 0
		if srvNow < stunUntil or srvNow < ragUntil then return end

		local tPos = ClientCtx.Progression.getModelPos(target)
		if not tPos then return end
		local flat = Vector3.new(tPos.X - hrp.Position.X, 0, tPos.Z - hrp.Position.Z)
		local aimDir = flat.Magnitude > 0.05 and flat.Unit or hrp.CFrame.LookVector

		-- Chakra charge management (stand still while charging to respect CHAKRA.charge_move = 8)
		local chakraPct = ClientCtx.Progression.getChakraPct()
		if S.farm.autoChakra and chakraPct < (tonumber(S.farm.chakraMinPct) or 35) then
			if not Combat.chargingChakra then
				Combat.chargingChakra = true
				SO.fire("chakra_charge", true)
			end
			return
		elseif Combat.chargingChakra and chakraPct >= math.min((tonumber(S.farm.chakraMinPct) or 35) + 35, 92) then
			stopChakraCharge()
		end
		if Combat.chargingChakra then return end

		-- Optional Premium Physics Finish once damage share is already satisfied
		if tryPhysicsFinish(target, isBoss) then
			return
		end

		-- Auto Equip Weapon/Fists
		local wantEquip = tostring(S.farm.autoEquip or "weapon")
		if wantEquip ~= "off" and Combat.equippedMode ~= wantEquip then
			Combat.equippedMode = wantEquip
			SO.fire("melee_equip", wantEquip)
		end

		-- Native Auto Jutsu via state.use_slot(slotIdx): plays real hand signs, VFX, hold/channel timing & HUD cooldowns
		if S.farm.autoJutsu and (now - Combat.lastJutsuAt) >= 1.15 and chakraPct >= 15 then
			local loadout = ClientCtx.Progression.getEquippedJutsus()
			local jCfg = SO.sharedConfig("jutsus")
			local st = SO.getUIState()
			if type(loadout) == "table" and type(jCfg) == "table" and type(jCfg.get) == "function" then
				for slotIdx = 1, #loadout do
					if S.farm.jutsuSlots[tostring(slotIdx)] ~= false then
						local jId = loadout[slotIdx]
						if type(jId) == "string" and jId ~= "" then
							local okDef, def = pcall(jCfg.get, jId)
							if okDef and type(def) == "table" then
								local cdAt = Combat.jutsuCooldowns[jId] or 0
								if now >= cdAt then
									local cdDur = tonumber(def.cooldown) or 8.0
									-- Face target cleanly before native cast
									local lookPos = Vector3.new(tPos.X, hrp.Position.Y, tPos.Z)
									if (lookPos - hrp.Position).Magnitude > 0.1 then
										hrp.CFrame = CFrame.lookAt(hrp.Position, lookPos)
									end
									local fired = false
									if st and type(st.use_slot) == "function" then
										local okU, resU = pcall(st.use_slot, slotIdx)
										fired = okU and (resU ~= false)
									else
										fired = SO.fire("jutsu_use", { id = jId, direction = aimDir })
										if fired then
											local relDelay = tonumber(def.windup_seconds or def.cast_time) or 0.28
											task.delay(math.clamp(relDelay, 0.15, 0.8), function()
												if isAliveEpoch() then SO.fire("jutsu_release", { id = jId, aim = tPos }) end
											end)
										end
									end
									if fired then
										Combat.lastJutsuAt = now
										Combat.jutsuCooldowns[jId] = now + cdDur + 0.45
										return
									end
								end
							end
						end
					end
				end
			end
		end

		-- Native Auto M1 Combo via client/combat.attack(true): seamless animations, sounds, lunge & exact server-synced combo cadence
		if S.farm.autoM1 and flat.Magnitude <= 10.5 then
			pullNearbyOwnedMobs(hrp.Position, aimDir)
			local cm = SO.getClientCombat()
			if cm and type(cm.attack) == "function" then
				if now >= Combat.nextSwingAt then
					local okAtk, resAtk = pcall(cm.attack, true)
					if okAtk then
						Combat.swingsTotal = Combat.swingsTotal + 1
						Combat.hitsSent = Combat.hitsSent + 1
						Combat.nextSwingAt = now + 0.18
					end
				end
			elseif now >= Combat.nextSwingAt then
				local step = Combat.comboStep
				local okAtk = SO.fire("melee_attack", { step = step, move = "normal" })
				if okAtk then
					Combat.swingsTotal = Combat.swingsTotal + 1
					local cbCfg = SO.sharedConfig("combat")
					local swingDur = (type(cbCfg) == "table" and tonumber(cbCfg.SWING)) or 0.36
					local hitDelay = (type(cbCfg) == "table" and tonumber(cbCfg.HIT_DELAY)) or 0.12
					local comboEnd = (type(cbCfg) == "table" and tonumber(cbCfg.COMBO_END)) or 1.7
					Combat.comboStep = (step >= 5) and 1 or (step + 1)
					Combat.nextSwingAt = now + ((step >= 5) and (comboEnd + 0.08) or (swingDur + 0.04))

					task.delay(hitDelay, function()
						if not (isAliveEpoch() and ClientCtx.isLocalAlive()) then return end
						local curHrp = ClientCtx.getHRP()
						if not curHrp then return end
						local hits = collectMeleeTargets(curHrp.Position, target)
						if #hits > 0 then
							if SO.fire("melee_hit", { step = step, targets = hits }) then
								Combat.hitsSent = Combat.hitsSent + #hits
							end
						end
					end)
				end
			end
		end
	end

	-- Full-FPS Heartbeat smooth close-range positioning (eliminates 30Hz CFrame stutter)
	regConn(RunService.Heartbeat:Connect(function(dt)
		if not isAliveEpoch() or isGuardPaused() or not ClientCtx.isLocalAlive() then return end
		local now = os.clock()
		if now > (Combat.followUntil or 0) then return end
		local target = Combat.followTarget
		if not (target and target.Parent and ClientCtx.Progression.isAliveModel(target)) then return end
		if Combat.chargingChakra then return end
		local jm = SO.getClientJutsus()
		if jm and type(jm.busy) == "function" then
			local okB, isBusy = pcall(jm.busy)
			if okB and isBusy then return end
		end
		local ch = ClientCtx.getChar()
		local hrp = ClientCtx.getHRP(ch)
		if not (ch and hrp) then return end
		local desiredCF = Combat.computeTargetCF(target, math.clamp(dt, 0.005, 0.05), Combat.followOpts)
		if not desiredCF then return end
		local flatToGoal = Vector3.new(desiredCF.Position.X - hrp.Position.X, 0, desiredCF.Position.Z - hrp.Position.Z)
		local horizDist = flatToGoal.Magnitude
		if horizDist > 26 then return end
		local tPos = ClientCtx.Progression.getModelPos(target)
		if horizDist > 0.35 then
			local attachSpd = math.clamp(tonumber(Combat.followOpts and Combat.followOpts.attachSpeed) or tonumber(S.farm.attachSpeed) or 75, 24, AC_LIMITS.movement.safeGlideMax)
			local step = math.min(horizDist, attachSpd * math.clamp(dt, 0.005, 0.05))
			local dir = flatToGoal.Unit
			local nx = hrp.Position.X + dir.X * step
			local nz = hrp.Position.Z + dir.Z * step
			local ny = tPos and (hrp.Position.Y + math.clamp(tPos.Y - hrp.Position.Y, -1.6, 1.6)) or hrp.Position.Y
			local nextPos = Vector3.new(nx, ny, nz)
			local look = tPos and Vector3.new(tPos.X, nextPos.Y, tPos.Z) or (nextPos + dir)
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.CFrame = CFrame.lookAt(nextPos, look)
		elseif tPos then
			local look = Vector3.new(tPos.X, hrp.Position.Y, tPos.Z)
			if (look - hrp.Position).Magnitude > 0.1 then
				hrp.CFrame = CFrame.lookAt(hrp.Position, look)
			end
		end
	end))

	function Combat.engageTargetStep(target, dt, isActiveFn, posOpts, isBoss)
		if not (target and target.Parent and ClientCtx.isLocalAlive()) then return end
		local tr = ClientCtx.TimingRuntime
		if tr and tr.blocking then
			Combat.status = "Defending"
			return
		end
		if Combat.chargingChakra then
			Combat.status = "Charging Chakra"
			fireCombatRotation(target, isBoss)
			return
		end

		local ch = ClientCtx.getChar()
		local hrp = ClientCtx.getHRP(ch)
		if not (ch and hrp) then return end

		local desiredCF = Combat.computeTargetCF(target, dt, posOpts)
		if not desiredCF then return end
		local flatToGoal = Vector3.new(desiredCF.Position.X - hrp.Position.X, 0, desiredCF.Position.Z - hrp.Position.Z)
		local horizDist = flatToGoal.Magnitude

		if horizDist > 26 then
			Combat.followUntil = 0
			stopChakraCharge()
			Combat.status = "Gliding -> " .. target.Name
			ClientCtx.moveToPos(desiredCF.Position, 12, function()
				if (type(isActiveFn) == "function" and not isActiveFn()) or isGuardPaused() then return true end
				if not ClientCtx.Progression.isAliveModel(target) then return true end
				return false
			end)
		else
			Combat.status = "Fighting -> " .. target.Name
			Combat.followTarget = target
			Combat.followOpts = posOpts
			Combat.followUntil = os.clock() + 0.25
		end

		local tPos = ClientCtx.Progression.getModelPos(target)
		if tPos and Vector3.new(tPos.X - hrp.Position.X, 0, tPos.Z - hrp.Position.Z).Magnitude <= 11.5 then
			fireCombatRotation(target, isBoss)
		end
	end

	local function pickFarmTarget()
		local now = os.clock()
		local prog = ClientCtx.Progression
		local maxR = tonumber(S.farm.maxRange) or 240
		local mode = tostring(S.farm.mode or "Mission Mobs")

		if mode == "Training Posts" then
			local posts = prog.getTrainingPosts(maxR)
			if #posts == 0 then posts = prog.getTrainingPosts(nil) end
			return posts[1] and posts[1].model or nil
		end

		local list = prog.getQuestEnemies(mode == "Mission Mobs", maxR)
		if #list == 0 and mode == "Mission Mobs" then
			list = prog.getQuestEnemies(true, nil)
		elseif #list == 0 then
			list = prog.getQuestEnemies(false, nil)
		end

		local selLow = tostring(S.farm.selectedMob or ""):lower()
		for _, entry in ipairs(list) do
			local m = entry.model
			if not isBlacklisted(m, now) then
				if mode ~= "Selected Mob" then
					return m
				else
					local eId = tostring(m:GetAttribute("enemy") or ""):lower()
					local mName = m.Name:lower()
					if selLow == "" or eId == selLow or mName:find(selLow, 1, true) then
						return m
					end
				end
			end
		end
		return nil
	end

	spawnLoop("AutoFarm", function()
		local now = os.clock()
		local dt = math.clamp(now - Combat.lastLoopT, 0.01, 0.2)
		Combat.lastLoopT = now

		if not S.farm.enabled or isGuardPaused() or not ClientCtx.isLocalAlive() then
			Combat.currentTarget = nil
			Combat.stuckMob = nil
			stopChakraCharge()
			local otherActive = (S.level and S.level.enabled) or (S.boss and S.boss.enabled) or (S.missions and S.missions.enabled)
			if not otherActive then
				Combat.targetName = "None"
				Combat.status = isGuardPaused() and "Guard Paused" or "Idle"
			end
			task.wait(0.15)
			return
		end

		local target = Combat.currentTarget
		local prog = ClientCtx.Progression
		local isPost = (S.farm.mode == "Training Posts")
		local valid = target and target.Parent and (isPost or prog.isAliveModel(target)) and not isBlacklisted(target, now)
		if not valid then
			if Combat.currentTarget ~= nil then
				Combat.currentTarget = nil
				Combat.stuckMob = nil
				ClientCtx.cancelMove()
			end
			target = pickFarmTarget()
			Combat.currentTarget = target
		end

		if not target then
			Combat.targetName = "None"
			Combat.status = "Searching..."
			task.wait(0.25)
			return
		end

		-- Stuck-mob guard (blacklist for 15s if undamaged for 10s at close range)
		if not isPost then
			local hum = target:FindFirstChildOfClass("Humanoid")
			local curHp = hum and hum.Health or 0
			local tPos = prog.getModelPos(target)
			local hrp = ClientCtx.getHRP()
			local d = (hrp and tPos) and (tPos - hrp.Position).Magnitude or math.huge
			if Combat.stuckMob ~= target then
				Combat.stuckMob = target
				Combat.stuckSince = now
				Combat.stuckStartHp = curHp
			elseif curHp < (Combat.stuckStartHp - 0.1) or d > 24 or ClientCtx.isMoveActive() then
				Combat.stuckSince = now
				Combat.stuckStartHp = curHp
			elseif (now - Combat.stuckSince) >= 10 then
				Combat.blacklist[target] = now + 15
				Combat.currentTarget = nil
				Combat.stuckMob = nil
				ClientCtx.cancelMove()
				RunService.Heartbeat:Wait()
				return
			end
		end

		Combat.targetName = target.Name
		Combat.engageTargetStep(target, dt, function() return S.farm.enabled == true end, {
			positionMode = S.farm.positionMode,
			attackDist   = S.farm.attackDist,
			attachSpeed  = S.farm.attachSpeed,
			orbitSpeed   = S.farm.orbitSpeed,
		}, false)
		RunService.Heartbeat:Wait()
	end)

	table.insert(ClientCtx.Cleanups, function()
		stopChakraCharge()
	end)
end

-- ============================================================================
-- FLUFFY (SHINOBI ORIGINS) — 03 ANIMATION CATALOG & TELEMETRY
-- ============================================================================
do
	local AnimCatalog = {
		attackAnimIds = {},
		logs = {},
		maxLogs = 250,
		stats = {
			blocks = 0,
			humanizedDelays = 0,
			streakBreaks = 0,
			jutsuBlocks = 0,
		},
	}
	ClientCtx.AnimCatalog = AnimCatalog

	local function indexAnimTree(node, prefix)
		if type(node) == "string" then
			local id = node:match("%d+")
			if id then AnimCatalog.attackAnimIds[id] = prefix or "combat" end
		elseif typeof(node) == "Content" then
			local ok, uri = pcall(function() return node.Uri end)
			local id = ok and type(uri) == "string" and uri:match("%d+") or nil
			if id then AnimCatalog.attackAnimIds[id] = prefix or "combat" end
		elseif type(node) == "table" then
			for k, v in pairs(node) do
				local kStr = tostring(k)
				if kStr == "Uri" and type(v) == "string" then
					local id = v:match("%d+")
					if id then AnimCatalog.attackAnimIds[id] = prefix or "combat" end
				else
					indexAnimTree(v, prefix and (prefix .. "." .. kStr) or kStr)
				end
			end
		end
	end

	-- Load known combat attack animations from ReplicatedStorage.assets (non-invasive)
	task.spawn(function()
		local mod = ReplicatedStorage:FindFirstChild("assets")
		if mod and mod:IsA("ModuleScript") then
			local ok, assets = pcall(require, mod)
			if ok and type(assets) == "table" and type(assets.animations) == "table" then
				local cb = assets.animations.combat
				if type(cb) == "table" and type(cb.hits) == "table" then
					indexAnimTree(cb.hits, "combat.hits")
				end
			end
		end
	end)

	function AnimCatalog.pushLog(ev, actorName, src, delayMs, note)
		local list = AnimCatalog.logs
		if #list >= AnimCatalog.maxLogs then
			table.remove(list, 1)
		end
		list[#list + 1] = {
			t = os.clock(),
			ev = tostring(ev or ""),
			actor = tostring(actorName or "?"),
			src = tostring(src or ""),
			delayMs = tonumber(delayMs) or 0,
			note = tostring(note or ""),
		}
	end

	function AnimCatalog.exportJson()
		return HttpService:JSONEncode({
			version = ClientCtx.Version,
			stats = AnimCatalog.stats,
			logs = AnimCatalog.logs,
		})
	end
end

-- ============================================================================
-- FLUFFY (SHINOBI ORIGINS) — 04 HUMANIZED AUTO BLOCK / PARRY RUNTIME
-- Non-invasive watcher (Animator + Attributes — NEVER overwrites Blink .On!)
-- Strictly enforces AC_LIMITS.perfectBlock (avoids >=9/10 < 0.15s reflex streak)
-- ============================================================================
do
	local TimingRuntime = {
		active = false,
		blocking = false,
		defendingUntil = 0,
		lastBlockAt = 0,
		reactionHistory = {}, -- Rolling window of last 10 block reaction times (sec)
		watchedModels = {},
	}
	ClientCtx.TimingRuntime = TimingRuntime

	-- Pure helper (unit-testable): computes safe reaction delay (seconds) so rolling 10-block
	-- history NEVER reaches server's PERFECT_BLOCK reflex threshold (9/10 < 0.15s).
	function TimingRuntime.computeHumanizedDelay(history, minMs, maxMs, rngVal)
		local serverHuman = AC_LIMITS.perfectBlock.humanReaction or 0.15
		local lo = math.max((tonumber(minMs) or 165) / 1000, serverHuman + 0.015)
		local hi = math.max((tonumber(maxMs) or 225) / 1000, lo + 0.04)
		local r = (type(rngVal) == "number") and math.clamp(rngVal, 0, 1) or math.random()

		local fastCount = 0
		if type(history) == "table" then
			local n = #history
			local startIdx = math.max(1, n - (AC_LIMITS.perfectBlock.sample - 2))
			for i = startIdx, n do
				if (tonumber(history[i]) or 1) < (serverHuman + 0.01) then
					fastCount = fastCount + 1
				end
			end
		end

		-- If rolling window has >= 6 fast reactions, enforce an extra human jitter margin
		local forcedSlow = false
		if fastCount >= 6 then
			lo = math.max(lo, serverHuman + 0.06)
			hi = math.max(hi, lo + 0.06)
			forcedSlow = true
		end
		return lo + (hi - lo) * r, forcedSlow
	end

	local function recordReaction(delaySec)
		local h = TimingRuntime.reactionHistory
		h[#h + 1] = delaySec
		while #h > (AC_LIMITS.perfectBlock.sample or 10) do
			table.remove(h, 1)
		end
	end

	local blockSeq = 0
	local function triggerDefense(attackerModel, srcLabel)
		if not S.parry.enabled or not isAliveEpoch() or not ClientCtx.isLocalAlive() then return end
		local now = os.clock()
		local cbCfg = SO.sharedConfig("combat")
		local blockCd = (type(cbCfg) == "table" and tonumber(cbCfg.BLOCK_COOLDOWN)) or 1.0
		if (now - TimingRuntime.lastBlockAt) < (blockCd * 1.35) then return end

		local myHrp = ClientCtx.getHRP()
		local aPos = ClientCtx.Progression.getModelPos(attackerModel)
		if not (myHrp and aPos) then return end
		local range = tonumber(S.parry.range) or 26
		if (aPos - myHrp.Position).Magnitude > range then return end

		local delaySec = 0
		local forcedSlow = false
		if S.parry.humanizer then
			delaySec, forcedSlow = TimingRuntime.computeHumanizedDelay(
				TimingRuntime.reactionHistory,
				S.parry.minReactionMs,
				S.parry.maxReactionMs
			)
		end

		local holdSec = 0.24
		TimingRuntime.lastBlockAt = now + delaySec
		TimingRuntime.defendingUntil = math.max(TimingRuntime.defendingUntil, now + delaySec + holdSec)

		task.delay(delaySec, function()
			if not (S.parry.enabled and isAliveEpoch() and ClientCtx.isLocalAlive()) then return end
			local hrp = ClientCtx.getHRP()
			local livePos = ClientCtx.Progression.getModelPos(attackerModel)
			if not (hrp and livePos) then return end
			if (livePos - hrp.Position).Magnitude > (range + 6) then return end

			if S.parry.faceAttacker then
				local flat = Vector3.new(livePos.X - hrp.Position.X, 0, livePos.Z - hrp.Position.Z)
				if flat.Magnitude > 0.2 then
					hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flat.Unit)
				end
			end

			local cm = SO.getClientCombat()
			local ok = false
			if cm and type(cm.block) == "function" then
				ok = pcall(cm.block, true)
			else
				ok = SO.fire("melee_block", true)
			end
			if not ok then return end
			TimingRuntime.blocking = true
			recordReaction(delaySec)

			local cat = ClientCtx.AnimCatalog
			if cat then
				cat.stats.blocks = cat.stats.blocks + 1
				if delaySec > 0 then cat.stats.humanizedDelays = cat.stats.humanizedDelays + 1 end
				if forcedSlow then cat.stats.streakBreaks = cat.stats.streakBreaks + 1 end
				cat.pushLog("BLOCK", attackerModel.Name, srcLabel, math.floor(delaySec * 1000), forcedSlow and "StreakBreak" or "Humanized")
			end

			blockSeq = blockSeq + 1
			local mySeq = blockSeq
			task.delay(holdSec, function()
				if isAliveEpoch() and blockSeq == mySeq and TimingRuntime.blocking then
					TimingRuntime.blocking = false
					local curCm = SO.getClientCombat()
					if curCm and type(curCm.block) == "function" then
						pcall(curCm.block, false)
					else
						SO.fire("melee_block", false)
					end
				end
			end)
		end)
	end

	local function attachEnemyWatcher(model)
		if typeof(model) ~= "Instance" or TimingRuntime.watchedModels[model] then return end
		if model == ClientCtx.getChar() then return end
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not hum then return end
		local conns = {}
		TimingRuntime.watchedModels[model] = conns

		-- Watch Animator AnimationPlayed for combat melee swings
		local anim = hum:FindFirstChildOfClass("Animator")
		if anim then
			conns[#conns + 1] = regConn(anim.AnimationPlayed:Connect(function(track)
				if not S.parry.enabled or not isAliveEpoch() then return end
				local aObj = track and track.Animation
				local rawId = aObj and tostring(aObj.AnimationId or "") or ""
				local numId = rawId:match("%d+")
				local cat = ClientCtx.AnimCatalog
				if numId and cat and cat.attackAnimIds[numId] then
					triggerDefense(model, cat.attackAnimIds[numId])
				end
			end))
		end

		-- Watch casting_jutsu attribute (bosses & enemies set this when starting a jutsu!)
		conns[#conns + 1] = regConn(model:GetAttributeChangedSignal("casting_jutsu"):Connect(function()
			if not S.parry.enabled or not isAliveEpoch() then return end
			local jId = model:GetAttribute("casting_jutsu")
			if type(jId) == "string" and jId ~= "" then
				if ClientCtx.AnimCatalog then
					ClientCtx.AnimCatalog.stats.jutsuBlocks = ClientCtx.AnimCatalog.stats.jutsuBlocks + 1
				end
				triggerDefense(model, "jutsu:" .. jId)
			end
		end))
	end

	local function detachDeadWatchers()
		for m, conns in pairs(TimingRuntime.watchedModels) do
			if not m.Parent then
				for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
				TimingRuntime.watchedModels[m] = nil
			end
		end
	end

	spawnLoop("ParryWatcherScan", function()
		if not S.parry.enabled then
			if TimingRuntime.blocking then
				TimingRuntime.blocking = false
				SO.fire("melee_block", false)
			end
			task.wait(0.35)
			return
		end
		TimingRuntime.active = true
		local myHrp = ClientCtx.getHRP()
		local myPos = myHrp and myHrp.Position
		if myPos then
			local scanR = (tonumber(S.parry.range) or 26) + 40
			for _, folderName in ipairs({ "quest_enemies", "bosses" }) do
				local f = Workspace:FindFirstChild(folderName)
				if f then
					for _, m in ipairs(f:GetChildren()) do
						local pos = ClientCtx.Progression.getModelPos(m)
						if pos and (pos - myPos).Magnitude <= scanR then
							attachEnemyWatcher(m)
						end
					end
				end
			end
		end
		detachDeadWatchers()
		task.wait(0.6)
	end)

	table.insert(ClientCtx.Cleanups, function()
		if TimingRuntime.blocking then
			TimingRuntime.blocking = false
			SO.fire("melee_block", false)
		end
		for m, conns in pairs(TimingRuntime.watchedModels) do
			for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
			TimingRuntime.watchedModels[m] = nil
		end
	end)
end

-- ============================================================================
-- FLUFFY (SHINOBI ORIGINS) — 05 TARGET RESOLVERS & PROGRESSION STATE
-- ============================================================================
do
	local Progression = {
		BOSS_LAIRS = {
			fishguy   = { boss = "Kisumo",     id = "fish_man",       level = 11 },
			naruki    = { boss = "Zaruto",     id = "fox_ninja",      level = 30 },
			zabuza    = { boss = "Zabuzo",     id = "mist_swordsman", level = 36 },
			hidan     = { boss = "Hidano",     id = "death_guy",      level = 42 },
			copyninja = { boss = "Harashi",    id = "copy_ninja",     level = 58 },
			snakeman  = { boss = "Orochimura", id = "snake_man",      level = 73 },
		},
	}
	ClientCtx.Progression = Progression

	local function safeCall(fn)
		if type(fn) ~= "function" then return nil end
		local ok, res = pcall(fn)
		return ok and res or nil
	end

	function Progression.getProfile()
		local st = SO.getUIState()
		if not st then return nil end
		local p = safeCall(st.profile)
		return type(p) == "table" and p or nil
	end

	function Progression.getLevel()
		local p = Progression.getProfile()
		if p and type(p.level) == "number" then return p.level end
		return tonumber(LocalPlayer:GetAttribute("level")) or 1
	end

	function Progression.getRyo()
		local p = Progression.getProfile()
		return (p and tonumber(p.ryo)) or 0
	end

	function Progression.getStatPoints()
		local p = Progression.getProfile()
		return (p and tonumber(p.stat_points)) or 0
	end

	function Progression.getChakraPct()
		local st = SO.getUIState()
		local pl = st and st.player
		if type(pl) == "table" then
			local cur = tonumber(safeCall(pl.chakra)) or 0
			local mx = tonumber(safeCall(pl.chakra_max)) or 0
			if mx > 0 then return math.clamp((cur / mx) * 100, 0, 100), cur, mx end
		end
		return 100, 300, 300
	end

	function Progression.getEquippedJutsus()
		local p = Progression.getProfile()
		if p and type(p.loadout) == "table" then
			return p.loadout
		end
		return {}
	end

	function Progression.getRankState()
		local st = SO.getUIState()
		return st and safeCall(st.rank) or nil
	end

	function Progression.getActiveQuest()
		local st = SO.getUIState()
		if not st then return nil end
		local q = safeCall(st.quest)
		return type(q) == "table" and q or nil
	end

	function Progression.getRollsState()
		local st = SO.getUIState()
		return st and safeCall(st.rolls) or nil
	end

	function Progression.getDailyState()
		local st = SO.getUIState()
		return st and safeCall(st.daily) or nil
	end

	function Progression.getItemCount(itemId)
		local p = Progression.getProfile()
		if not (p and type(p.items) == "table") then return 0 end
		for _, it in ipairs(p.items) do
			if type(it) == "table" and it.id == itemId then
				return tonumber(it.count) or 0
			end
		end
		return 0
	end

	function Progression.getModelPos(model)
		if typeof(model) ~= "Instance" or not model.Parent then return nil end
		local hrp = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
		if hrp and hrp:IsA("BasePart") then return hrp.Position, hrp.CFrame end
		if model:IsA("Model") then
			local ok, cf = pcall(model.GetPivot, model)
			if ok and typeof(cf) == "CFrame" then return cf.Position, cf end
		elseif model:IsA("BasePart") then
			return model.Position, model.CFrame
		end
		return nil
	end

	function Progression.isAliveModel(model)
		if typeof(model) ~= "Instance" or not model.Parent then return false end
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return false end
		if CollectionService:HasTag(model, "dead_body") then return false end
		return true
	end

	function Progression.isOwnMissionMob(model)
		if typeof(model) ~= "Instance" then return false end
		local uid = LocalPlayer.UserId
		if model:GetAttribute("mission_owner") == uid or model:GetAttribute("owner") == uid then
			return true
		end
		if model:GetAttribute("mission_ally_" .. tostring(uid)) == true then
			return true
		end
		return false
	end

	function Progression.getDamageShare(model)
		if typeof(model) ~= "Instance" then return 0 end
		return tonumber(model:GetAttribute("damage_" .. tostring(LocalPlayer.UserId))) or 0
	end

	function Progression.isOwnedByClient(model)
		if type(isnetworkowner) ~= "function" or typeof(model) ~= "Instance" then return false end
		local hrp = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
		if not (hrp and hrp:IsA("BasePart") and not hrp.Anchored) then return false end
		local ok, own = pcall(isnetworkowner, hrp)
		return ok and own == true
	end

	function Progression.getQuestEnemies(onlyMine, maxRange)
		local out = {}
		local qe = Workspace:FindFirstChild("quest_enemies")
		if not qe then return out end
		local myHrp = ClientCtx.getHRP()
		local myPos = myHrp and myHrp.Position
		for _, m in ipairs(qe:GetChildren()) do
			if Progression.isAliveModel(m) then
				if (not onlyMine) or Progression.isOwnMissionMob(m) then
					local pos = Progression.getModelPos(m)
					if pos then
						local d = myPos and (pos - myPos).Magnitude or 0
						if (not maxRange) or d <= maxRange then
							out[#out + 1] = { model = m, pos = pos, dist = d, mine = Progression.isOwnMissionMob(m) }
						end
					end
				end
			end
		end
		table.sort(out, function(a, b) return a.dist < b.dist end)
		return out
	end

	function Progression.getTrainingPosts(maxRange)
		local out = {}
		local tp = Workspace:FindFirstChild("training_posts")
		if not tp then return out end
		local myHrp = ClientCtx.getHRP()
		local myPos = myHrp and myHrp.Position
		for _, m in ipairs(tp:GetChildren()) do
			local pos = Progression.getModelPos(m)
			if pos then
				local d = myPos and (pos - myPos).Magnitude or 0
				if (not maxRange) or d <= maxRange then
					out[#out + 1] = { model = m, pos = pos, dist = d }
				end
			end
		end
		table.sort(out, function(a, b) return a.dist < b.dist end)
		return out
	end

	function Progression.getActiveBosses()
		local out = {}
		local bf = Workspace:FindFirstChild("bosses")
		if not bf then return out end
		local myHrp = ClientCtx.getHRP()
		local myPos = myHrp and myHrp.Position
		for _, b in ipairs(bf:GetChildren()) do
			if Progression.isAliveModel(b) then
				local pos = Progression.getModelPos(b)
				local hum = b:FindFirstChildOfClass("Humanoid")
				if pos and hum then
					local nearbyCount = 0
					for _, p in ipairs(Players:GetPlayers()) do
						if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
							if (p.Character.HumanoidRootPart.Position - pos).Magnitude <= 140 then
								nearbyCount = nearbyCount + 1
							end
						end
					end
					out[#out + 1] = {
						model = b,
						name = b.Name,
						bossId = tostring(b:GetAttribute("boss") or ""),
						pos = pos,
						dist = myPos and (pos - myPos).Magnitude or 0,
						hp = hum.Health,
						maxHp = hum.MaxHealth,
						share = Progression.getDamageShare(b),
						nearbyPlayers = nearbyCount,
					}
				end
			end
		end
		table.sort(out, function(a, b) return a.dist < b.dist end)
		return out
	end

	function Progression.getBossLairPos(lairKey)
		local qz = Workspace:FindFirstChild("quest_zones")
		local node = qz and qz:FindFirstChild(tostring(lairKey or ""))
		if node then
			local pos = Progression.getModelPos(node)
			if pos then return pos end
		end
		return nil
	end

	function Progression.getBossRespawnBoard()
		local out = {}
		local pgui = LocalPlayer:FindFirstChild("PlayerGui")
		if not pgui then return out end
		for _, g in ipairs(pgui:GetChildren()) do
			if g:IsA("BillboardGui") and g.Name:sub(1, 9) == "BossLair_" then
				local ad = g.Adornee
				local lairName = ad and ad.Name or g.Name
				local labels = {}
				for _, d in ipairs(g:GetDescendants()) do
					if d:IsA("TextLabel") and d.Text ~= "" then
						labels[#labels + 1] = d.Text
					end
				end
				local status = table.concat(labels, " | ")
				out[#out + 1] = { lair = lairName, summary = status }
			end
		end
		return out
	end

	function Progression.getLandmarkPos(key)
		if key == "ramen_stand" or key == "chakra_master" or key == "training_posts" then
			local folder = Workspace:FindFirstChild(key)
			if folder then
				for _, ch in ipairs(folder:GetChildren()) do
					local pos = Progression.getModelPos(ch)
					if pos then return pos end
				end
			end
		elseif key == "kuromu_gate" then
			local selo = Workspace:FindFirstChild("Selo", true) or Workspace:FindFirstChild("gate", true)
			if selo then
				local pos = Progression.getModelPos(selo)
				if pos then return pos end
			end
		end
		return Progression.getBossLairPos(key)
	end
end

-- ============================================================================
-- FLUFFY (SHINOBI ORIGINS) — 06 AUTO LEVELING, MISSIONS, WORLD BOSS & KUROMU
-- ============================================================================
do
	local TaskRunner = {
		status           = "Idle",
		targetText       = "None",
		bossStatus       = "Idle",
		bossTarget       = "None",
		lastQuestId      = nil,
		lastStatSpendAt  = 0,
		lastRepeatAt     = 0,
		sessionsMissions = 0,
		startLevel       = nil,
		startTime        = os.clock(),
	}
	ClientCtx.TaskRunner = TaskRunner

	local function isGuardPaused()
		return ClientCtx.Guards and ClientCtx.Guards.isPaused() == true
	end

	-- Pure mission scorer (unit-testable): ranks quest givers by XP/min while respecting level, rank filters & special 2x bonus
	function TaskRunner.scoreMissionCandidate(qDef, myLevel, distStuds, priorityMode, rankFilter)
		if type(qDef) ~= "table" then return -math.huge end
		local reqLvl = tonumber(qDef.level) or 1
		if myLevel < reqLvl then return -math.huge end

		local kind = tostring(qDef.kind or "normal")
		local rank = tostring(qDef.rank or "F")
		if rankFilter and kind == "normal" and rankFilter[rank] == false then
			return -math.huge
		end

		local baseXp = tonumber(qDef.xp) or 50
		if kind == "special" then
			baseXp = baseXp * 2.0
		end
		if priorityMode == "Special 2x First" and kind == "special" then
			baseXp = baseXp * 1.8
		elseif priorityMode == "Boss Missions" and kind == "boss" then
			baseXp = baseXp * 2.2
		end

		-- Estimate seconds: travel at ~70 st/s + base clear time
		local travelSec = (tonumber(distStuds) or 0) / 70
		local clearSec = (kind == "boss") and 45 or ((qDef.goal == "collect") and 14 or 22)
		local totalMin = math.max((travelSec + clearSec) / 60, 0.2)
		return baseXp / totalMin
	end

	local function findBestQuestGiver(myLevel, priorityMode, rankFilter)
		local qCfg = SO.sharedConfig("quests")
		local myHrp = ClientCtx.getHRP()
		local myPos = myHrp and myHrp.Position
		if not (qCfg and myPos) then return nil end

		local bestModel, bestGiverId, bestDef, bestScore = nil, nil, nil, -math.huge
		for _, g in ipairs(CollectionService:GetTagged("quest_giver")) do
			if g:IsA("Model") and g.Parent and not g:GetAttribute("leaving") then
				local qId = g:GetAttribute("quest")
				local gId = g:GetAttribute("giver_id")
				local gPos = ClientCtx.Progression.getModelPos(g)
				if type(qId) == "string" and type(gId) == "number" and gPos then
					local qDef = type(qCfg.get) == "function" and select(2, pcall(qCfg.get, qId)) or nil
					if type(qDef) == "table" then
						-- Skip boss missions in generic mission mode unless requested or boss is actually alive
						local skipBoss = false
						if qDef.kind == "boss" and priorityMode ~= "Boss Missions" then
							skipBoss = true
						end
						if not skipBoss then
							local d = (gPos - myPos).Magnitude
							local sc = TaskRunner.scoreMissionCandidate(qDef, myLevel, d, priorityMode, rankFilter)
							if sc > bestScore then
								bestScore = sc
								bestModel = g
								bestGiverId = gId
								bestDef = qDef
							end
						end
					end
				end
			end
		end
		return bestModel, bestGiverId, bestDef, bestScore
	end

	local function acceptQuestFromGiver(giverModel, giverId, isActiveFn)
		local gPos = ClientCtx.Progression.getModelPos(giverModel)
		if not gPos then return false end
		local hrp = ClientCtx.getHRP()
		if hrp and (gPos - hrp.Position).Magnitude > 9 then
			ClientCtx.moveToPos(gPos, 7, function()
				return (type(isActiveFn) == "function" and not isActiveFn()) or isGuardPaused() or not giverModel.Parent
			end)
		end
		if not giverModel.Parent then return false end
		SO.fire("quest_talk", giverId)
		task.wait(0.22)
		local ok = SO.fire("quest_accept", giverId)
		task.wait(0.18)
		SO.fire("quest_talk", 0)
		return ok
	end

	local function tryAutoSpendStats(now)
		local build = tostring(S.level.autoStats or "Off")
		if build == "Off" or (now - TaskRunner.lastStatSpendAt) < 1.5 then return end
		local pts = ClientCtx.Progression.getStatPoints()
		if pts <= 0 then return end
		TaskRunner.lastStatSpendAt = now

		local payload = { strength = 0, defense = 0, stamina = 0, power = 0, weapon = 0 }
		if build == "Taijutsu" then
			payload.strength = pts
		elseif build == "Ninjutsu" then
			payload.power = pts
		elseif build == "Weapon" then
			payload.weapon = pts
		elseif build == "Defense" then
			payload.defense = pts
		elseif build == "Chakra" then
			payload.stamina = pts
		elseif build == "Balanced" then
			local keys = { "strength", "defense", "power", "stamina", "weapon" }
			for i = 1, pts do
				local k = keys[((i - 1) % #keys) + 1]
				payload[k] = payload[k] + 1
			end
		else
			return
		end
		SO.fire("stats_add", payload)
	end

	local function tryPickupCollectibles(isActiveFn)
		local hrp = ClientCtx.getHRP()
		if not hrp then return false end
		-- Scan Workspace ProximityPrompts tagged or named for mission pickups
		for _, p in ipairs(Workspace:GetDescendants()) do
			if p:IsA("ProximityPrompt") and p.Enabled and p.Parent then
				local part = p.Parent:IsA("BasePart") and p.Parent or p.Parent:FindFirstChildWhichIsA("BasePart")
				local txt = (tostring(p.ActionText or "") .. " " .. tostring(p.ObjectText or "")):lower()
				if part and (txt:find("pick", 1, true) or txt:find("collect", 1, true) or txt:find("gather", 1, true) or txt:find("scroll", 1, true) or txt:find("herb", 1, true)) then
					if (part.Position - hrp.Position).Magnitude <= 350 then
						ClientCtx.moveToPos(part.Position, 6, function()
							return (type(isActiveFn) == "function" and not isActiveFn()) or isGuardPaused() or not p.Parent
						end)
						if type(fireproximityprompt) == "function" and p.Parent then
							pcall(fireproximityprompt, p)
							task.wait(0.35)
							return true
						end
					end
				end
			end
		end
		return false
	end

	-- Main Auto Leveling & Manual Missions Runner
	local lastStepT = os.clock()
	spawnLoop("AutoLevelAndMissions", function()
		local now = os.clock()
		local dt = math.clamp(now - lastStepT, 0.01, 0.2)
		lastStepT = now

		local levelOn = (S.level.enabled == true)
		local missionOn = (S.missions.enabled == true) and (not levelOn)
		if (not levelOn and not missionOn) or isGuardPaused() or not ClientCtx.isLocalAlive() then
			TaskRunner.status = isGuardPaused() and "Guard Paused" or "Idle"
			TaskRunner.targetText = "None"
			task.wait(0.25)
			return
		end

		local prog = ClientCtx.Progression
		local myLvl = prog.getLevel()
		if not TaskRunner.startLevel then
			TaskRunner.startLevel = myLvl
			TaskRunner.startTime = now
		end

		if levelOn then
			local targetLvl = tonumber(S.level.targetLevel) or 75
			if targetLvl > 0 and myLvl >= targetLvl then
				S.level.enabled = false
				ClientCtx.cancelMove()
				if ClientCtx.Toggles.LevelEnabled then
					pcall(ClientCtx.Toggles.LevelEnabled.SetValue, ClientCtx.Toggles.LevelEnabled, false)
				end
				notify("Auto Leveling", ("Reached Target Level %d!"):format(myLvl), 5)
				return
			end
			-- Keep Auto Parry locked ON when Leveling Auto Parry Lock is enabled
			if S.level.autoParryLock and not S.parry.enabled then
				S.parry.enabled = true
				if ClientCtx.Toggles.ParryEnabled then
					pcall(ClientCtx.Toggles.ParryEnabled.SetValue, ClientCtx.Toggles.ParryEnabled, true)
				end
			end
			tryAutoSpendStats(now)
		end

		local isActiveFn = function()
			return (levelOn and S.level.enabled) or (missionOn and S.missions.enabled)
		end

		-- Track active quest completion for missions/hour safety counter
		local curQ = prog.getActiveQuest()
		local curQId = curQ and curQ.id or nil
		if TaskRunner.lastQuestId and not curQId then
			SO.recordMissionComplete(now)
			TaskRunner.sessionsMissions = TaskRunner.sessionsMissions + 1
		end
		TaskRunner.lastQuestId = curQId

		-- Enable free repeats automatically when desired
		local wantRepeat = (levelOn and S.level.autoRepeat) or (missionOn and S.missions.autoRepeat)
		if wantRepeat and curQ and curQ.repeat_free_left and curQ.repeat_free_left > 0 and curQ.repeat_on ~= true and (now - TaskRunner.lastRepeatAt) > 2.5 then
			TaskRunner.lastRepeatAt = now
			SO.fire("quest_repeat", true)
		end

		-- 1) If no active quest, check AC mission pacing (< 82/hr) & pick best quest giver
		if not curQId then
			local okPace, paceWhy = SO.canStartMission(now)
			if not okPace then
				TaskRunner.status = paceWhy or "Pacing..."
				TaskRunner.targetText = "Waiting (AC Safe)"
				task.wait(1.0)
				return
			end
			local rankFilter = missionOn and S.missions.ranks or nil
			local prio = levelOn and tostring(S.level.priority or "Optimal XP/hr") or "Optimal XP/hr"
			local gModel, gId, gDef = findBestQuestGiver(myLvl, prio, rankFilter)
			if gModel and gId then
				TaskRunner.status = "Accepting: " .. tostring(gDef and gDef.id or gModel.Name)
				TaskRunner.targetText = gModel.Name
				acceptQuestFromGiver(gModel, gId, isActiveFn)
				task.wait(0.4)
				return
			end
			TaskRunner.status = "Waiting for Quest Giver..."
			TaskRunner.targetText = "None"
			task.wait(0.8)
			return
		end

		-- 2) Work on active quest: prioritize own mission enemies first, then collect prompts
		local ownMobs = prog.getQuestEnemies(true, nil)
		if #ownMobs > 0 then
			local target = ownMobs[1].model
			TaskRunner.status = "Mission Combat"
			TaskRunner.targetText = ("%s (%dm)"):format(target.Name, math.floor(ownMobs[1].dist))
			ClientCtx.Combat.engageTargetStep(target, dt, isActiveFn, {
				positionMode = levelOn and S.level.positionMode or S.farm.positionMode,
				attackDist   = levelOn and S.level.attackDist   or S.farm.attackDist,
				attachSpeed  = levelOn and S.level.attachSpeed  or S.farm.attachSpeed,
				orbitSpeed   = levelOn and S.level.orbitSpeed   or S.farm.orbitSpeed,
			}, false)
			RunService.Heartbeat:Wait()
			return
		end

		-- 3) Collect objective fallback (F/E rank collect missions)
		if (levelOn or S.missions.autoCollect) and tryPickupCollectibles(isActiveFn) then
			TaskRunner.status = "Collecting Objective"
			return
		end

		-- 4) If active quest has an area coordinate, glide there so enemies stream/spawn
		if curQ and typeof(curQ.area) == "Vector3" then
			local hrp = ClientCtx.getHRP()
			if hrp and (curQ.area - hrp.Position).Magnitude > 25 then
				TaskRunner.status = "Gliding to Mission Area"
				TaskRunner.targetText = tostring(curQId)
				ClientCtx.moveToPos(curQ.area, 16, function()
					if not isActiveFn() or isGuardPaused() then return true end
					return #prog.getQuestEnemies(true, 180) > 0
				end)
				return
			end
		end

		TaskRunner.status = "Waiting for Mission Spawns..."
		TaskRunner.targetText = tostring(curQId)
		task.wait(0.35)
	end)

	-- Auto World Boss & Kuromu Raid Runner (Premium-only in main_free.lua)
	local lastBossT = os.clock()
	spawnLoop("AutoBossAndKuromu", function()
		local now = os.clock()
		local dt = math.clamp(now - lastBossT, 0.01, 0.2)
		lastBossT = now

		local bossOn = (S.boss.enabled == true) and (ClientCtx.Edition ~= "Free")
		local kuromuOn = (S.boss.kuromuEnabled == true) and (ClientCtx.Edition ~= "Free")
		if (not bossOn and not kuromuOn) or isGuardPaused() or not ClientCtx.isLocalAlive() then
			TaskRunner.bossStatus = isGuardPaused() and "Guard Paused" or "Idle"
			TaskRunner.bossTarget = "None"
			task.wait(0.3)
			return
		end

		local prog = ClientCtx.Progression
		if kuromuOn then
			local bf = Workspace:FindFirstChild("bosses")
			local kuromu = bf and bf:FindFirstChild("Kuromu")
			if kuromu and prog.isAliveModel(kuromu) then
				TaskRunner.bossStatus = "Fighting Kuromu Raid"
				TaskRunner.bossTarget = "Kuromu"
				ClientCtx.Combat.engageTargetStep(kuromu, dt, function() return S.boss.kuromuEnabled == true end, {
					positionMode = S.boss.positionMode,
					attackDist = math.max(tonumber(S.boss.attackDist) or 4.2, 10),
					attachSpeed = 75,
				}, true)
				RunService.Heartbeat:Wait()
				return
			elseif S.boss.kuromuAwaken then
				local seloPos = prog.getLandmarkPos("kuromu_gate")
				if seloPos then
					TaskRunner.bossStatus = "Moving to Kuromu Seal"
					TaskRunner.bossTarget = "Selo"
					ClientCtx.moveToPos(seloPos, 8, function() return not S.boss.kuromuEnabled or isGuardPaused() end)
					local selo = Workspace:FindFirstChild("Selo", true)
					local prompt = selo and selo:FindFirstChildWhichIsA("ProximityPrompt", true)
					if prompt and type(fireproximityprompt) == "function" then
						pcall(fireproximityprompt, prompt)
					end
				end
			end
			TaskRunner.bossStatus = "Waiting for Kuromu..."
			task.wait(0.8)
			return
		end

		-- World Boss selection: respects S.boss.selected & avoidCrowded
		local active = prog.getActiveBosses()
		local chosen = nil
		for _, b in ipairs(active) do
			if S.boss.selected[b.name] ~= false then
				if (not S.boss.avoidCrowded) or b.nearbyPlayers <= (tonumber(S.boss.crowdMaxPlrs) or 1) then
					chosen = b
					break
				end
			end
		end

		if not chosen then
			TaskRunner.bossStatus = "Waiting for Uncrowded Boss..."
			TaskRunner.bossTarget = "None"
			task.wait(1.0)
			return
		end

		-- Optional Auto Boss Quest pickup if we have no active quest
		if S.boss.autoBossQuest and not prog.getActiveQuest() then
			for _, g in ipairs(CollectionService:GetTagged("quest_giver")) do
				if g:IsA("Model") and not g:GetAttribute("leaving") then
					local qId = tostring(g:GetAttribute("quest") or "")
					local gId = g:GetAttribute("giver_id")
					if type(gId) == "number" and qId:lower():find(chosen.name:lower():sub(1, 4), 1, true) then
						TaskRunner.bossStatus = "Accepting Boss Quest..."
						acceptQuestFromGiver(g, gId, function() return S.boss.enabled == true end)
						break
					end
				end
			end
		end

		TaskRunner.bossStatus = ("Fighting %s (%.0f%% share)"):format(chosen.name, chosen.share * 100)
		TaskRunner.bossTarget = ("%s · %d/%d HP"):format(chosen.name, math.floor(chosen.hp), math.floor(chosen.maxHp))
		ClientCtx.Combat.engageTargetStep(chosen.model, dt, function() return S.boss.enabled == true end, {
			positionMode = S.boss.positionMode,
			attackDist   = S.boss.attackDist,
			attachSpeed  = 75,
		}, true)
		RunService.Heartbeat:Wait()
	end)
end

-- ============================================================================
-- FLUFFY (SHINOBI ORIGINS) — 07 WORLD TASKS (CODES, DAILY, SPINS, SHOP, TRAVEL)
-- ============================================================================
do
	local WorldTasks = {
		status = "Idle",
		redeemedCodes = {},
		lastDailyAt = 0,
		lastFreeAt = 0,
		lastSpinAt = 0,
		lastShopAt = 0,
	}
	ClientCtx.WorldTasks = WorldTasks

	local TIER_ORDER = {
		common = 1,
		uncommon = 2,
		rare = 3,
		epic = 4,
		legendary = 5,
		mythic = 6,
	}

	function WorldTasks.redeemAllCodes()
		SO.fire("code_list_request")
		task.wait(0.6)
		local st = SO.getUIState()
		local list = (st and type(st.code_list) == "function") and select(2, pcall(st.code_list)) or nil
		local count = 0
		if type(list) == "table" and type(list.entries) == "table" then
			for _, entry in ipairs(list.entries) do
				if type(entry) == "table" and type(entry.id) == "string" and entry.status == "active" and not WorldTasks.redeemedCodes[entry.id] then
					WorldTasks.redeemedCodes[entry.id] = true
					if SO.fire("code_redeem", entry.id) then
						count = count + 1
						task.wait(0.35)
					end
				end
			end
		end
		notify("Codes", count > 0 and ("Submitted %d active code(s)!"):format(count) or "No unredeemed active codes found in code_list.", 3.5)
		return count
	end

	function WorldTasks.claimDailyAndFree()
		local claimed = 0
		local daily = ClientCtx.Progression.getDailyState()
		if type(daily) == "table" and daily.ready == true then
			if SO.fire("daily_claim") then claimed = claimed + 1; task.wait(0.3) end
		end
		local rolls = ClientCtx.Progression.getRollsState()
		if type(rolls) == "table" then
			if rolls.free_luck == true then
				if SO.fire("claim_free_luck") then claimed = claimed + 1; task.wait(0.3) end
			end
			-- Playtime Rewards (v86: 6 tiers up to 5h, bitmask checked via free_rewards.claimed(mask, idx))
			local frCfg = SO.sharedConfig("free_rewards")
			if type(frCfg) == "table" and type(frCfg.PLAYTIME) == "table" then
				local mask = tonumber(rolls.playtime_claimed) or 0
				local sessStart = tonumber(rolls.session_start) or 0
				local elapsed = (sessStart > 0) and (Workspace:GetServerTimeNow() - sessStart) or 0
				for idx, tier in ipairs(frCfg.PLAYTIME) do
					local already = (type(frCfg.claimed) == "function") and (select(2, pcall(frCfg.claimed, mask, idx)) == true) or false
					if (not already) and elapsed >= (tonumber(tier.at) or math.huge) then
						if SO.fire("claim_free_reward", tostring(idx)) then
							claimed = claimed + 1
							task.wait(0.35)
						end
					end
				end
			end
		end
		return claimed
	end

	function WorldTasks.buyShopItem(itemId, qty)
		local n = math.clamp(tonumber(qty) or 1, 1, 20)
		local bought = 0
		for _ = 1, n do
			if not isAliveEpoch() then break end
			if SO.fire("shop_buy", tostring(itemId)) then
				bought = bought + 1
				task.wait(0.18)
			else
				task.wait(0.25)
			end
		end
		return bought
	end

	function WorldTasks.glideToLandmark(key, label)
		local pos = ClientCtx.Progression.getLandmarkPos(key)
		if not pos then
			notify("Travel", "Location not found: " .. tostring(label or key), 3)
			return false
		end
		notify("Travel", ("Gliding to %s (%dm)..."):format(tostring(label or key), math.floor((pos - (ClientCtx.getHRP() and ClientCtx.getHRP().Position or pos)).Magnitude)), 3)
		regTask(task.spawn(function()
			ClientCtx.moveToPos(pos, 10)
		end))
		return true
	end

	-- Background World Automation Loop (Auto Daily/Free/Codes, Auto Ramen Restock & Auto Spin)
	spawnLoop("WorldTasksLoop", function()
		local now = os.clock()

		if S.world.autoClaimDaily or S.world.autoClaimFree then
			if (now - WorldTasks.lastDailyAt) >= 30 then
				WorldTasks.lastDailyAt = now
				WorldTasks.claimDailyAndFree()
			end
		end

		if S.world.autoRedeemCodes and (now - WorldTasks.lastFreeAt) >= 120 then
			WorldTasks.lastFreeAt = now
			WorldTasks.redeemAllCodes()
		end

		if S.world.autoBuyRamen and (now - WorldTasks.lastShopAt) >= 15 then
			local have = ClientCtx.Progression.getItemCount("ramen")
			local minNeed = tonumber(S.world.ramenMinCount) or 3
			if have < minNeed then
				WorldTasks.lastShopAt = now
				WorldTasks.buyShopItem("ramen", math.min(minNeed - have, 5))
			end
		end

		-- Auto Spin (Premium-only, stops as soon as current slot reaches target rarity tier!)
		if S.world.spinEnabled and ClientCtx.Edition ~= "Free" and (now - WorldTasks.lastSpinAt) >= 0.85 then
			local rollsSt = ClientCtx.Progression.getRollsState()
			local rollsCfg = SO.sharedConfig("rolls")
			if type(rollsSt) == "table" and (tonumber(rollsSt.spins) or 0) > 0 then
				local kind = tostring(S.world.spinKind or "bloodline")
				local slot = math.clamp(tonumber(S.world.spinSlot) or 1, 1, 4)
				local book = rollsSt[kind]
				local curId = type(book) == "table" and type(book.slots) == "table" and book.slots[slot] or ""
				local curRarity = "common"
				if type(rollsCfg) == "table" and type(rollsCfg.rarity_of) == "function" and curId ~= "" then
					local okR, rStr = pcall(rollsCfg.rarity_of, kind, curId)
					if okR and type(rStr) == "string" then curRarity = rStr:lower() end
				end
				local targetOrd = TIER_ORDER[tostring(S.world.spinTargetTier or "legendary"):lower()] or 5
				local curOrd = TIER_ORDER[curRarity] or 0
				if curOrd >= targetOrd then
					S.world.spinEnabled = false
					if ClientCtx.Toggles.AutoSpinEnabled then
						pcall(ClientCtx.Toggles.AutoSpinEnabled.SetValue, ClientCtx.Toggles.AutoSpinEnabled, false)
					end
					notify("Auto Spin", ("Stopped! Slot %d hit %s (%s)"):format(slot, tostring(curId), curRarity:upper()), 5)
				else
					WorldTasks.lastSpinAt = now
					WorldTasks.status = ("Spinning %s Slot %d (%d spins left)"):format(kind, slot, tonumber(rollsSt.spins) or 0)
					SO.fire("roll_request", { kind = kind, slot = slot })
				end
			else
				WorldTasks.status = "Out of Spins"
			end
		end

		task.wait(0.4)
	end)
end

-- ============================================================================
-- FLUFFY (SHINOBI ORIGINS) — 08 CHARACTER SURVIVAL, GUARDS & ESP V2
-- ============================================================================
do
	local Guards = {
		staffDetected      = false,
		staffName          = "",
		staffReason        = "",
		staffGuardPaused   = false,
		playerGuardPaused  = false,
		nearbyPlayerName   = "",
		lastRamenAt        = 0,
		lastSubAt          = 0,
		lastAfkAt          = 0,
		origLighting       = nil,
	}
	ClientCtx.Guards = Guards

	function Guards.isPlayerStaff(plr)
		if typeof(plr) ~= "Instance" or not plr:IsA("Player") then return false end
		local meta = ClientCtx.STAFF_META
		if meta.developers[plr.UserId] or meta.seededStaff[plr.UserId] then
			return true, "Known Developer/Staff"
		end
		local perms = plr:GetAttribute(meta.permsAttribute)
		if type(perms) == "string" and perms ~= "" then
			return true, "admin_perms=" .. perms
		end
		local viewAs = plr:GetAttribute(meta.viewAsAttribute)
		if type(viewAs) == "string" and viewAs ~= "" then
			return true, "admin_view_as=" .. viewAs
		end
		local okR, rank = pcall(plr.GetRankInGroup, plr, meta.groupId)
		if okR and type(rank) == "number" and rank >= meta.devRank then
			return true, "GroupRank=" .. tostring(rank)
		end
		return false
	end

	function Guards.isPaused()
		return Guards.staffGuardPaused == true or Guards.playerGuardPaused == true
	end

	-- Staff & Player Proximity Monitor
	local lastStaffAlertAt = 0
	local lastStaffHopAt = 0
	spawnLoop("SafetyGuards", function()
		local now = os.clock()
		local foundStaff, staffPlr, staffWhy = false, nil, ""
		if S.guard.staffGuard then
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LocalPlayer then
					local isSt, why = Guards.isPlayerStaff(p)
					if isSt then
						foundStaff, staffPlr, staffWhy = true, p, why or "Staff"
						break
					end
				end
			end
		end

		Guards.staffDetected = foundStaff
		Guards.staffName = staffPlr and staffPlr.Name or ""
		Guards.staffReason = staffWhy
		if foundStaff then
			local act = tostring(S.guard.staffAction or "Pause")
			Guards.staffGuardPaused = (act == "Pause" or act == "Hop")
			if (now - lastStaffAlertAt) > 15 then
				lastStaffAlertAt = now
				notify("Staff Guard", ("Detected %s (%s) — Action: %s"):format(Guards.staffName, staffWhy, act), 5)
				if type(ClientCtx.sendWebhook) == "function" then
					ClientCtx.sendWebhook(
						"Staff Detected",
						("Player `%s` (%s) detected in server `%s`. Action: **%s**"):format(Guards.staffName, staffWhy, tostring(game.JobId), act),
						15548997
					)
				end
			end
			if act == "Hop" and (now - lastStaffHopAt) > 12 and type(ClientCtx.hopServer) == "function" then
				lastStaffHopAt = now
				ClientCtx.hopServer("lowest_pop")
			end
		else
			Guards.staffGuardPaused = false
		end

		local proxPaused, proxName = false, ""
		if S.guard.playerProximity then
			local hrp = ClientCtx.getHRP()
			local lim = tonumber(S.guard.proximityRange) or 80
			if hrp then
				for _, p in ipairs(Players:GetPlayers()) do
					if p ~= LocalPlayer and p.Character then
						local phrp = p.Character:FindFirstChild("HumanoidRootPart")
						if phrp and (phrp.Position - hrp.Position).Magnitude <= lim then
							proxPaused = true
							proxName = p.Name
							break
						end
					end
				end
			end
		end
		Guards.playerGuardPaused = proxPaused
		Guards.nearbyPlayerName = proxName
		task.wait(0.8)
	end)

	-- Character Survival, Camera & Lighting Loop
	spawnLoop("CharacterSurvival", function()
		local now = os.clock()
		local ch = ClientCtx.getChar()
		local hum = ClientCtx.getHum(ch)
		if ch and hum and hum.Health > 0 and hum.MaxHealth > 0 then
			-- Auto Eat Ramen via Blink item_action({ action = "use", id = "ramen" })
			if S.player.autoRamen and (now - Guards.lastRamenAt) >= 4.0 then
				local pct = (hum.Health / hum.MaxHealth) * 100
				if pct <= (tonumber(S.player.ramenHpPct) or 55) then
					local hasRamen = true
					local st = SO.getUIState()
					if st and type(st.profile) == "function" then
						local okP, prof = pcall(st.profile)
						if okP and type(prof) == "table" and type(prof.items) == "table" then
							hasRamen = false
							for _, it in ipairs(prof.items) do
								if type(it) == "table" and it.id == "ramen" and (tonumber(it.count) or 0) > 0 then
									hasRamen = true
									break
								end
							end
						end
					end
					if hasRamen then
						Guards.lastRamenAt = now
						SO.fire("item_action", { action = "use", id = "ramen" })
					end
				end
			end

			-- Auto Substitution (v86: escape stunned/ragdolled combos via Blink substitute(Vector3), 35s CD)
			if S.player.autoSub and (now - Guards.lastSubAt) >= 35.5 then
				local srvNow = Workspace:GetServerTimeNow()
				local stunU = tonumber(ch:GetAttribute("stun_until")) or 0
				local ragU = tonumber(ch:GetAttribute("ragdoll_until")) or 0
				if srvNow < stunU or srvNow < ragU then
					local hrp = ClientCtx.getHRP(ch)
					local dir = hrp and (-hrp.CFrame.LookVector) or Vector3.new(0, 0, 1)
					if SO.fire("substitute", Vector3.new(dir.X, 0, dir.Z).Unit) then
						Guards.lastSubAt = now
					end
				end
			end

			-- Camera FOV (only when explicitly enabled so game speed_fx/Kuromu/SkillTree FOV never stutters) & Max Zoom Unlock
			if S.player.customFov then
				local cam = Workspace.CurrentCamera
				if cam then
					local targetFov = math.clamp(tonumber(S.player.fov) or 70, 50, 110)
					if math.abs(cam.FieldOfView - targetFov) > 0.5 then
						cam.FieldOfView = targetFov
					end
				end
			end
			if S.player.unlockZoom and LocalPlayer.CameraMaxZoomDistance < 400 then
				LocalPlayer.CameraMaxZoomDistance = 400
			end
		end

		-- Lighting: Fullbright & No Fog
		if S.player.fullbright or S.player.noFog then
			if not Guards.origLighting then
				Guards.origLighting = {
					Brightness = Lighting.Brightness,
					ClockTime = Lighting.ClockTime,
					FogEnd = Lighting.FogEnd,
					GlobalShadows = Lighting.GlobalShadows,
				}
			end
			if S.player.fullbright then
				Lighting.Brightness = 2.2
				Lighting.ClockTime = 14
				Lighting.GlobalShadows = false
			end
			if S.player.noFog then
				Lighting.FogEnd = 100000
			end
		elseif Guards.origLighting then
			Lighting.Brightness = Guards.origLighting.Brightness
			Lighting.ClockTime = Guards.origLighting.ClockTime
			Lighting.FogEnd = Guards.origLighting.FogEnd
			Lighting.GlobalShadows = Guards.origLighting.GlobalShadows
			Guards.origLighting = nil
		end

		-- Safe VirtualUser Anti-AFK (every 4 minutes)
		if S.player.antiAfk and (now - Guards.lastAfkAt) >= 240 then
			Guards.lastAfkAt = now
			pcall(function()
				local vu = game:GetService("VirtualUser")
				vu:CaptureController()
				vu:ClickButton2(Vector2.new())
			end)
		end

		task.wait(0.35)
	end)

	-- ========================================================================
	-- CLEAN TOGGLEABLE ESP V2 (BILLBOARD POOL)
	-- Categories: Players, Bosses, Quest Enemies, Quest Givers, Training Posts
	-- ========================================================================
	local espGui = nil
	local espSlots = {}
	local espHighlights = {}

	local function ensureEspGui()
		if espGui and espGui.Parent then return espGui end
		local parent = nil
		if type(gethui) == "function" then
			local okH, hui = pcall(gethui)
			if okH and hui then parent = hui end
		end
		parent = parent or CoreGui
		local sg = Instance.new("ScreenGui")
		sg.Name = "ShinobiEspGui"
		sg.ResetOnSpawn = false
		sg.IgnoreGuiInset = true
		sg.DisplayOrder = 100
		pcall(function() sg:SetAttribute("FluffyOwner", "ShinobiOrigins") end)
		sg.Parent = parent
		espGui = sg
		return sg
	end

	local function clearEsp()
		for k, bb in pairs(espSlots) do
			pcall(function() bb:Destroy() end)
			espSlots[k] = nil
		end
		for k, hl in pairs(espHighlights) do
			pcall(function() hl:Destroy() end)
			espHighlights[k] = nil
		end
	end

	local function setNetHighlight(model, enable)
		local hl = espHighlights[model]
		if enable then
			if not hl or not hl.Parent then
				hl = Instance.new("Highlight")
				hl.Name = "FluffyInstaKillHL"
				hl.FillColor = Color3.fromRGB(50, 255, 110)
				hl.OutlineColor = Color3.fromRGB(170, 255, 195)
				hl.FillTransparency = 0.58
				hl.OutlineTransparency = 0
				hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				hl.Adornee = model
				hl.Parent = ensureEspGui()
				espHighlights[model] = hl
			else
				hl.Adornee = model
				hl.Enabled = true
			end
		elseif hl then
			pcall(function() hl:Destroy() end)
			espHighlights[model] = nil
		end
	end

	local function upsertTag(key, adornee, title, subtitle, accentColor)
		local root = ensureEspGui()
		local bb = espSlots[key]
		if not bb or not bb.Parent then
			bb = Instance.new("BillboardGui")
			bb.Name = "EspTag"
			bb.Size = UDim2.fromOffset(170, 38)
			bb.StudsOffsetWorldSpace = Vector3.new(0, 3.6, 0)
			bb.AlwaysOnTop = true
			bb.LightInfluence = 0
			bb.MaxDistance = tonumber(S.esp.maxDistance) or 2500
			bb.Parent = root

			local bg = Instance.new("Frame")
			bg.Name = "Bg"
			bg.Size = UDim2.fromScale(1, 1)
			bg.BackgroundColor3 = Color3.fromRGB(14, 15, 20)
			bg.BackgroundTransparency = 0.25
			bg.BorderSizePixel = 0
			bg.Parent = bb
			Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 6)
			local st = Instance.new("UIStroke", bg)
			st.Name = "Stroke"
			st.Thickness = 1.2
			st.Color = accentColor

			local l1 = Instance.new("TextLabel")
			l1.Name = "Title"
			l1.Size = UDim2.new(1, -8, 0, 18)
			l1.Position = UDim2.fromOffset(4, 2)
			l1.BackgroundTransparency = 1
			l1.Font = Enum.Font.GothamBold
			l1.TextSize = 11
			l1.TextColor3 = accentColor
			l1.TextTruncate = Enum.TextTruncate.AtEnd
			l1.Parent = bg

			local l2 = Instance.new("TextLabel")
			l2.Name = "Sub"
			l2.Size = UDim2.new(1, -8, 0, 14)
			l2.Position = UDim2.fromOffset(4, 20)
			l2.BackgroundTransparency = 1
			l2.Font = Enum.Font.Gotham
			l2.TextSize = 10
			l2.TextColor3 = Color3.fromRGB(220, 224, 236)
			l2.TextTruncate = Enum.TextTruncate.AtEnd
			l2.Parent = bg

			espSlots[key] = bb
		end
		bb.Adornee = adornee
		bb.MaxDistance = tonumber(S.esp.maxDistance) or 2500
		local bg = bb:FindFirstChild("Bg")
		if bg then
			local l1 = bg:FindFirstChild("Title")
			local l2 = bg:FindFirstChild("Sub")
			local st = bg:FindFirstChild("Stroke")
			if l1 then l1.Text = title; l1.TextColor3 = accentColor end
			if l2 then l2.Text = subtitle end
			if st then st.Color = accentColor end
		end
	end

	spawnLoop("EspRefresh", function()
		if not S.esp.enabled and not S.esp.instaKillNet then
			if next(espSlots) ~= nil or next(espHighlights) ~= nil then clearEsp() end
			task.wait(0.35)
			return
		end
		local myHrp = ClientCtx.getHRP()
		local myPos = myHrp and myHrp.Position
		local maxD = tonumber(S.esp.maxDistance) or 2500
		local active = {}
		local activeHL = {}
		local prog = ClientCtx.Progression

		local function distStr(pos)
			if not myPos then return "" end
			return ("%dm"):format(math.floor((pos - myPos).Magnitude))
		end

		if S.esp.enabled and S.esp.players then
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LocalPlayer and p.Character then
					local phrp = p.Character:FindFirstChild("HumanoidRootPart")
					local phum = p.Character:FindFirstChildOfClass("Humanoid")
					if phrp and phum and phum.Health > 0 and (not myPos or (phrp.Position - myPos).Magnitude <= maxD) then
						local isSt = Guards.isPlayerStaff(p)
						local col = isSt and Color3.fromRGB(255, 85, 85) or Color3.fromRGB(115, 200, 255)
						local title = isSt and ("[STAFF] " .. p.Name) or p.Name
						local sub = ("HP %d/%d · %s"):format(math.floor(phum.Health), math.floor(phum.MaxHealth), distStr(phrp.Position))
						active[p.Character] = true
						upsertTag(p.Character, phrp, title, sub, col)
					end
				end
			end
		end

		if (S.esp.enabled and S.esp.bosses) or S.esp.instaKillNet then
			local bf = Workspace:FindFirstChild("bosses")
			if bf then
				for _, b in ipairs(bf:GetChildren()) do
					local bhrp = b:FindFirstChild("HumanoidRootPart") or b.PrimaryPart
					local bhum = b:FindFirstChildOfClass("Humanoid")
					if bhrp and bhum and bhum.Health > 0 then
						local owned = prog and prog.isOwnedByClient(b) == true
						if S.esp.instaKillNet and owned then
							activeHL[b] = true
							setNetHighlight(b, true)
						end
						if (S.esp.enabled and S.esp.bosses) or (S.esp.instaKillNet and owned) then
							local share = tonumber(b:GetAttribute("damage_" .. tostring(LocalPlayer.UserId))) or 0
							local netTag = S.esp.instaKillNet and (owned and " · NET: YOU" or " · NET: SRV") or ""
							local col = (S.esp.instaKillNet and owned) and Color3.fromRGB(70, 255, 115) or Color3.fromRGB(255, 95, 95)
							local title = (S.esp.instaKillNet and owned) and ("[INSTA-KILL BOSS] " .. b.Name) or ("[BOSS] " .. b.Name)
							local sub = ("HP %d/%d · %.0f%%%s · %s"):format(math.floor(bhum.Health), math.floor(bhum.MaxHealth), share * 100, netTag, distStr(bhrp.Position))
							active[b] = true
							upsertTag(b, bhrp, title, sub, col)
						end
					end
				end
			end
		end

		if (S.esp.enabled and S.esp.questEnemies) or S.esp.instaKillNet then
			local qe = Workspace:FindFirstChild("quest_enemies")
			if qe then
				for _, m in ipairs(qe:GetChildren()) do
					local mhrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
					local mhum = m:FindFirstChildOfClass("Humanoid")
					if mhrp and mhum and mhum.Health > 0 and (not myPos or (mhrp.Position - myPos).Magnitude <= maxD) then
						local owned = prog and prog.isOwnedByClient(m) == true
						if S.esp.instaKillNet and owned then
							activeHL[m] = true
							setNetHighlight(m, true)
						end
						if (S.esp.enabled and S.esp.questEnemies) or (S.esp.instaKillNet and owned) then
							local mine = (m:GetAttribute("mission_owner") == LocalPlayer.UserId) or (m:GetAttribute("owner") == LocalPlayer.UserId)
							local col = (S.esp.instaKillNet and owned) and Color3.fromRGB(70, 255, 115)
								or (mine and Color3.fromRGB(255, 210, 80) or Color3.fromRGB(220, 150, 95))
							local lv = tostring(m:GetAttribute("level") or "?")
							local tag = (S.esp.instaKillNet and owned) and ("[INSTA-KILL] " .. m.Name)
								or (mine and ("[MY MOB] " .. m.Name) or m.Name)
							local netTag = S.esp.instaKillNet and (owned and " · NET: YOU" or " · NET: SRV") or ""
							local sub = ("Lv.%s · %d/%d%s · %s"):format(lv, math.floor(mhum.Health), math.floor(mhum.MaxHealth), netTag, distStr(mhrp.Position))
							active[m] = true
							upsertTag(m, mhrp, tag, sub, col)
						end
					end
				end
			end
		end

		if S.esp.enabled and S.esp.questGivers then
			for _, g in ipairs(CollectionService:GetTagged("quest_giver")) do
				if g:IsA("Model") and not g:GetAttribute("leaving") then
					local ghrp = g:FindFirstChild("HumanoidRootPart") or g.PrimaryPart
					if ghrp and (not myPos or (ghrp.Position - myPos).Magnitude <= maxD) then
						local qId = tostring(g:GetAttribute("quest") or "Quest")
						active[g] = true
						upsertTag(g, ghrp, "[QUEST] " .. g.Name, qId .. " · " .. distStr(ghrp.Position), Color3.fromRGB(120, 240, 150))
					end
				end
			end
		end

		if S.esp.enabled and S.esp.trainingPosts then
			local tp = Workspace:FindFirstChild("training_posts")
			if tp then
				for _, post in ipairs(tp:GetChildren()) do
					local phrp = post:FindFirstChild("HumanoidRootPart") or post.PrimaryPart or post:FindFirstChildWhichIsA("BasePart")
					if phrp and (not myPos or (phrp.Position - myPos).Magnitude <= math.min(maxD, 400)) then
						active[post] = true
						upsertTag(post, phrp, "[POST] Training Post", distStr(phrp.Position), Color3.fromRGB(180, 165, 255))
					end
				end
			end
		end

		for key, bb in pairs(espSlots) do
			if not active[key] or (typeof(key) == "Instance" and not key.Parent) then
				pcall(function() bb:Destroy() end)
				espSlots[key] = nil
			end
		end
		for key, hl in pairs(espHighlights) do
			if not activeHL[key] or (typeof(key) == "Instance" and not key.Parent) then
				pcall(function() hl:Destroy() end)
				espHighlights[key] = nil
			end
		end

		task.wait(0.25)
	end)

	table.insert(ClientCtx.Cleanups, function()
		clearEsp()
		if espGui then pcall(function() espGui:Destroy() end); espGui = nil end
		if Guards.origLighting then
			pcall(function()
				Lighting.Brightness = Guards.origLighting.Brightness
				Lighting.ClockTime = Guards.origLighting.ClockTime
				Lighting.FogEnd = Guards.origLighting.FogEnd
				Lighting.GlobalShadows = Guards.origLighting.GlobalShadows
			end)
		end
	end)
end

-- ============================================================================
-- FLUFFY (SHINOBI ORIGINS) — 09 SESSION, WEBHOOK, RADAR HUD, HOP & PERF
-- ============================================================================
do
	local Session = {
		startedAt = os.clock(),
		threeDOff = false,
	}
	ClientCtx.Session = Session

	-- Discord Webhook (validates Discord URL, non-blocking)
	local function isValidWebhookUrl(url)
		if type(url) ~= "string" then return false end
		local u = url:match("^%s*(.-)%s*$")
		return u:match("^https://discord%.com/api/webhooks/%d+/[%w%-%_]+$") ~= nil
			or u:match("^https://canary%.discord%.com/api/webhooks/%d+/[%w%-%_]+$") ~= nil
			or u:match("^https://ptb%.discord%.com/api/webhooks/%d+/[%w%-%_]+$") ~= nil
	end

	function ClientCtx.sendWebhook(title, desc, colorDec, opts)
		opts = opts or {}
		if not S.guard.webhookEnabled and not opts.force then return false end
		local url = tostring(S.guard.webhookUrl or ""):match("^%s*(.-)%s*$")
		if not isValidWebhookUrl(url) then return false end
		local reqFn = request or http_request or (syn and syn.request)
		if type(reqFn) ~= "function" then return false end
		local payload = HttpService:JSONEncode({
			username = "Fluffy · Shinobi Origins",
			embeds = {
				{
					title = tostring(title or "Shinobi Origins"),
					description = tostring(desc or ""),
					color = tonumber(colorDec) or 5793266,
					footer = { text = ("Fluffy v%s · %s"):format(tostring(ClientCtx.Version), LocalPlayer.Name) },
				},
			},
		})
		task.spawn(function()
			pcall(reqFn, {
				Url = url,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = payload,
			})
		end)
		return true
	end

	-- Server Hop & Rejoin
	local hopInFlightUntil = 0
	local hopTried = {}

	function ClientCtx.rejoinServer()
		notify("Server", "Rejoining current server...", 3)
		pcall(TeleportService.TeleportToPlaceInstance, TeleportService, game.PlaceId, game.JobId, LocalPlayer)
	end

	function ClientCtx.hopServer(mode)
		local now = os.clock()
		if now < hopInFlightUntil then return end
		hopInFlightUntil = now + 8
		if mode == "matchmaker" then
			notify("Server Hop", "Matchmaking via Roblox GeoIP (nearest region)...", 3.5)
			task.spawn(function()
				pcall(TeleportService.Teleport, TeleportService, game.PlaceId, LocalPlayer)
			end)
			return
		end
		notify("Server Hop", "Searching for lowest-pop public server...", 3.5)
		regTask(task.spawn(function()
			local list = {}
			local cursor = ""
			for _ = 1, 2 do
				if not isAliveEpoch() then return end
				local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s"):format(
					game.PlaceId,
					cursor ~= "" and ("&cursor=" .. HttpService:UrlEncode(cursor)) or ""
				)
				local ok, raw = pcall(function() return game:HttpGet(url) end)
				if not (ok and type(raw) == "string") then break end
				local okJ, data = pcall(HttpService.JSONDecode, HttpService, raw)
				if not (okJ and type(data) == "table" and type(data.data) == "table") then break end
				for _, srv in ipairs(data.data) do
					if type(srv) == "table" and srv.id and srv.id ~= game.JobId and not hopTried[srv.id] then
						local playing = tonumber(srv.playing) or 0
						local maxP = tonumber(srv.maxPlayers) or 999
						if playing > 0 and playing < (maxP - 1) then
							list[#list + 1] = { id = srv.id, playing = playing, ping = tonumber(srv.ping) or 9999 }
						end
					end
				end
				cursor = type(data.nextPageCursor) == "string" and data.nextPageCursor or ""
				if cursor == "" then break end
			end
			table.sort(list, function(a, b)
				if a.playing ~= b.playing then return a.playing < b.playing end
				return a.ping < b.ping
			end)
			for _, srv in ipairs(list) do
				hopTried[srv.id] = true
				local okT = pcall(TeleportService.TeleportToPlaceInstance, TeleportService, game.PlaceId, srv.id, LocalPlayer)
				if okT then return end
			end
			pcall(TeleportService.Teleport, TeleportService, game.PlaceId, LocalPlayer)
		end))
	end

	-- Auto Re-Execute via queue_on_teleport
	local function setupAutoReexec()
		local qot = queue_on_teleport or (syn and syn.queue_on_teleport)
		if type(qot) ~= "function" then return false end
		local isFree = (ClientCtx.Edition == "Free")
		local fileName = isFree and "main_free.lua" or "main.lua"
		local snippet = ([[
			local n = tostring(os.time()) .. "-" .. tostring(math.random(100000,999999))
			local s = game:HttpGet("https://raw.githubusercontent.com/bevankeren/shinobiorigins/refs/heads/main/%s?c=" .. n)
			if type(s) == "string" and #s > 100 then loadstring(s)() end
		]]):format(fileName)
		local ok = pcall(qot, snippet)
		return ok
	end
	ClientCtx.setupAutoReexec = setupAutoReexec

	-- 2D Minimap Radar HUD
	local radarGui, radarCanvas = nil, nil
	local radarDots = {}

	local function ensureRadar()
		if radarGui and radarGui.Parent then return radarGui end
		local parent = nil
		if type(gethui) == "function" then
			local okH, hui = pcall(gethui)
			if okH and hui then parent = hui end
		end
		parent = parent or CoreGui
		local sg = Instance.new("ScreenGui")
		sg.Name = "ClientRadarGui"
		sg.ResetOnSpawn = false
		sg.IgnoreGuiInset = true
		sg.DisplayOrder = 102
		pcall(function() sg:SetAttribute("FluffyOwner", "ShinobiOrigins") end)
		sg.Parent = parent

		local box = Instance.new("Frame")
		box.Name = "Box"
		box.Size = UDim2.fromOffset(164, 164)
		box.Position = UDim2.new(1, -184, 0, 20)
		box.BackgroundColor3 = Color3.fromRGB(12, 13, 18)
		box.BackgroundTransparency = 0.16
		box.BorderSizePixel = 0
		box.Parent = sg
		Instance.new("UICorner", box).CornerRadius = UDim.new(0, 10)
		local st = Instance.new("UIStroke", box)
		st.Color = Color3.fromRGB(48, 52, 66)

		local selfDot = Instance.new("Frame")
		selfDot.Size = UDim2.fromOffset(7, 7)
		selfDot.AnchorPoint = Vector2.new(0.5, 0.5)
		selfDot.Position = UDim2.fromScale(0.5, 0.5)
		selfDot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		selfDot.BorderSizePixel = 0
		selfDot.ZIndex = 5
		selfDot.Parent = box
		Instance.new("UICorner", selfDot).CornerRadius = UDim.new(1, 0)

		radarGui = sg
		radarCanvas = box
		return sg
	end

	local function setRadarDot(idx, rx, rz, col, sz)
		local dot = radarDots[idx]
		if not dot or not dot.Parent then
			dot = Instance.new("Frame")
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.BorderSizePixel = 0
			dot.ZIndex = 4
			dot.Parent = radarCanvas
			Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
			radarDots[idx] = dot
		end
		dot.Visible = true
		dot.Size = UDim2.fromOffset(sz, sz)
		dot.BackgroundColor3 = col
		dot.Position = UDim2.fromScale(0.5 + rx * 0.45, 0.5 + rz * 0.45)
	end

	spawnLoop("RadarHud", function()
		if not S.hud.radar then
			if radarGui then radarGui.Enabled = false end
			task.wait(0.35)
			return
		end
		ensureRadar()
		radarGui.Enabled = true
		local hrp = ClientCtx.getHRP()
		local cam = Workspace.CurrentCamera
		if hrp and cam then
			local look = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
			local yaw = look.Magnitude > 0.05 and math.atan2(look.X, -look.Z) or 0
			local cosY, sinY = math.cos(-yaw), math.sin(-yaw)
			local range = 300
			local idx = 0

			local function plot(pos, col, sz)
				local dx, dz = pos.X - hrp.Position.X, pos.Z - hrp.Position.Z
				local rx = (dx * cosY - dz * sinY) / range
				local rz = (dx * sinY + dz * cosY) / range
				local mag = math.sqrt(rx * rx + rz * rz)
				if mag > 1 then rx, rz = rx / mag, rz / mag end
				idx = idx + 1
				setRadarDot(idx, rx, rz, col, sz)
			end

			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
					plot(p.Character.HumanoidRootPart.Position, Color3.fromRGB(115, 200, 255), 5)
				end
			end
			local bf = Workspace:FindFirstChild("bosses")
			if bf then
				for _, b in ipairs(bf:GetChildren()) do
					local bhrp = b:FindFirstChild("HumanoidRootPart") or b.PrimaryPart
					if bhrp then plot(bhrp.Position, Color3.fromRGB(255, 85, 85), 7) end
				end
			end
			local qe = Workspace:FindFirstChild("quest_enemies")
			if qe then
				for _, m in ipairs(qe:GetChildren()) do
					local mhrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
					if mhrp and (mhrp.Position - hrp.Position).Magnitude <= range then
						local mine = m:GetAttribute("mission_owner") == LocalPlayer.UserId
						plot(mhrp.Position, mine and Color3.fromRGB(255, 210, 80) or Color3.fromRGB(220, 140, 80), 4)
					end
				end
			end
			for i = idx + 1, #radarDots do
				radarDots[i].Visible = false
			end
		end
		task.wait(0.15)
	end)

	-- Low-Power / FPS Cap / 3D Rendering Toggle
	local function applyPerf()
		local cap = tonumber(S.perf.fpsCap) or 0
		if S.perf.lowPower and (cap == 0 or cap > 25) then cap = 25 end
		if type(setfpscap) == "function" then
			pcall(setfpscap, cap > 0 and cap or 240)
		end
		local wantOff = (S.perf.disable3d == true)
		if wantOff ~= Session.threeDOff then
			Session.threeDOff = wantOff
			pcall(RunService.Set3dRenderingEnabled, RunService, not wantOff)
		end
	end
	ClientCtx.applyPerf = applyPerf

	table.insert(ClientCtx.Cleanups, function()
		if radarGui then pcall(function() radarGui:Destroy() end); radarGui = nil end
		if Session.threeDOff then
			pcall(RunService.Set3dRenderingEnabled, RunService, true)
			Session.threeDOff = false
		end
		if type(setfpscap) == "function" then pcall(setfpscap, 240) end
	end)
end

-- ============================================================================
-- FLUFFY (SHINOBI ORIGINS) — 09 BRAND LOGO ASSET LOADER
-- ============================================================================
do
	local branding = {
		asset = "assets/fluffy-logo-ui.png",
		url   = "https://raw.githubusercontent.com/bevankeren/eldforge/refs/heads/main/assets/fluffy-logo-ui.png",
		cache = "ClientBrandLogo-a15c144f340e.png",
		bytes = 49117,
		state = "UNRESOLVED",
	}
	ClientCtx.Branding = branding

	local function validLogo(data)
		return type(data) == "string" and #data == branding.bytes
			and data:sub(1, 8) == "\137PNG\r\n\26\n"
	end

	function ClientCtx.resolveBrandLogo(allowNetwork)
		if branding.image then return branding.image end
		local register = getcustomasset or getsynasset
		if type(register) ~= "function" then
			branding.state = "UNSUPPORTED_CUSTOM_ASSETS"
			return nil
		end
		local function loadFile(path)
			if type(isfile) == "function" then
				local ok, exists = pcall(isfile, path)
				if not ok or not exists then return nil end
			elseif type(readfile) ~= "function" then
				return nil
			end
			if type(readfile) == "function" then
				local okR, data = pcall(readfile, path)
				if not okR or not validLogo(data) then return nil end
			end
			local pub = path
			if path ~= branding.cache and type(readfile) == "function" and type(writefile) == "function" then
				local copied = pcall(function() writefile(branding.cache, readfile(path)) end)
				if copied then pub = branding.cache end
			end
			local okReg, img = pcall(register, pub)
			if okReg and type(img) == "string" and img ~= "" then
				branding.image, branding.state = img, "REGISTERED"
				return img
			end
			return nil
		end

		for _, path in ipairs({ branding.cache, branding.asset, "shinobiorigins/" .. branding.asset, "linkstart/" .. branding.asset, "eldforge/" .. branding.asset }) do
			local img = loadFile(path)
			if img then return img end
		end
		if allowNetwork == false or type(writefile) ~= "function" then return nil end
		local okNet, data = pcall(function() return game:HttpGet(branding.url) end)
		if okNet and validLogo(data) then
			pcall(writefile, branding.cache, data)
			return loadFile(branding.cache)
		end
		return nil
	end

	function ClientCtx.styleBrandLogoImages(img)
		if not img or not ClientCtx.Library or not ClientCtx.Library.ScreenGui then return end
		pcall(function()
			for _, desc in ipairs(ClientCtx.Library.ScreenGui:GetDescendants()) do
				if desc:IsA("ImageLabel") and desc.Image == img then
					desc.ScaleType = Enum.ScaleType.Fit
				end
			end
		end)
	end
end

-- ============================================================================
-- FLUFFY (SHINOBI ORIGINS) — 10 UI BUILDER (BEVERLYLIB / OBSIDIAN-PLATINUM)
-- 4 Modules | 13 Sub-Tabs | Zero-Slop Verified Game Controls
-- ============================================================================
do
	local ui = {}
	ClientCtx.UI = ui

	local curFps = 60
	regConn(RunService.RenderStepped:Connect(function(dt)
		if dt > 0.001 then
			curFps = curFps * 0.9 + (1 / dt) * 0.1
		end
	end))

	local isFreeEdition = (ClientCtx.Edition == "Free")
	local editionBadge  = isFreeEdition and ("v" .. S.version .. " Free") or ("v" .. S.version)
	local brandLogo     = type(ClientCtx.resolveBrandLogo) == "function" and ClientCtx.resolveBrandLogo(false) or nil

	local Window = Library:CreateWindow({
		Title                  = "Fluffy",
		Icon                   = brandLogo,
		IconSize               = UDim2.fromOffset(22, 22),
		Version                = isFreeEdition and "Shinobi Origins Free" or "Shinobi Origins",
		TabLayout              = "Top",
		IconRail               = true,
		ExpandIconRail         = true,
		ModuleAccents          = true,
		AdaptiveColumns        = true,
		ShowProfile            = true,
		Username               = true,
		Badge                  = editionBadge,
		ScriptStatus           = true,
		ScriptHeartbeatTimeout = 12,
		GlobalSearch           = true,
		Footer                 = "",
		FooterLeft             = isFreeEdition and "Fluffy · Shinobi Origins Free" or "Fluffy · Shinobi Origins",
		FooterRight            = editionBadge,
		Size                   = UDim2.fromOffset(900, 520),
		SideTabsWidth          = 180,
		Center                 = true,
		AutoShow               = true,
		CornerRadius           = 10,
		ToggleButtonIcon       = brandLogo or "layout-grid",
		Resizable              = true,
		NotifySide             = "Right",
		ToggleKeybind          = Enum.KeyCode.RightShift,
		Animations             = {
			ToggleWindow = false,
			TabSwitch    = false,
			Groupbox     = false,
			Dropdown     = true,
			KeyPicker    = false,
			ScriptPulse  = true,
		},
	})
	ClientCtx.Window = Window

	if type(ClientCtx.styleBrandLogoImages) == "function" then
		if brandLogo then
			ClientCtx.styleBrandLogoImages(brandLogo)
		elseif type(ClientCtx.resolveBrandLogo) == "function" then
			task.spawn(function()
				local fetched = ClientCtx.resolveBrandLogo(true)
				if fetched and isAliveEpoch() then ClientCtx.styleBrandLogoImages(fetched) end
			end)
		end
	end

	if Library.ScreenGui then
		pcall(function() Library.ScreenGui:SetAttribute("FluffyOwner", "ShinobiOrigins") end)
	end
	if Library.OverlayScreenGui then
		pcall(function() Library.OverlayScreenGui:SetAttribute("FluffyOwner", "ShinobiOrigins") end)
	end
	if type(Window.SetProfile) == "function" then
		pcall(Window.SetProfile, Window, {
			Name = S.ui.hideName and "Hidden" or LocalPlayer.DisplayName,
			Game = isFreeEdition and "Shinobi Origins Free" or "Shinobi Origins",
		})
	end
	pcall(function() Window:SetScriptStatus("Idle", "Shinobi Origins") end)

	if type(Library.OnUnload) == "function" then
		Library:OnUnload(function()
			if not ClientCtx.Unloaded and not ClientCtx.Unloading then
				pcall(ClientCtx.Unload)
			end
		end)
	end

	local function applyHideName(on)
		S.ui.hideName = on and true or false
		if Window and type(Window.SetProfile) == "function" then
			pcall(Window.SetProfile, Window, {
				Name = S.ui.hideName and "Hidden" or LocalPlayer.DisplayName,
				Game = isFreeEdition and "Shinobi Origins Free" or "Shinobi Origins",
			})
		end
	end

	-- 4 Top-Level Modules
	local modCombat   = Window:AddTab({ Name = "Combat",   Icon = "swords",   Description = "Auto farm, leveling, world bosses and humanized parry" })
	local modWorld    = Window:AddTab({ Name = "World",    Icon = "globe",    Description = "Missions, spins, codes, shop and grounded travel" })
	local modPlayer   = Window:AddTab({ Name = "Player",   Icon = "user",     Description = "Character survival, staff guard and ESP visuals" })
	local modSettings = Window:AddTab({ Name = "Settings", Icon = "settings", Description = "Interface, low-power performance, themes and configs" })

	-- ========================================================================
	-- 1A. COMBAT -> FARM
	-- ========================================================================
	do
		local tab = modCombat:AddSubTab("Farm", "sword", "Mob targeting, positioning and Blink combat rotation")
		local gbL = tab:AddGroupbox({ Side = "Left",  Name = "Targeting & Position", IconName = "crosshair", Description = "Mob selector and combat positioning" })
		local gbR = tab:AddGroupbox({ Side = "Right", Name = "Rotation & Helpers",   IconName = "flame",     Description = "M1 combo, jutsus, chakra and pull" })

		local tgFarm = gbL:AddToggle("FarmEnabled", {
			Text = "Auto Farm", Default = S.farm.enabled,
			Tooltip = "Automatically engages mobs or training posts inside Scan Range",
			Callback = function(v)
				S.farm.enabled = v
				if v and S.level.enabled and ClientCtx.Toggles.LevelEnabled then
					pcall(ClientCtx.Toggles.LevelEnabled.SetValue, ClientCtx.Toggles.LevelEnabled, false)
				end
				if not v then ClientCtx.cancelMove() end
			end,
		})
		ClientCtx.Toggles.FarmEnabled = tgFarm
		tgFarm:AddKeyPicker("FarmKey", { Default = "None", Mode = "Toggle", SyncToggleState = true, Text = "Auto Farm" })

		gbL:AddDropdown("FarmMode", {
			Text = "Target Mode", Default = S.farm.mode,
			Values = { "Mission Mobs", "Nearest Enemy", "Training Posts", "Selected Mob" },
			Callback = function(v) S.farm.mode = v end,
		})
		gbL:AddInput("FarmSelectedMob", {
			Text = "Selected Enemy Filter", Default = S.farm.selectedMob, Placeholder = "e.g. rogue_ninja, bandit, smuggler",
			Callback = function(v) S.farm.selectedMob = tostring(v or "") end,
		})
		gbL:AddSlider("FarmRange", { Text = "Scan Range", Default = S.farm.maxRange, Min = 60, Max = 800, Rounding = 0, Suffix = "m", Callback = function(v) S.farm.maxRange = v end })
		gbL:AddDropdown("FarmPosMode", {
			Text = "Position Mode", Default = S.farm.positionMode,
			Values = { "Behind", "Orbit", "Front" },
			Callback = function(v) S.farm.positionMode = v end,
		})
		gbL:AddSlider("FarmDist", { Text = "Attack Distance", Default = S.farm.attackDist, Min = 1.5, Max = 12, Rounding = 1, Suffix = "m", Callback = function(v) S.farm.attackDist = v end })
		gbL:AddSlider("FarmAttachSpd", { Text = "Attach Speed", Default = S.farm.attachSpeed, Min = 30, Max = 84, Rounding = 0, Suffix = " st/s", Callback = function(v) S.farm.attachSpeed = v end })

		gbR:AddToggle("FarmAutoM1", { Text = "Auto M1 Combo", Default = S.farm.autoM1, Callback = function(v) S.farm.autoM1 = v end })
		gbR:AddDropdown("FarmAutoEquip", { Text = "Auto Equip", Default = S.farm.autoEquip, Values = { "weapon", "fists", "off" }, Callback = function(v) S.farm.autoEquip = v end })
		local tgJutsu = gbR:AddToggle("FarmAutoJutsu", { Text = "Auto Jutsu Rotation", Default = S.farm.autoJutsu, Callback = function(v) S.farm.autoJutsu = v end })
		local depJutsu = gbR:AddDependencyBox()
		depJutsu:SetupDependencies({ { tgJutsu, true } })
		depJutsu:AddDropdown("FarmJutsuSlots", {
			Text = "Jutsu Slots", Values = { "1", "2", "3", "4", "5", "6", "7", "8", "9" }, Default = { "1", "2", "3", "4", "5", "6", "7", "8", "9" }, Multi = true,
			Callback = function(v)
				S.farm.jutsuSlots = {}
				if type(v) == "table" then
					for k, on in pairs(v) do if on then S.farm.jutsuSlots[tostring(k)] = true end end
				end
			end,
		})
		local tgCh = gbR:AddToggle("FarmAutoChakra", { Text = "Auto Chakra Charge", Default = S.farm.autoChakra, Tooltip = "Stands still while charging to respect server charge_move limit", Callback = function(v) S.farm.autoChakra = v end })
		local depCh = gbR:AddDependencyBox()
		depCh:SetupDependencies({ { tgCh, true } })
		depCh:AddSlider("FarmChakraMin", { Text = "Charge Below", Default = S.farm.chakraMinPct, Min = 10, Max = 80, Rounding = 0, Suffix = "%", Callback = function(v) S.farm.chakraMinPct = v end })

		gbR:AddToggle("FarmMobPull", {
			Text = "Mob Pull / Stack", Default = S.farm.mobPull,
			Tooltip = "Groups nearby client-owned mission mobs directly in front of your hitbox",
			Callback = function(v) S.farm.mobPull = v end,
		})
		if not isFreeEdition then
			local tgIk = gbR:AddToggle("FarmPhysicsFinish", {
				Text = "Insta-Kill", Default = S.farm.physicsFinish, Risky = true,
				Tooltip = "Premium only: void-drops target when client is NetworkOwner and HP is below threshold",
				Callback = function(v) S.farm.physicsFinish = v end,
			})
			local depIk = gbR:AddDependencyBox()
			depIk:SetupDependencies({ { tgIk, true } })
			depIk:AddSlider("FarmInstaKillHp", {
				Text = "Insta-Kill HP Threshold", Default = S.farm.instaKillHpPct, Min = 10, Max = 100, Rounding = 0, Suffix = "%",
				Tooltip = "Triggers Insta-Kill when target HP percent drops to or below this value (99% = after first hit)",
				Callback = function(v) S.farm.instaKillHpPct = v end,
			})
		end
		gbR:AddDivider("Telemetry")
		ui.lblFarmStatus = gbR:AddLabel("Status: Idle | Target: None", true)
		ui.lblFarmStats  = gbR:AddLabel("Swings: 0 | Hits: 0 | Chakra: 100%", true)
	end

	-- ========================================================================
	-- 1B. COMBAT -> LEVELING
	-- ========================================================================
	do
		local tab = modCombat:AddSubTab("Leveling", "trending-up", "Auto F-S missions, stat allocation and safe AFK pacing")
		local gbL = tab:AddGroupbox({ Side = "Left",  Name = "Auto Leveling",   IconName = "trending-up", Description = "Smart XP/min mission planner" })
		local gbR = tab:AddGroupbox({ Side = "Right", Name = "Stats & Pacing",  IconName = "bar-chart-2", Description = "Auto stats, repeats and AC limits" })

		local tgLvl = gbL:AddToggle("LevelEnabled", {
			Text = isFreeEdition and "Auto Leveling (Premium)" or "Auto Leveling",
			Default = S.level.enabled,
			Callback = function(v)
				if v and isFreeEdition then
					S.level.enabled = false
					if ClientCtx.Toggles.LevelEnabled then
						task.defer(function() pcall(ClientCtx.Toggles.LevelEnabled.SetValue, ClientCtx.Toggles.LevelEnabled, false) end)
					end
					notify("Premium Feature", "Auto Leveling requires Fluffy Premium.", 3.5)
					return
				end
				S.level.enabled = v
				if v then
					if S.farm.enabled and ClientCtx.Toggles.FarmEnabled then
						pcall(ClientCtx.Toggles.FarmEnabled.SetValue, ClientCtx.Toggles.FarmEnabled, false)
					end
					if S.level.autoParryLock and not S.parry.enabled and ClientCtx.Toggles.ParryEnabled then
						pcall(ClientCtx.Toggles.ParryEnabled.SetValue, ClientCtx.Toggles.ParryEnabled, true)
					end
				else
					ClientCtx.cancelMove()
				end
			end,
		})
		ClientCtx.Toggles.LevelEnabled = tgLvl

		gbL:AddSlider("LevelTarget", { Text = "Target Level", Default = S.level.targetLevel, Min = 1, Max = 100, Rounding = 0, Callback = function(v) S.level.targetLevel = v end })
		gbL:AddDropdown("LevelPriority", {
			Text = "Mission Priority", Default = S.level.priority,
			Values = { "Optimal XP/hr", "Special 2x First", "Boss Missions" },
			Callback = function(v) S.level.priority = v end,
		})
		gbL:AddDropdown("LevelPosMode", {
			Text = "Leveling Position", Default = S.level.positionMode,
			Values = { "Behind", "Orbit", "Front" },
			Callback = function(v) S.level.positionMode = v end,
		})
		gbL:AddSlider("LevelDist", { Text = "Leveling Distance", Default = S.level.attackDist, Min = 1.5, Max = 12, Rounding = 1, Suffix = "m", Callback = function(v) S.level.attackDist = v end })
		gbL:AddToggle("LevelParryLock", { Text = "Keep Auto Parry ON", Default = S.level.autoParryLock, Callback = function(v) S.level.autoParryLock = v end })

		gbR:AddDropdown("LevelAutoStats", {
			Text = "Auto Stat Spend", Default = S.level.autoStats,
			Values = { "Off", "Balanced", "Taijutsu", "Ninjutsu", "Weapon", "Defense", "Chakra" },
			Callback = function(v) S.level.autoStats = v end,
		})
		gbR:AddToggle("LevelAutoRepeat", { Text = "Auto Free Repeat (5x)", Default = S.level.autoRepeat, Callback = function(v) S.level.autoRepeat = v end })
		gbR:AddSlider("LevelPaceCap", { Text = "Max Missions / Hr", Default = S.level.maxMissionsPerHr, Min = 30, Max = 82, Rounding = 0, Tooltip = "Server limit is 90/hr; kept safely at max 82/hr", Callback = function(v) S.level.maxMissionsPerHr = v end })
		gbR:AddToggle("LevelAfkBreak", { Text = "Auto 10m Break (5.5h)", Default = S.level.afkBreakEnabled, Tooltip = "Prevents 6h nonstop farm flag on overnight sessions", Callback = function(v) S.level.afkBreakEnabled = v end })
		gbR:AddDivider("Progress")
		ui.lblLevelStatus = gbR:AddLabel("Status: Idle | Target: None", true)
		ui.lblLevelStats  = gbR:AddLabel("Level: 1 | Stat Pts: 0 | Missions/hr: 0/82", true)
	end

	-- ========================================================================
	-- 1C. COMBAT -> BOSS & RAID
	-- ========================================================================
	do
		local tab = modCombat:AddSubTab("Boss & Raid", "skull", "World bosses (Kisumo to Orochimura) and Kuromu Raid")
		local gbL = tab:AddGroupbox({ Side = "Left",  Name = "World Bosses",  IconName = "skull", Description = "Auto boss hunt with 5 percent share tracking" })
		local gbR = tab:AddGroupbox({ Side = "Right", Name = "Kuromu & Live", IconName = "flame", Description = "Kuromu raid and live boss board" })

		local tgBoss = gbL:AddToggle("BossEnabled", {
			Text = isFreeEdition and "Auto World Boss (Premium)" or "Auto World Boss",
			Default = S.boss.enabled,
			Callback = function(v)
				if v and isFreeEdition then
					S.boss.enabled = false
					if ClientCtx.Toggles.BossEnabled then
						task.defer(function() pcall(ClientCtx.Toggles.BossEnabled.SetValue, ClientCtx.Toggles.BossEnabled, false) end)
					end
					notify("Premium Feature", "Auto Boss requires Fluffy Premium.", 3.5)
					return
				end
				S.boss.enabled = v
				if not v then ClientCtx.cancelMove() end
			end,
		})
		ClientCtx.Toggles.BossEnabled = tgBoss

		gbL:AddDropdown("BossSelect", {
			Text = "Target Bosses", Multi = true,
			Values = { "Kisumo", "Zaruto", "Zabuzo", "Hidano", "Harashi", "Orochimura" },
			Default = { "Kisumo", "Zaruto", "Zabuzo", "Hidano", "Harashi", "Orochimura" },
			Callback = function(v)
				S.boss.selected = {}
				if type(v) == "table" then
					for k, on in pairs(v) do if on then S.boss.selected[k] = true end end
				end
			end,
		})
		gbL:AddToggle("BossAutoQuest", { Text = "Auto Boss Quest Pickup", Default = S.boss.autoBossQuest, Callback = function(v) S.boss.autoBossQuest = v end })
		gbL:AddToggle("BossAvoidCrowd", { Text = "Skip Crowded Bosses", Default = S.boss.avoidCrowded, Tooltip = "Skips bosses surrounded by other players to reduce report risk", Callback = function(v) S.boss.avoidCrowded = v end })
		gbL:AddSlider("BossCrowdMax", { Text = "Max Nearby Players", Default = S.boss.crowdMaxPlrs, Min = 0, Max = 5, Rounding = 0, Callback = function(v) S.boss.crowdMaxPlrs = v end })
		gbL:AddDropdown("BossPosMode", { Text = "Boss Position", Default = S.boss.positionMode, Values = { "Behind", "Orbit", "Front" }, Callback = function(v) S.boss.positionMode = v end })

		gbR:AddToggle("KuromuEnabled", {
			Text = isFreeEdition and "Auto Kuromu Raid (Premium)" or "Auto Kuromu Raid",
			Default = S.boss.kuromuEnabled,
			Callback = function(v)
				if v and isFreeEdition then
					S.boss.kuromuEnabled = false
					notify("Premium Feature", "Kuromu Raid requires Fluffy Premium.", 3.5)
					return
				end
				S.boss.kuromuEnabled = v
			end,
		})
		gbR:AddToggle("KuromuAwaken", { Text = "Auto Awaken Seal (Selo)", Default = S.boss.kuromuAwaken, Callback = function(v) S.boss.kuromuAwaken = v end })
		gbR:AddDivider("Live Bosses")
		ui.lblBossStatus = gbR:AddLabel("Status: Idle | Target: None", true)
		ui.lblBossBoard  = gbR:AddLabel("Active Bosses: Scanning...", true)
	end

	-- ========================================================================
	-- 1D. COMBAT -> PARRY
	-- ========================================================================
	do
		local tab = modCombat:AddSubTab("Parry", "shield", "Humanized Auto Block and Perfect Block defense")
		local gbL = tab:AddGroupbox({ Side = "Left",  Name = "Defense",   IconName = "shield",   Description = "Built-in anti-perfect-bot reaction humanizer" })
		local gbR = tab:AddGroupbox({ Side = "Right", Name = "Telemetry", IconName = "activity", Description = "Reaction timing and export" })

		local tgParry = gbL:AddToggle("ParryEnabled", {
			Text = "Auto Block / Parry", Default = S.parry.enabled,
			Tooltip = "Non-invasive animator and jutsu watcher; keeps reaction timing above 150ms server bot limit",
			Callback = function(v)
				if (not v) and S.level.enabled and S.level.autoParryLock then
					S.parry.enabled = true
					if ClientCtx.Toggles.ParryEnabled then
						task.defer(function() pcall(ClientCtx.Toggles.ParryEnabled.SetValue, ClientCtx.Toggles.ParryEnabled, true) end)
					end
					notify("Auto Parry", "Locked ON while Auto Leveling is active.", 2.5)
					return
				end
				S.parry.enabled = v
			end,
		})
		ClientCtx.Toggles.ParryEnabled = tgParry
		tgParry:AddKeyPicker("ParryKey", { Default = "None", Mode = "Toggle", SyncToggleState = true, Text = "Auto Parry" })

		gbL:AddToggle("ParryHumanizer", { Text = "Anti-Bot Humanizer", Default = S.parry.humanizer, Tooltip = "Prevents 9/10 sub-150ms PERFECT_BLOCK bot detection", Callback = function(v) S.parry.humanizer = v end })
		gbL:AddSlider("ParryMinReact", { Text = "Min Reaction", Default = S.parry.minReactionMs, Min = 155, Max = 260, Rounding = 0, Suffix = "ms", Callback = function(v) S.parry.minReactionMs = v end })
		gbL:AddSlider("ParryMaxReact", { Text = "Max Reaction", Default = S.parry.maxReactionMs, Min = 180, Max = 320, Rounding = 0, Suffix = "ms", Callback = function(v) S.parry.maxReactionMs = v end })
		gbL:AddSlider("ParryRange", { Text = "Watch Range", Default = S.parry.range, Min = 12, Max = 50, Rounding = 0, Suffix = "m", Callback = function(v) S.parry.range = v end })
		gbL:AddToggle("ParryFace", { Text = "Face Attacker", Default = S.parry.faceAttacker, Callback = function(v) S.parry.faceAttacker = v end })

		ui.lblParryStats = gbR:AddLabel("Blocks: 0 | Humanized: 0 | Jutsu: 0", true)
		gbR:AddButton({
			Text = "Copy Telemetry JSON",
			Func = function()
				local raw = ClientCtx.AnimCatalog and ClientCtx.AnimCatalog.exportJson() or "{}"
				if type(setclipboard) == "function" then
					pcall(setclipboard, raw)
					notify("Parry Telemetry", "Copied JSON to clipboard.", 2.5)
				end
			end,
		})
	end

	-- ========================================================================
	-- 2A. WORLD -> MISSIONS
	-- ========================================================================
	do
		local tab = modWorld:AddSubTab("Missions", "scroll", "Manual rank-filtered missions, free repeats and pickups")
		local gbL = tab:AddGroupbox({ Side = "Left",  Name = "Mission Runner", IconName = "scroll", Description = "F through S rank filter" })
		local gbR = tab:AddGroupbox({ Side = "Right", Name = "Mission Status", IconName = "info",   Description = "Active quest and pace monitor" })

		local tgMiss = gbL:AddToggle("MissionsEnabled", {
			Text = "Auto Missions", Default = S.missions.enabled,
			Callback = function(v)
				S.missions.enabled = v
				if not v then ClientCtx.cancelMove() end
			end,
		})
		ClientCtx.Toggles.MissionsEnabled = tgMiss

		gbL:AddDropdown("MissionRanks", {
			Text = "Allowed Ranks", Multi = true,
			Values = { "F", "E", "D", "C", "B", "A", "S" },
			Default = { "F", "E", "D", "C", "B", "A", "S" },
			Callback = function(v)
				S.missions.ranks = {}
				if type(v) == "table" then
					for k, on in pairs(v) do S.missions.ranks[k] = (on == true) end
				end
			end,
		})
		gbL:AddToggle("MissionAutoRepeat", { Text = "Auto Free Repeat", Default = S.missions.autoRepeat, Callback = function(v) S.missions.autoRepeat = v end })
		gbL:AddToggle("MissionAutoCollect", { Text = "Auto Collect Items", Default = S.missions.autoCollect, Callback = function(v) S.missions.autoCollect = v end })

		ui.lblMissionStatus = gbR:AddLabel("Active: None | Pace: 0/82 per hr", true)
		gbR:AddButton({ Text = "Abandon Active Mission", DoubleClick = true, Func = function() SO.fire("quest_abandon"); notify("Missions", "Sent abandon request.", 2.5) end })
	end

	-- ========================================================================
	-- 2B. WORLD -> SPINS & SHOP
	-- ========================================================================
	do
		local tab = modWorld:AddSubTab("Spins & Shop", "sparkles", "Codes, daily/free rewards, auto spin and ramen shop")
		local gbL = tab:AddGroupbox({ Side = "Left",  Name = "Codes & Rewards", IconName = "gift",     Description = "Auto claim codes, daily and free boosts" })
		local gbR = tab:AddGroupbox({ Side = "Right", Name = "Spins & Shop",    IconName = "sparkles", Description = "Element/Bloodline roll and quick buy" })

		gbL:AddButton({ Text = "Redeem All Active Codes", Func = function() task.spawn(ClientCtx.WorldTasks.redeemAllCodes) end })
		gbL:AddButton({ Text = "Claim Daily + Playtime Rewards", Func = function()
			local n = ClientCtx.WorldTasks.claimDailyAndFree()
			notify("Rewards", n > 0 and ("Claimed %d reward(s)!"):format(n) or "Nothing ready to claim right now.", 3)
		end })
		gbL:AddToggle("WorldAutoDaily", { Text = "Auto Claim Daily / Playtime", Default = S.world.autoClaimDaily, Callback = function(v) S.world.autoClaimDaily = v; S.world.autoClaimFree = v end })
		gbL:AddToggle("WorldAutoCodes", { Text = "Auto Check New Codes", Default = S.world.autoRedeemCodes, Callback = function(v) S.world.autoRedeemCodes = v end })

		local tgSpin = gbR:AddToggle("AutoSpinEnabled", {
			Text = isFreeEdition and "Auto Spin (Premium)" or "Auto Spin",
			Default = S.world.spinEnabled,
			Callback = function(v)
				if v and isFreeEdition then
					S.world.spinEnabled = false
					notify("Premium Feature", "Auto Spin requires Fluffy Premium.", 3.5)
					return
				end
				S.world.spinEnabled = v
			end,
		})
		ClientCtx.Toggles.AutoSpinEnabled = tgSpin
		gbR:AddDropdown("SpinKind", { Text = "Roll Kind", Default = S.world.spinKind, Values = { "bloodline", "element" }, Callback = function(v) S.world.spinKind = v end })
		gbR:AddSlider("SpinSlot", { Text = "Slot Index", Default = S.world.spinSlot, Min = 1, Max = 4, Rounding = 0, Callback = function(v) S.world.spinSlot = v end })
		gbR:AddDropdown("SpinTargetTier", { Text = "Stop At Rarity", Default = S.world.spinTargetTier, Values = { "epic", "legendary", "mythic" }, Callback = function(v) S.world.spinTargetTier = v end })
		gbR:AddDivider("Quick Shop")
		gbR:AddToggle("AutoBuyRamen", { Text = "Auto Restock Ramen", Default = S.world.autoBuyRamen, Callback = function(v) S.world.autoBuyRamen = v end })
		gbR:AddButton({ Text = "Buy 5x Ramen", Func = function() task.spawn(function() ClientCtx.WorldTasks.buyShopItem("ramen", 5); notify("Shop", "Ordered 5x Ramen.", 2.5) end) end })
			:AddButton({ Text = "Buy 10x Kunai", Func = function() task.spawn(function() ClientCtx.WorldTasks.buyShopItem("kunai", 10); notify("Shop", "Ordered 10x Kunai.", 2.5) end) end })
	end

	-- ========================================================================
	-- 2C. WORLD -> TRAVEL
	-- ========================================================================
	do
		local tab = modWorld:AddSubTab("Travel", "compass", "AC-safe terrain glide (max 84 st/s), boss lairs and server hop")
		local gbL = tab:AddGroupbox({ Side = "Left",  Name = "Safe Grounded Glide", IconName = "navigation", Description = "Terrain-hugging travel inside server rate=90 limit" })
		local gbR = tab:AddGroupbox({ Side = "Right", Name = "Lairs & Server",      IconName = "server",     Description = "Quick glide destinations and hop" })

		gbL:AddSlider("TravelSpeed", { Text = "Glide Speed", Default = S.travel.glideSpeed, Min = 30, Max = 84, Rounding = 0, Suffix = " st/s", Tooltip = "Server rate limit is 90 st/s; 75-82 st/s is fast and safe", Callback = function(v) S.travel.glideSpeed = v end })
		gbL:AddSlider("TravelHover", { Text = "Low-Hover Clearance", Default = S.travel.lowHover, Min = 0, Max = 6, Rounding = 1, Suffix = "m", Tooltip = "Stays under server ground_studs=12 threshold", Callback = function(v) S.travel.lowHover = v end })
		gbL:AddButton({ Text = "Stop Active Glide", Func = function() ClientCtx.cancelMove(); notify("Travel", "Stopped glide.", 2) end })
		gbL:AddDivider("Landmarks")
		gbL:AddButton({ Text = "Ramen Stand", Func = function() ClientCtx.WorldTasks.glideToLandmark("ramen_stand", "Ramen Stand") end })
			:AddButton({ Text = "Chakra Master", Func = function() ClientCtx.WorldTasks.glideToLandmark("chakra_master", "Chakra Master") end })
		gbL:AddButton({ Text = "Training Posts", Func = function() ClientCtx.WorldTasks.glideToLandmark("training_posts", "Training Posts") end })
			:AddButton({ Text = "Kuromu Gate", Func = function() ClientCtx.WorldTasks.glideToLandmark("kuromu_gate", "Kuromu Gate") end })

		gbR:AddDropdown("TravelLair", {
			Text = "Boss Lair", Default = S.travel.selectedLair,
			Values = { "fishguy", "naruki", "zabuza", "hidan", "copyninja", "snakeman" },
			Callback = function(v) S.travel.selectedLair = v end,
		})
		gbR:AddButton({ Text = "Glide to Selected Boss Lair", Func = function() ClientCtx.WorldTasks.glideToLandmark(S.travel.selectedLair, "Boss Lair: " .. S.travel.selectedLair) end })
		gbR:AddDivider("Server")
		ui.lblServerPing = gbR:AddLabel("Server Ping: ... ms", true)
		gbR:AddButton({ Text = "Hop Lowest Pop", DoubleClick = true, Func = function() ClientCtx.hopServer("lowest_pop") end })
			:AddButton({ Text = "Rejoin Server", DoubleClick = true, Func = function() ClientCtx.rejoinServer() end })
		gbR:AddButton({ Text = "Hop Nearest Region (GeoIP)", DoubleClick = true, Func = function() ClientCtx.hopServer("matchmaker") end })
	end

	-- ========================================================================
	-- 3A. PLAYER -> CHARACTER
	-- ========================================================================
	do
		local tab = modPlayer:AddSubTab("Character", "user", "Auto Ramen heal, Anti-AFK, camera and lighting")
		local gbL = tab:AddGroupbox({ Side = "Left",  Name = "Survival",           IconName = "heart", Description = "Ramen healing and Anti-AFK" })
		local gbR = tab:AddGroupbox({ Side = "Right", Name = "Camera & Lighting",  IconName = "sun",   Description = "FOV, max zoom and visibility" })

		local tgRam = gbL:AddToggle("CharAutoRamen", { Text = "Auto Eat Ramen", Default = S.player.autoRamen, Callback = function(v) S.player.autoRamen = v end })
		local depRam = gbL:AddDependencyBox()
		depRam:SetupDependencies({ { tgRam, true } })
		depRam:AddSlider("CharRamenHp", { Text = "Eat Below HP", Default = S.player.ramenHpPct, Min = 15, Max = 85, Rounding = 0, Suffix = "%", Callback = function(v) S.player.ramenHpPct = v end })
		gbL:AddToggle("CharAutoSub", { Text = "Auto Substitution (Escape Combo)", Default = S.player.autoSub, Tooltip = "Triggers Substitution when stunned or ragdolled (35s cooldown)", Callback = function(v) S.player.autoSub = v end })
		gbL:AddToggle("CharAntiAfk", { Text = "Safe Anti-AFK", Default = S.player.antiAfk, Callback = function(v) S.player.antiAfk = v end })

		local tgFov = gbR:AddToggle("CharCustomFov", {
			Text = "Override Camera FOV", Default = S.player.customFov,
			Tooltip = "Off by default so game sprint speed_fx, Kuromu and Skill Tree camera stay smooth",
			Callback = function(v) S.player.customFov = v end,
		})
		local depFov = gbR:AddDependencyBox()
		depFov:SetupDependencies({ { tgFov, true } })
		depFov:AddSlider("CharFov", { Text = "Camera FOV", Default = S.player.fov, Min = 50, Max = 110, Rounding = 0, Callback = function(v) S.player.fov = v end })
		gbR:AddToggle("CharUnlockZoom", { Text = "Unlock Max Zoom", Default = S.player.unlockZoom, Callback = function(v) S.player.unlockZoom = v end })
		gbR:AddToggle("CharFullbright", { Text = "Fullbright", Default = S.player.fullbright, Callback = function(v) S.player.fullbright = v end })
		gbR:AddToggle("CharNoFog", { Text = "No Fog", Default = S.player.noFog, Callback = function(v) S.player.noFog = v end })
	end

	-- ========================================================================
	-- 3B. PLAYER -> SAFETY
	-- ========================================================================
	do
		local tab = modPlayer:AddSubTab("Safety", "shield-alert", "Staff guard, proximity pause, AC telemetry and Discord webhook")
		local gbL = tab:AddGroupbox({ Side = "Left",  Name = "Guards",          IconName = "shield-alert", Description = "Admin/Staff watch and AC telemetry" })
		local gbR = tab:AddGroupbox({ Side = "Right", Name = "Discord Webhook", IconName = "bell",         Description = "Safety alert webhook" })

		local tgSt = gbL:AddToggle("GuardStaff", { Text = "Staff / Admin Guard", Default = S.guard.staffGuard, Tooltip = "Watches Group 175661976 Rank 250+, known devs and admin_perms", Callback = function(v) S.guard.staffGuard = v end })
		local depSt = gbL:AddDependencyBox()
		depSt:SetupDependencies({ { tgSt, true } })
		depSt:AddDropdown("GuardStaffAct", { Text = "On Staff Detected", Default = S.guard.staffAction, Values = { "Pause", "Hop", "Notify" }, Callback = function(v) S.guard.staffAction = v end })

		local tgPr = gbL:AddToggle("GuardProx", { Text = "Player Proximity Pause", Default = S.guard.playerProximity, Callback = function(v) S.guard.playerProximity = v end })
		local depPr = gbL:AddDependencyBox()
		depPr:SetupDependencies({ { tgPr, true } })
		depPr:AddSlider("GuardProxRng", { Text = "Proximity Radius", Default = S.guard.proximityRange, Min = 25, Max = 250, Rounding = 0, Suffix = "m", Callback = function(v) S.guard.proximityRange = v end })
		gbL:AddDivider("AC Telemetry")
		ui.lblGuardTelemetry = gbL:AddLabel("Pullbacks: 0 | Blink: 0/16 msg/s | Missions: 0/82 hr", true)

		local tgWh = gbR:AddToggle("WebhookOn", { Text = "Enable Webhook", Default = S.guard.webhookEnabled, Callback = function(v) S.guard.webhookEnabled = v end })
		local depWh = gbR:AddDependencyBox()
		depWh:SetupDependencies({ { tgWh, true } })
		depWh:AddInput("WebhookUrl", { Text = "Discord Webhook URL", Default = S.guard.webhookUrl, ClearTextOnFocus = false, Placeholder = "https://discord.com/api/webhooks/...", Callback = function(v) S.guard.webhookUrl = tostring(v or "") end })
		depWh:AddButton({ Text = "Test Webhook", Func = function()
			local ok = ClientCtx.sendWebhook("Webhook Test", "Shinobi Origins safety webhook connected.", 5793266, { force = true })
			notify("Webhook", ok and "Test queued!" or "Invalid URL or executor lacks request().", 3)
		end })
	end

	-- ========================================================================
	-- 3C. PLAYER -> VISUALS
	-- ========================================================================
	do
		local tab = modPlayer:AddSubTab("Visuals", "eye", "Clean toggleable ESP v2 and 2D minimap radar")
		local gbL = tab:AddGroupbox({ Side = "Left",  Name = "ESP v2",   IconName = "eye",   Description = "Independent category toggles" })
		local gbR = tab:AddGroupbox({ Side = "Right", Name = "Overlays", IconName = "radar", Description = "Minimap radar HUD" })

		local tgEsp = gbL:AddToggle("EspEnabled", { Text = "Enable ESP", Default = S.esp.enabled, Callback = function(v) S.esp.enabled = v end })
		local depEsp = gbL:AddDependencyBox()
		depEsp:SetupDependencies({ { tgEsp, true } })
		depEsp:AddToggle("EspPlayers", { Text = "Players (with Staff tag)", Default = S.esp.players, Callback = function(v) S.esp.players = v end })
		depEsp:AddToggle("EspBosses", { Text = "World Bosses (HP + Share)", Default = S.esp.bosses, Callback = function(v) S.esp.bosses = v end })
		depEsp:AddToggle("EspQuestEnemies", { Text = "Quest Enemies (Own Mob Highlight)", Default = S.esp.questEnemies, Callback = function(v) S.esp.questEnemies = v end })
		depEsp:AddToggle("EspQuestGivers", { Text = "Quest Givers", Default = S.esp.questGivers, Callback = function(v) S.esp.questGivers = v end })
		depEsp:AddToggle("EspPosts", { Text = "Training Posts", Default = S.esp.trainingPosts, Callback = function(v) S.esp.trainingPosts = v end })
		depEsp:AddSlider("EspMaxDist", { Text = "Max ESP Distance", Default = S.esp.maxDistance, Min = 200, Max = 5000, Rounding = 0, Suffix = "m", Callback = function(v) S.esp.maxDistance = v end })

		gbR:AddToggle("EspInstaKill", {
			Text = "Insta-Kill ESP (Green = NetOwner)", Default = S.esp.instaKillNet,
			Tooltip = "Highlights mobs and bosses in bright green when your client owns their network physics",
			Callback = function(v) S.esp.instaKillNet = v end,
		})
		gbR:AddToggle("HudRadar", { Text = "2D Minimap Radar", Default = S.hud.radar, Callback = function(v) S.hud.radar = v end })
	end

	-- ========================================================================
	-- 4A. SETTINGS -> GENERAL
	-- ========================================================================
	do
		local tab = modSettings:AddSubTab("General", "sliders-horizontal", "Menu keybind, privacy, auto re-execute and unload")
		local gbL = tab:AddGroupbox({ Side = "Left",  Name = "Controls", IconName = "sliders-horizontal", Description = "Window and lifecycle" })
		local gbR = tab:AddGroupbox({ Side = "Right", Name = "Account",  IconName = "user-check",         Description = "Live profile summary" })

		gbL:AddToggle("UiHideName", { Text = "Hide Username", Default = S.ui.hideName, Callback = applyHideName })
		gbL:AddToggle("UiAutoReexec", {
			Text = "Auto Re-Execute on Teleport", Default = S.ui.autoReexec,
			Callback = function(v)
				S.ui.autoReexec = v
				if v then ClientCtx.setupAutoReexec() end
			end,
		})
		gbL:AddButton({ Text = "Unload Fluffy", DoubleClick = true, Func = function() ClientCtx.Unload() end })

		ui.lblAccountInfo = gbR:AddLabel(("Build: PlaceVersion %d (%s)"):format(game.PlaceVersion, ClientCtx.BuildVerified and "Verified" or "Mismatch"), true)
		ui.lblAccountStats = gbR:AddLabel("Level: 1 | Ryo: 0 | Spins: 0", true)
	end

	-- ========================================================================
	-- 4B. SETTINGS -> PERFORMANCE
	-- ========================================================================
	do
		local tab = modSettings:AddSubTab("Performance", "cpu", "Low-power AFK mode, FPS cap and 3D render toggle")
		local gbL = tab:AddGroupbox({ Side = "Left",  Name = "Resource Controls", IconName = "cpu", Description = "Multi-account optimization" })
		local gbR = tab:AddGroupbox({ Side = "Right", Name = "Presets",           IconName = "zap", Description = "One-click AFK setup" })

		gbL:AddToggle("PerfLowPower", { Text = "Low-Power Mode (25 FPS)", Default = S.perf.lowPower, Callback = function(v) S.perf.lowPower = v; ClientCtx.applyPerf() end })
		gbL:AddSlider("PerfFpsCap", { Text = "FPS Cap (0 = Unlimited)", Default = S.perf.fpsCap, Min = 0, Max = 144, Rounding = 0, Callback = function(v) S.perf.fpsCap = v; ClientCtx.applyPerf() end })
		gbL:AddToggle("PerfDisable3d", { Text = "Disable 3D Rendering", Default = S.perf.disable3d, Callback = function(v) S.perf.disable3d = v; ClientCtx.applyPerf() end })

		gbR:AddButton({
			Text = "Apply Safe AFK Preset",
			Func = function()
				S.perf.lowPower = true
				S.player.antiAfk = true
				S.guard.staffGuard = true
				S.level.afkBreakEnabled = true
				ClientCtx.applyPerf()
				notify("Performance", "Applied Low-Power + Anti-AFK + Staff Guard + 5.5h Break preset.", 3.5)
			end,
		})
	end

	-- ========================================================================
	-- 4C. SETTINGS -> THEMES & CONFIGS
	-- ========================================================================
	do
		local subAppear = modSettings:AddSubTab("Themes & Configs", "palette", "Obsidian-Platinum themes and saved profiles")
		if ThemeManager then
			pcall(function()
				ThemeManager:SetLibrary(Library)
				ThemeManager:SetFolder("Fluffy")
				ThemeManager:ApplyToTab(subAppear, "palette")
			end)
		end
		if SaveManager then
			pcall(function()
				SaveManager:SetLibrary(Library)
				SaveManager:IgnoreThemeSettings()
				SaveManager:SetIgnoreIndexes({ "FarmPhysicsFinish", "WebhookOn", "WebhookUrl" })
				SaveManager:SetFolder("Fluffy/ShinobiOrigins")
				SaveManager:BuildConfigSection(subAppear, "folder-cog")
				SaveManager:LoadAutoloadConfig()
				-- Clamp loaded glideSpeed strictly inside verified safe AC envelope
				S.travel.glideSpeed = math.clamp(tonumber(S.travel.glideSpeed) or 75, 24, AC_LIMITS.movement.safeGlideMax)
			end)
		end
	end

	-- ========================================================================
	-- ACTIVE-TAB TELEMETRY REFRESH LOOP
	-- ========================================================================
	local function setLbl(lbl, txt)
		if lbl and lbl.Text ~= txt then
			pcall(lbl.SetText, lbl, txt)
		end
	end

	spawnLoop("UiTelemetryRefresh", function()
		local pingMs = ClientCtx.getPingMs()
		local prog = ClientCtx.Progression
		local lvl = prog.getLevel()
		local ryo = prog.getRyo()
		local chakraPct = prog.getChakraPct()
		local rollsSt = prog.getRollsState()
		local spins = (type(rollsSt) == "table" and tonumber(rollsSt.spins)) or 0
		local ac = ClientCtx.ACStats

		setLbl(ui.lblFarmStatus, ("Status: %s | Target: %s"):format(tostring(ClientCtx.Combat.status), tostring(ClientCtx.Combat.targetName)))
		setLbl(ui.lblFarmStats, ("Swings: %d | Hits: %d | IK: %d | Chakra: %.0f%%"):format(ClientCtx.Combat.swingsTotal, ClientCtx.Combat.hitsSent, ClientCtx.Combat.instaKills or 0, chakraPct))
		setLbl(ui.lblLevelStatus, ("Status: %s | Target: %s"):format(tostring(ClientCtx.TaskRunner.status), tostring(ClientCtx.TaskRunner.targetText)))
		setLbl(ui.lblLevelStats, ("Level: %d | Stat Pts: %d | Missions/hr: %d/%d"):format(lvl, prog.getStatPoints(), ac.missionsPerHr, S.level.maxMissionsPerHr))
		setLbl(ui.lblBossStatus, ("Status: %s | Target: %s"):format(tostring(ClientCtx.TaskRunner.bossStatus), tostring(ClientCtx.TaskRunner.bossTarget)))
		local activeB = prog.getActiveBosses()
		if #activeB > 0 then
			local parts = {}
			for i = 1, math.min(#activeB, 3) do
				parts[#parts + 1] = ("%s (%d%%)"):format(activeB[i].name, math.floor((activeB[i].hp / math.max(activeB[i].maxHp, 1)) * 100))
			end
			setLbl(ui.lblBossBoard, "Active: " .. table.concat(parts, " · "))
		else
			setLbl(ui.lblBossBoard, "Active: None right now")
		end
		if ClientCtx.AnimCatalog then
			local st = ClientCtx.AnimCatalog.stats
			setLbl(ui.lblParryStats, ("Blocks: %d | Humanized: %d | StreakBreaks: %d | Jutsu: %d"):format(st.blocks, st.humanizedDelays, st.streakBreaks, st.jutsuBlocks))
		end
		local curQ = prog.getActiveQuest()
		setLbl(ui.lblMissionStatus, ("Active: %s | Pace: %d/%d per hr"):format(curQ and tostring(curQ.id) or "None", ac.missionsPerHr, S.level.maxMissionsPerHr))
		setLbl(ui.lblServerPing, ("Server Ping: %dms · Players: %d"):format(pingMs, #Players:GetPlayers()))
		setLbl(ui.lblGuardTelemetry, ("Pullbacks: %d | Blink: %d/16 msg/s | Missions: %d/82 hr"):format(ac.pullbacks, ac.msgPerSec, ac.missionsPerHr))
		setLbl(ui.lblAccountStats, ("Level: %d | Ryo: %d | Spins: %d | Ping: %dms"):format(lvl, ryo, spins, pingMs))

		pcall(Window.SetFooterRight, Window, ("%s · %dfps"):format(editionBadge, math.floor(curFps + 0.5)))
		local activeTags = {}
		if S.level.enabled then activeTags[#activeTags + 1] = "Leveling" end
		if S.farm.enabled then activeTags[#activeTags + 1] = "Farm" end
		if S.boss.enabled then activeTags[#activeTags + 1] = "Boss" end
		if S.parry.enabled then activeTags[#activeTags + 1] = "Parry" end
		pcall(Window.SetScriptStatus, Window, #activeTags > 0 and "Running" or "Idle", #activeTags > 0 and table.concat(activeTags, " + ") or "Shinobi Origins")

		task.wait(0.6)
	end)

	ClientCtx.UIReady = true
	notify("Fluffy · Shinobi Origins", ("Loaded %s (PlaceVersion %d)"):format(editionBadge, game.PlaceVersion), 3.5)
end
