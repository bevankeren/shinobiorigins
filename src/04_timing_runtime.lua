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
