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
