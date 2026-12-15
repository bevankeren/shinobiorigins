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
