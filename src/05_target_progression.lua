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
