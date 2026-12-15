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
