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
