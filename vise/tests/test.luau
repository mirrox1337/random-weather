-- Random Weather against a stub game and VISE's own menu_bridge: sh tests/run.sh <VISE scripts/lib folder> (from vise/).
-- run.sh puts VISE's menu_bridge.luau and the mod where the marker lines are (the CLI's require would hide `vise` from it).
local tick, unload, store, menu_json, cmd, seq = nil, nil, {}, nil, "", 0
local shown, logs, calls, hints = {}, {}, {}, {}
local hour, cutscene, faded = 12, false, false

local function joaat(s: string): number
	local h = 0
	for i = 1, #s do
		h = bit32.band(h + string.byte(string.lower(s), i), 0xFFFFFFFF)
		h = bit32.band(h + bit32.lshift(h, 10), 0xFFFFFFFF)
		h = bit32.bxor(h, bit32.rshift(h, 6))
	end
	h = bit32.band(h + bit32.lshift(h, 3), 0xFFFFFFFF)
	h = bit32.bxor(h, bit32.rshift(h, 11))
	return bit32.band(h + bit32.lshift(h, 15), 0xFFFFFFFF)
end

local gameui = {
	available = function() return true end,
	notice = function(kind, title, text, _, seconds)
		assert(kind == "tip" and title == "" and type(text) == "string" and seconds == 5)
		table.insert(shown, text)
		return #shown
	end,
}
local function isint(v) return type(v) == "number" and v % 1 == 0 end
vise = {
	log = function(t) table.insert(logs, t) end,
	on_tick = function(f) tick = f end,
	on_unload = function(f) unload = f end,
	joaat = joaat,
	storage = { get = function(k) return store[k] end, set = function(k, v) store[k] = v end },
	menu = { sync = function(j) menu_json = j return true end, poll_cmd = function() return cmd end },
	gameui = gameui,
	native = {
		available = function() return true end,
		call = function(name, sig, ...)
			local a = { ... }
			if name == "CLOCK::GET_CLOCK_HOURS" then assert(sig == "->i32" and #a == 0) return hour end
			if name == "ANIMSCENE::_IS_CUTSCENE_PLAYING" then assert(sig == "->b" and #a == 0) return cutscene end
			if name == "CAMERA::IS_SCREEN_FADED_OUT" then assert(sig == "->b" and #a == 0) return faded end
			if name == "MISC::SET_WEATHER_TYPE" then
				assert(sig == "u32,b,b,b,f32,b,b->" and select("#", ...) == 7)
				assert(isint(a[1]) and a[1] >= 0 and a[1] <= 0xFFFFFFFF, "the hash")
				assert(a[2] == true and a[3] == true and type(a[4]) == "boolean" and type(a[5]) == "number" and a[6] == false and a[7] == false)
				table.insert(calls, { hash = a[1], blend = a[5], over = a[4] })
				return
			end
			if name == "MISC::SET_WIND_SPEED" then
				assert(sig == "f32->" and #a == 1 and type(a[1]) == "number")
				table.insert(calls, { wind = a[1] })
				return
			end
			if name == "VISE::_SHOW_HINT" then
				assert(sig == "buf,buf,f32,u32,u32,u32,u32->i32" and type(a[2]) == "buffer")
				table.insert(hints, buffer.readstring(a[2], 0, buffer.len(a[2]) - 1))
				return 1
			end
			error("no " .. name)
		end,
	},
}
RANDOM_WEATHER_TEST = {}
local Bridge
-- menu_bridge goes here
math.randomseed(42)
store.blend = 99 -- a stored value out of range falls back to the default
do
	local function require(_name) return Bridge end
	-- the script goes here
end
local L = RANDOM_WEATHER_TEST.logic
local cfg = RANDOM_WEATHER_TEST.cfg
local n = 0
local function check(what, ok) n += 1 if not ok then error("FAILED: " .. what, 2) end end
local function rnd(k) return math.random(0, k - 1) end
local function weathers() local t = {} for _, c in calls do if c.hash then table.insert(t, c) end end return t end
local function winds() local t = {} for _, c in calls do if c.wind then table.insert(t, c.wind) end end return t end
local function frame() tick(0.016) end
local function pass(hours) for _ = 1, hours do hour = (hour + 1) % 24 frame() frame() end end
local function send(item, kind, value)
	seq += 1
	cmd = string.format('{"session":"t","seq":%d,"menu_id":"random_weather","item_id":"%s","type":"%s"%s}', seq, item, kind,
		if kind == "toggle" then ',"value":' .. tostring(value) else "")
end
local function click(item) send(item, "action") end

-- the logic
check("40 weathers", #L.W == 40)
check("looks: any, plain only, a season, and the fallback to plain", L.looks(1, 1) == 31 and L.looks(1, 2) == 1 and L.looks(1, 3) == 2 and L.looks(2, 5) == 1)
local names = {} for _, w in L.W do table.insert(names, w[2]) end
local fog, thunder
for i, w in L.W do if w[2] == "am_fog" then fog = i elseif w[2] == "am_thunder" then thunder = i end end
check("fog favours the morning, thunder the afternoon", L.by_hour(fog, 6) == 6 and L.by_hour(fog, 14) == 1 and L.by_hour(thunder, 15) == 5 and L.by_hour(thunder, 3) == 2 and L.by_hour(fog, nil) == 2)
local last, far, rare = 3, 0, 0
for _ = 1, 20000 do
	local i, look = L.pick(2, true, 1, nil, last, rnd)
	assert(i ~= last, "never the same twice")
	assert(bit32.btest(L.W[i][5], bit32.lshift(1, look - 1)), "a look that exists")
	if math.abs(L.W[i][4] - L.W[last][4]) > 3 then far += 1 end
	last = i
end
check("natural flow never jumps more than three steps", far == 0)
for _ = 1, 5000 do local i = L.pick(3, false, 1, nil, nil, rnd) if L.W[i][3] == 4 then rare += 1 end end
check("mostly fair leaves the rare group out", rare == 0)
for _ = 1, 2000 do local _, look = L.pick(1, false, 5, nil, nil, rnd) assert(look == 1 or look == 4, "summer or plain") end
check("the season setting picks the look", true)
for _ = 1, 2000 do
	local w = L.wait(6, true, 0, rnd) assert(w >= 3 and w <= 12)
	w = L.wait(6, true, 7, rnd) assert(w >= 1 and w <= 6)
end
check("wait: half to double, rough weather in half the time, exact when asked", L.wait(6, false, 0, rnd) == 6 and L.wait(6, false, 6, rnd) == 3 and L.wait(1, false, 9, rnd) == 1)
check("wind grows with roughness", L.wind(0, 0.5) < 2.3 and L.wind(9, 0.5) > 11 and L.wind(9, 1) < 15.2 and L.wind(3, 1) < L.wind(7, 0))
check("storm warning only for rougher weather within the hour", L.warns(8, 3, 1) and not L.warns(6, 0, 1) and not L.warns(8, 9, 1) and not L.warns(8, 3, 2))

-- the menu
check("the page is published", menu_json and menu_json:find('"random_weather"') and menu_json:find("Change every: 2 game hours") and menu_json:find("Say the new weather"))
check("the defaults, and a bad stored value ignored", cfg.on and cfg.say and cfg.every == 2 and cfg.mix == 1 and cfg.blend == 3)

-- the game
click("timing") frame() -- Varied -> Exact
check("a choice steps on, is kept and relabelled", cfg.timing == 2 and store.timing == 2 and menu_json:find("Timing: Exact"))
check("a weather right at the start", #weathers() == 1 and weathers()[1].blend == 30 and weathers()[1].over == true)
check("and wind with it", #winds() == 1 and winds()[1] > 0)
check("it says so", shown[#shown]:find("^Weather: ") ~= nil)
local ok = false for _, name in names do for _, s in { "", "_w", "_sp", "_su", "_au" } do if joaat(name .. s) == weathers()[1].hash then ok = true end end end
check("the hash is one of the game's weather names", ok)
frame() frame()
check("nothing more within the hour", #weathers() == 1)
click("every") frame() click("every") frame() -- 2 -> 3 -> 6 game hours; the wait in force was drawn before: it still counts
check("every is now 6 game hours", cfg.every == 4)
local before = #weathers()
pass(12)
check("changes go on as the hours pass", #weathers() > before)
before = #weathers()
click("hold") frame() pass(24)
check("held: no change", #weathers() == before and shown[#shown] == "Weather held")
click("hold") frame()
cutscene = true click("change") frame()
check("a cutscene keeps its weather", #weathers() == before)
cutscene, faded = false, true frame()
check("so does a black screen", #weathers() == before)
faded = false frame()
check("then the change comes", #weathers() == before + 1)
for _ = 1, 3 do click("blend") frame() end -- 30 s -> 60 s -> 2 min -> at once
check("blend steps round to at once", cfg.blend == 1)
click("change") frame()
check("at once: no blend", weathers()[#weathers()].over == false and weathers()[#weathers()].blend == 0)
click("forecast") frame()
check("the forecast names now and next", shown[#shown]:find("^Weather now: .+%. Next: .+, in about %d+ game hours$") ~= nil)
send("wind", "toggle", false) frame()
check("wind off: given back to the game once, and kept", winds()[#winds()] == -1 and store.wind == false)
local w = #winds() frame() frame()
check("only once", #winds() == w)
send("wind", "toggle", true) frame() click("change") frame()
check("wind back on", winds()[#winds()] > 0)
unload("reload")
check("an unload gives the wind back", winds()[#winds()] == -1)
vise.gameui = nil click("forecast") frame()
check("without the tip notice, the game's hint box", hints[#hints] and hints[#hints]:find("^Weather now: ") ~= nil)
send("on", "toggle", false) frame()
before = #weathers() pass(30)
check("off: no changes", #weathers() == before)
for _, l in logs do assert(not l:find("goes on without") and not l:find("could not"), l) end
check("no native failed", true)
print("random weather (VISE): " .. n .. " checks passed")
