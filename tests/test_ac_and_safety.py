import pathlib
from lupa import LuaRuntime

ROOT = pathlib.Path(__file__).resolve().parent.parent
CORE_SRC   = (ROOT / "src" / "01_core_state.lua").read_text(encoding="utf-8")
TIMING_SRC = (ROOT / "src" / "04_timing_runtime.lua").read_text(encoding="utf-8")
RUNNER_SRC = (ROOT / "src" / "06_task_runner.lua").read_text(encoding="utf-8")
GUARD_SRC  = (ROOT / "src" / "08_overlay_guards.lua").read_text(encoding="utf-8")

def extract_block(src: str, start_marker: str, end_marker: str) -> str:
    s = src.index(start_marker)
    e = src.index(end_marker, s)
    return src[s:e]

rate_block = extract_block(
    CORE_SRC,
    "-- Pure sliding-window Blink rate limiter",
    "function SO.fire(eventName, payload)",
)
mission_pace_block = extract_block(
    CORE_SRC,
    "function SO.recordMissionComplete(nowOpt)",
    "-- ============================================================================\n-- CHARACTER HELPERS",
)
humanizer_block = extract_block(
    TIMING_SRC,
    "\t-- Pure helper (unit-testable): computes safe reaction delay",
    "\tlocal function recordReaction(delaySec)",
)
scorer_block = extract_block(
    RUNNER_SRC,
    "\t-- Pure mission scorer (unit-testable):",
    "\tlocal function findBestQuestGiver",
)
staff_block = extract_block(
    GUARD_SRC,
    "\tfunction Guards.isPlayerStaff(plr)",
    "\tfunction Guards.isPaused()",
)

lua = LuaRuntime(unpack_returned_tuples=True)
script = f"""
math.clamp = function(x, a, b) return math.max(a, math.min(b, x)) end
local AC_LIMITS = {{
    spam = {{ safeRate = 16, aimSafeRate = 24 }},
    perfectBlock = {{ sample = 10, reflex = 9, humanReaction = 0.15 }},
    farm = {{ safeMissionsPerHour = 82, safeHours = 5.5, breakMinutes = 10 }},
}}
local ClientCtx = {{
    ACStats = {{
        msgTimestamps = {{}},
        aimTimestamps = {{}},
        msgPerSec = 0,
        missionsHourTs = {{}},
        missionsPerHr = 0,
        sessionStart = 1000,
        inBreakUntil = 0,
    }},
    STAFF_META = {{
        groupId = 175661976,
        devRank = 250,
        developers = {{ [1783226619] = true }},
        seededStaff = {{ [1853407341] = true }},
        permsAttribute = "admin_perms",
        viewAsAttribute = "admin_view_as",
    }},
}}
local S = {{ level = {{ maxMissionsPerHr = 82, afkBreakEnabled = true }} }}
local SO = {{}}
local TimingRuntime = {{}}
local TaskRunner = {{}}
local Guards = {{}}

{rate_block}
{mission_pace_block}
{humanizer_block}
{scorer_block}
{staff_block}

-- T1: Blink rate limiter enforces <= 16 msg/s global & <= 24/s aim_update
local t0 = 100.0
for i = 1, 16 do
    assert(SO.canSend("melee_attack", t0), "Should allow msg " .. i)
    SO.recordSend("melee_attack", t0)
end
assert(not SO.canSend("melee_attack", t0 + 0.2), "Should block 17th msg within 1s")
assert(SO.canSend("melee_attack", t0 + 1.05), "Should recover after 1s window")
for i = 1, 24 do
    assert(SO.canSend("aim_update", t0), "Should allow aim_update " .. i)
    SO.recordSend("aim_update", t0)
end
assert(not SO.canSend("aim_update", t0 + 0.1), "Should block 25th aim_update within 1s")

-- T2: Mission pacer blocks 83rd mission in 1 hour & triggers 10m break after 5.5h
local mt = 1000.0
for i = 1, 82 do
    local ok = SO.canStartMission(mt)
    assert(ok, "Should allow mission " .. i)
    SO.recordMissionComplete(mt)
end
local ok83, why83 = SO.canStartMission(mt + 60)
assert(not ok83, "Should block 83rd mission within 1 hour")
-- Test 5.5h break trigger
local okBreak, whyBreak = SO.canStartMission(1000.0 + 5.6 * 3600)
assert(not okBreak and tostring(whyBreak):find("break", 1, true), "Expected scheduled 10m AFK break, got: " .. tostring(whyBreak))

-- T3: Parry Humanizer never outputs < 0.165s and triggers streak breaker on fast history
local dNorm, slow1 = TimingRuntime.computeHumanizedDelay({{}}, 165, 225, 0.0)
assert(dNorm >= 0.165 and not slow1, "Expected >= 0.165s normal delay, got " .. tostring(dNorm))
local fastHist = {{ 0.10, 0.11, 0.12, 0.10, 0.13, 0.14 }}
local dBreak, slow2 = TimingRuntime.computeHumanizedDelay(fastHist, 165, 225, 0.0)
assert(slow2 and dBreak >= 0.21, "Expected streak-break delay >= 0.21s, got " .. tostring(dBreak))

-- T4: Mission XP/min scorer respects level gate, rank filter & Special 2x bonus
local scLocked = TaskRunner.scoreMissionCandidate({{ level = 22, kind = "normal", rank = "B", xp = 700 }}, 10, 50, "Optimal XP/hr", nil)
assert(scLocked == -math.huge, "Level-locked quest must be rejected")
local scFiltered = TaskRunner.scoreMissionCandidate({{ level = 1, kind = "normal", rank = "F", xp = 64 }}, 10, 50, "Optimal XP/hr", {{ F = false, D = true }})
assert(scFiltered == -math.huge, "Filtered-out rank F must be rejected")
local scNorm = TaskRunner.scoreMissionCandidate({{ level = 12, kind = "normal", rank = "C", xp = 500 }}, 15, 100, "Optimal XP/hr", nil)
local scSpec = TaskRunner.scoreMissionCandidate({{ level = 12, kind = "special", rank = "C", xp = 500 }}, 15, 100, "Optimal XP/hr", nil)
assert(scSpec > scNorm * 1.9, "Special 2x mission must score ~2x normal")

-- T5: Staff Guard detects verified dev/staff/perms/groupRank & ignores normal players
function typeof(x) return (type(x) == "table" and x._inst) and "Instance" or type(x) end
local function mkPlr(uid, perms, viewAs, rank)
    return {{
        _inst = true, UserId = uid,
        IsA = function(_, c) return c == "Player" end,
        GetAttribute = function(_, k)
            if k == "admin_perms" then return perms end
            if k == "admin_view_as" then return viewAs end
            return nil
        end,
        GetRankInGroup = function(_, gid) return gid == 175661976 and rank or 0 end,
    }}
end
assert(Guards.isPlayerStaff(mkPlr(1783226619, nil, nil, 0)) == true, "Dev UserId must flag")
assert(Guards.isPlayerStaff(mkPlr(1853407341, nil, nil, 0)) == true, "Seeded staff must flag")
assert(Guards.isPlayerStaff(mkPlr(999, "mod:1", nil, 0)) == true, "admin_perms must flag")
assert(Guards.isPlayerStaff(mkPlr(999, nil, "admin", 0)) == true, "admin_view_as must flag")
assert(Guards.isPlayerStaff(mkPlr(999, nil, nil, 250)) == true, "GroupRank >= 250 must flag")
assert(Guards.isPlayerStaff(mkPlr(999, nil, nil, 10)) == false, "Normal player must NOT flag")

return "OK"
"""
assert lua.execute(script) == "OK"
print("PASS T1: Blink sliding-window rate limiter (<=16 msg/s global, <=24/s aim_update)")
print("PASS T2: Mission pacer (<=82/hr cap + 5.5h scheduled 10m AFK break)")
print("PASS T3: Parry Humanizer (>=165ms min + streak breaker >=210ms on >=6 fast samples)")
print("PASS T4: Mission XP/min scorer (level gate, rank filter, Special 2x bonus)")
print("PASS T5: Staff Guard (dev/seeded UserIds, admin_perms, admin_view_as, GroupRank >=250)")
print("ALL 5 SHINOBI ORIGINS AC & SAFETY TESTS PASSED!")
