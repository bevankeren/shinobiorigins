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
