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
