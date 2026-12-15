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
