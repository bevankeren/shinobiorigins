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
