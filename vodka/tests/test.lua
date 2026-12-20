-- Random Weather against a stub game: cd vodka && lua tests/test.lua
local frame, acts, cfg, notes, logs, calls = nil, {}, nil, {}, {}, {}
local hour, cutscene, faded = 12, false, false
RANDOM_WEATHER_TEST = {}
vh = {log = function(t) logs[#logs + 1] = t end, notify = function(t) notes[#notes + 1] = t end,
  on_frame = function(f) frame = f end,
  settings = function(list) cfg = {} for _, o in ipairs(list) do cfg[o.key] = o.default end return cfg end,
  page = function() return {action = function(_, label, f) acts[label] = f end} end,
  native = function(name, ...)
    local a = {...}
    if name == "CLOCK::GET_CLOCK_HOURS" then assert(#a == 0) return hour end
    if name == "AUDIO::_0x5729033625EDA6F2" then assert(#a == 0) return cutscene end
    if name == "CAM::IS_SCREEN_FADED_OUT" then assert(#a == 0) return faded end
    if name == "MISC::SET_WEATHER_TYPE" then
      -- ViceHook 0.13's table: 'vhbbbfbb'
      assert(#a == 7 and math.type(a[1]) == "integer" and a[1] >= 0 and a[1] <= 0xFFFFFFFF, "the hash")
      assert(a[2] == true and a[3] == true and type(a[4]) == "boolean" and math.type(a[5]) == "float" and a[6] == false and a[7] == false)
      calls[#calls + 1] = {hash = a[1], blend = a[5], over = a[4]}
      return
    end
    if name == "MISC::SET_WIND_SPEED" then assert(#a == 1 and type(a[1]) == "number") calls[#calls + 1] = {wind = a[1]} return end
    error("no " .. name)
  end}
math.randomseed(42)
dofile("scripts/randomweather/main.lua")
local L = RANDOM_WEATHER_TEST.logic
local n = 0
local function check(what, ok) n = n + 1 if not ok then error("FAILED: " .. what, 2) end end
local function rnd(k) return math.random(0, k - 1) end
local function weathers() local t = {} for _, c in ipairs(calls) do if c.hash then t[#t + 1] = c end end return t end
local function winds() local t = {} for _, c in ipairs(calls) do if c.wind then t[#t + 1] = c.wind end end return t end
local function pass(hours) for _ = 1, hours do hour = (hour + 1) % 24 frame() frame() end end

-- the logic
check("40 weathers", #L.W == 40)
check("joaat as the game hashes names", L.joaat("adder") == 0xB779A091 and L.joaat("am_thunder_storm_su") == 1997361294 and L.joaat("HAIL") == 1974067816)
check("looks: any, plain only, a season, and the fallback to plain", L.looks(1, 1) == 31 and L.looks(1, 2) == 1 and L.looks(1, 3) == 2 and L.looks(2, 5) == 1)
local names = {} for _, w in ipairs(L.W) do names[#names + 1] = w[2] end
local fog, thunder
for i, w in ipairs(L.W) do if w[2] == "am_fog" then fog = i elseif w[2] == "am_thunder" then thunder = i end end
check("fog favours the morning, thunder the afternoon", L.by_hour(fog, 6) == 6 and L.by_hour(fog, 14) == 1 and L.by_hour(thunder, 15) == 5 and L.by_hour(thunder, 3) == 2 and L.by_hour(fog, nil) == 2)
local last, far, rare = 3, 0, 0
for _ = 1, 20000 do
  local i, look = L.pick(2, true, 1, nil, last, rnd)
  assert(i ~= last, "never the same twice")
  assert((L.W[i][5] & (1 << (look - 1))) ~= 0, "a look that exists")
  if math.abs(L.W[i][4] - L.W[last][4]) > 3 then far = far + 1 end
  last = i
end
check("natural flow never jumps more than three steps", far == 0)
for _ = 1, 5000 do local i = L.pick(3, false, 1, nil, nil, rnd) if L.W[i][3] == 4 then rare = rare + 1 end end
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

-- the game
cfg.timing, cfg.every = "Exact", "2 game hours"
frame()
check("a weather right at the start", #weathers() == 1 and weathers()[1].blend == 30.0 and weathers()[1].over == true)
check("and wind with it", #winds() == 1 and winds()[1] > 0)
check("it says so", notes[#notes]:find("^Weather: "))
local ok = false for _, name in ipairs(names) do for _, s in ipairs({"", "_w", "_sp", "_su", "_au"}) do if L.joaat(name .. s) == weathers()[1].hash then ok = true end end end
check("the hash is one of the game's weather names", ok)
frame() frame()
check("nothing more within the hour", #weathers() == 1)
cfg.every = "6 game hours"  -- the wait in force was drawn before: it still counts
local before = #weathers()
pass(12)
check("changes go on as the hours pass", #weathers() > before)
before = #weathers()
acts["Hold or release the weather"]() pass(24)
check("held: no change", #weathers() == before and notes[#notes - 0] ~= nil)
acts["Hold or release the weather"]()
cutscene = true acts["Change the weather now"]() frame()
check("a cutscene keeps its weather", #weathers() == before)
cutscene, faded = false, true frame()
check("so does a black screen", #weathers() == before)
faded = false frame()
check("then the change comes", #weathers() == before + 1)
cfg.blend = "At once" acts["Change the weather now"]() frame()
check("at once: no blend", weathers()[#weathers()].over == false and weathers()[#weathers()].blend == 0.0)
acts["Weather forecast"]()
check("the forecast names now and next", notes[#notes]:find("^Weather now: .+%. Next: .+, in about %d+ game hours$"))
cfg.wind = false frame()
check("wind off: given back to the game once", winds()[#winds()] == -1.0)
local w = #winds() frame() frame()
check("only once", #winds() == w)
cfg.on = false before = #weathers() pass(30)
check("off: no changes", #weathers() == before)
for _, l in ipairs(logs) do assert(not l:find("goes on without") and not l:find("could not"), l) end
check("no native failed", true)
print("random weather: " .. n .. " checks passed")
