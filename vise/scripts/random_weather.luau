-- Random Weather for VISE (Luau): every few game hours the weather is replaced by one picked at random. The VISE twin
-- of the PengVIn and ViceHook mods of the same name; the choosing is the same.
-- Settings and actions: VISE menu (F4) > Extensions & Custom Menus > Random Weather.
-- shortcut: sets the weather with the game's own script native, so a mission's scripted weather can be replaced
-- outside cutscenes; needs a "mission running" native that this build's table does not name.

local MenuBridge = require("menu_bridge")

-- label, the game's name, group (1 fair, 2 wet, 3 severe, 4 rare), roughness 0 (sunny) to 9 (hurricane), and which
-- looks exist: bit 0 the plain one, then winter, spring, summer, autumn (SUFFIX).
local W = {
	{ "High pressure", "am_highpressure", 1, 0, 31 },
	{ "High pressure, cool", "am_highpressure_cool", 1, 0, 1 },
	{ "Sunny", "am_sunny", 1, 0, 31 },
	{ "Clear", "am_clear", 1, 0, 31 },
	{ "Clear, cool", "am_clear_cool", 1, 0, 25 },
	{ "Scattered clouds", "am_scattered_clouds", 1, 1, 31 },
	{ "Cloudy", "am_clouds", 1, 2, 29 },
	{ "Mixed", "am_mixed", 1, 2, 31 },
	{ "Mixed, heavy", "am_mixed_heavy", 1, 3, 25 },
	{ "Bright overcast", "am_overcast_bright", 1, 2, 31 },
	{ "Light overcast", "am_overcast_light", 1, 3, 1 },
	{ "Overcast", "am_overcast", 1, 3, 25 },
	{ "Haze", "am_haze", 1, 1, 25 },
	{ "Haze, cool", "am_haze_cool", 1, 1, 9 },
	{ "Heavy haze", "am_veryhaze", 1, 2, 9 },
	{ "Misty", "am_misty", 2, 2, 23 },
	{ "Patchy mist", "am_patchymist", 2, 2, 23 },
	{ "Fog", "am_fog", 2, 3, 23 },
	{ "Dense fog", "am_veryfoggy", 2, 4, 23 },
	{ "Sea fog", "am_seafog", 2, 3, 23 },
	{ "Drizzle", "am_drizzle", 2, 3, 31 },
	{ "Shower", "am_shower", 2, 4, 31 },
	{ "Clearing shower", "am_shower_clear", 2, 3, 28 },
	{ "Mixed shower", "am_shower_mixed", 2, 4, 28 },
	{ "Heavy mixed shower", "am_shower_mixedh", 2, 4, 28 },
	{ "Thin shower", "am_shower_thin", 2, 3, 28 },
	{ "Thick shower", "am_shower_thick", 2, 5, 28 },
	{ "Convection", "am_convection", 2, 4, 31 },
	{ "Rain", "am_rain", 2, 5, 29 },
	{ "Heavy shower", "am_heavyshowera", 3, 5, 25 },
	{ "Long heavy shower", "am_heavyshowerb", 3, 6, 25 },
	{ "Heavy rain", "am_heavyrain", 3, 6, 29 },
	{ "Thunder", "am_thunder", 3, 6, 25 },
	{ "Thick thunder", "am_thunder_thick", 3, 7, 24 },
	{ "Lightning", "am_thunder_lightning", 3, 7, 25 },
	{ "Thunderstorm", "am_thunder_storm", 3, 7, 25 },
	{ "Tropical storm", "am_tropical_storm", 3, 8, 25 },
	{ "Hurricane", "am_hurricane", 3, 9, 17 },
	{ "Sandstorm", "sandstorm", 4, 5, 1 },
	{ "Hail", "hail", 4, 6, 1 },
}
local SUFFIX = { "", "_w", "_sp", "_su", "_au" }
local EVERY = { "1 game hour", "2 game hours", "3 game hours", "6 game hours", "12 game hours" }
local EVERY_HOURS = { 1, 2, 3, 6, 12 }
local MIXES = { "Anything, equally likely", "Balanced", "Mostly fair", "Stormy" }
local MIX_WEIGHTS = { { 1, 1, 1, 1 }, { 6, 4, 2, 1 }, { 10, 3, 1, 0 }, { 2, 4, 6, 1 } } -- per group
local FLOWS = { "Natural: drifts a few steps at a time", "Wild: anything can follow" }
local TIMINGS = { "Varied: half to double the time", "Exact" }
local SEASONS = { "Any season's look", "Plain only", "Winter", "Spring", "Summer", "Autumn" }
local BLENDS = { "At once", "15 seconds", "30 seconds", "60 seconds", "2 minutes" }
local BLEND_SECONDS = { 0, 15, 30, 60, 120 }
local NEAR = { 6, 6, 3, 1 } -- natural flow: how likely a weather 0, 1, 2, 3 roughness steps away is; further: never

-- The settings, kept in vise.storage: toggles as booleans, choices as the index of the chosen option.
local TOGGLES = {
	{ "on", "Random weather", true },
	{ "clock", "Follow the time of day", true },
	{ "wind", "Wind follows the weather", true },
	{ "warn", "Storm warning", true },
	{ "start", "Change when the game starts", true },
	{ "say", "Say the new weather", true },
}
local CHOICES = {
	{ "every", "Change every", EVERY, 2 },
	{ "mix", "Mix", MIXES, 1 },
	{ "flow", "Flow", FLOWS, 1 },
	{ "timing", "Timing", TIMINGS, 1 },
	{ "season", "Seasonal looks", SEASONS, 1 },
	{ "blend", "Change over", BLENDS, 3 },
}
local cfg = {}
for _, t in TOGGLES do
	local v = vise.storage.get(t[1])
	cfg[t[1]] = if type(v) == "boolean" then v else t[3]
end
for _, c in CHOICES do
	local v = vise.storage.get(c[1])
	cfg[c[1]] = if type(v) == "number" and v >= 1 and v <= #c[3] and v % 1 == 0 then v else c[4]
end

-- The looks of weather i the season setting (1 any, 2 plain only, 3 to 6 one season) allows, as a bit mask; a season
-- the weather has no look for falls back to the plain look.
local function looks(i, season)
	local all = W[i][5]
	if season == 1 then
		return all
	end
	if season == 2 then
		return bit32.band(all, 1)
	end
	local bit = bit32.lshift(1, season - 2)
	return if bit32.band(all, bit) ~= 0 then bit else bit32.band(all, 1)
end

-- How much the clock favours weather i (2 is neutral): mist and fog belong to the night and the morning, thunder and
-- convection to the afternoon and evening. No hour: the clock does not matter.
local function by_hour(i, hour)
	local name = W[i][2]
	if not hour then
		return 2
	end
	if name:find("mist") or name:find("fog") then
		return if hour >= 3 and hour <= 9 then 6 elseif hour >= 11 and hour <= 18 then 1 else 2
	elseif name:find("thunder") or name:find("convection") then
		return if hour >= 13 and hour <= 20 then 5 else 2
	end
	return 2
end

-- The weather and its look (an index into SUFFIX): by the mix's weights, never `last` again, only weathers with a
-- look the season allows. With `natural`, weathers close to `last` in roughness are far more likely and those more
-- than three steps away are left out. rnd(n) gives a whole number from 0 to n - 1.
local function pick(mix, natural, season, hour, last, rnd)
	local function weight(i, nat)
		local near = 1
		if last == i then
			near = 0
		elseif last and nat then
			near = NEAR[math.abs(W[i][4] - W[last][4]) + 1] or 0
		end
		if looks(i, season) == 0 then
			return 0
		end
		return MIX_WEIGHTS[mix][W[i][3]] * near * by_hour(i, hour)
	end
	local function total(nat)
		local t = 0
		for i = 1, #W do
			t += weight(i, nat)
		end
		return t
	end
	-- a mix that leaves nothing near enough falls back to any weather of the mix
	natural = natural and total(true) > 0
	local left, chosen = rnd(math.max(1, total(natural))), 1
	for i = 1, #W do
		local w = weight(i, natural)
		if left < w then
			chosen = i
			break
		end
		left -= w
	end
	local mask, bits = math.max(1, looks(chosen, season)), {}
	for b = 0, 4 do
		if bit32.btest(mask, bit32.lshift(1, b)) then
			table.insert(bits, b + 1)
		end
	end
	return chosen, bits[rnd(#bits) + 1]
end

-- Game hours until the next change: `every`, or with `varied` anything from half of it to double (at least one).
-- Rough weather (6 and up: heavy rain, thunder, storms) passes in half the time.
local function wait(every, varied, rough, rnd)
	if rough >= 6 then
		every = math.max(1, every // 2)
	end
	if not varied then
		return math.max(1, every)
	end
	local lo, hi = math.max(1, every // 2), math.max(1, every * 2)
	return lo + rnd(hi - lo + 1)
end

-- Wind in m/s: about 1 to 2 when calm, up to about 15 in a hurricane. u is 0 to 1.
local function wind(rough, u)
	local base = 1 + 1.2 * math.clamp(rough, 0, 9)
	return base + u * (1 + base * 0.2)
end

-- Whether to warn: the forecast is rough (7 or more), rougher than now, and at most one game hour away.
local function warns(next_rough, now_rough, hours_left)
	return next_rough >= 7 and next_rough > now_rough and hours_left <= 1
end

local function rnd(n)
	return math.random(0, n - 1)
end

local said = {}
-- A native by name and signature; on an error, says so once and gives `default`.
local function native(default, name, sig, ...)
	local ok, value = pcall(vise.native.call, name, sig, ...)
	if ok then
		return value
	end
	if not said[name] then
		said[name] = true
		vise.log("random_weather: goes on without " .. name .. ": " .. tostring(value))
	end
	return default
end

-- A note on screen: VISE's tip notice where the host has it, else the game's own hint box. Tick thread only.
local function say(text)
	vise.log("random_weather: " .. text)
	if type(vise.gameui) == "table" and vise.gameui.available() then
		local ok, id = pcall(vise.gameui.notice, "tip", "", text, nil, 5)
		if ok and type(id) == "number" then
			return
		end
	end
	local body = buffer.create(#text + 1) -- zero-filled: the last byte ends the string
	buffer.writestring(body, 0, text)
	native(nil, "VISE::_SHOW_HINT", "buf,buf,f32,u32,u32,u32,u32->i32", buffer.create(1), body, 5, 0, 0, 0, 0)
end

local last, wait_h, pending, hold, forecast, warned, windy -- forecast: {weather, look, the settings it was drawn under}
local notes = {} -- notes from the menu, said on the next tick (natives are for the tick only)
local seen_hour, passed = nil, 0

-- Counts game hours as the clock's hour changes; true when `every` have passed (and at the first hour seen when
-- at_start). A clock set by hand counts as one hour.
local function due(hour, every, at_start)
	if seen_hour == nil then
		seen_hour = hour
		return at_start
	end
	if seen_hour == hour then
		return false
	end
	seen_hour, passed = hour, passed + 1
	if passed >= math.max(1, every) then
		passed = 0
		return true
	end
	return false
end
local function left(every)
	return math.max(1, every - passed)
end

-- The menu page.
local bridge = MenuBridge.new()
local page = bridge:add_menu("random_weather", "Random Weather", "A new sky every few game hours.")
page:add_action("change", "Change the weather now", "Draws the next weather and changes to it.", function()
	pending = true
end)
page:add_action("forecast", "Weather forecast", "The weather now, what comes next and when.", function()
	local now = if last then W[last][1] else "the game's own"
	local nxt = if forecast then W[forecast[1]][1] else "?"
	local when = if hold then "held" else string.format("in about %d game hours", left(wait_h or 1))
	table.insert(notes, string.format("Weather now: %s. Next: %s, %s", now, nxt, when))
end)
page:add_action("hold", "Hold or release the weather", "Keeps the weather as it is until pressed again.", function()
	hold = not hold
	table.insert(notes, if hold then "Weather held" else "Weather released")
end)
for _, t in TOGGLES do
	page:add_toggle(t[1], t[2], nil, cfg[t[1]], function(on)
		cfg[t[1]] = on
		vise.storage.set(t[1], on)
	end)
end
local function choice_label(c)
	return c[2] .. ": " .. c[3][cfg[c[1]]]
end
for _, c in CHOICES do
	page:add_action(c[1], choice_label(c), "Press for the next option.", function()
		cfg[c[1]] = cfg[c[1]] % #c[3] + 1
		vise.storage.set(c[1], cfg[c[1]])
		page:set_label(c[1], choice_label(c))
	end)
end
bridge:sync(true)

vise.on_tick(function(_dt)
	bridge:poll()
	if bridge:is_dirty() then
		bridge:sync(false)
	end
	if not vise.native.available() then
		return
	end
	for _, text in notes do
		say(text)
	end
	table.clear(notes)
	local hour = native(nil, "CLOCK::GET_CLOCK_HOURS", "->i32")
	if not hour then
		return
	end
	local every = EVERY_HOURS[cfg.every]
	local varied = cfg.timing == 1
	local rough = if last then W[last][4] else 0
	wait_h = wait_h or wait(every, varied, rough, rnd)
	-- the forecast: drawn ahead for the hour it is due, and again when a setting it depends on changes
	local sig = cfg.mix .. "|" .. cfg.flow .. "|" .. cfg.season .. "|" .. tostring(cfg.clock)
	if not forecast or forecast[3] ~= sig then
		local at = if cfg.clock then (hour + left(wait_h)) % 24 else nil
		local i, look = pick(cfg.mix, cfg.flow == 1, cfg.season, at, last, rnd)
		forecast, warned = { i, look, sig }, false
	end
	if not warned and cfg.on and not hold and cfg.warn and warns(W[forecast[1]][4], rough, left(wait_h)) then
		warned = true
		say("Storm warning: " .. W[forecast[1]][1]:lower() .. " within the hour")
	end
	-- the wind is given back once when the setting or the mod is turned off: a negative speed is the game's own again
	if windy and not (cfg.on and cfg.wind) then
		windy = false
		native(nil, "MISC::SET_WIND_SPEED", "f32->", -1.0)
	end
	if due(hour, wait_h, cfg.start) and cfg.on and not hold then
		pending = true
	end
	if not pending then
		return
	end
	-- a scene keeps its own weather
	if
		native(false, "ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b")
		or native(false, "CAMERA::IS_SCREEN_FADED_OUT", "->b")
	then
		return
	end
	pending = false
	local i, look = forecast[1], forecast[2]
	forecast, last = nil, i
	wait_h = wait(every, varied, W[i][4], rnd)
	local name = W[i][2] .. SUFFIX[look]
	local blend = BLEND_SECONDS[cfg.blend]
	-- (name hash, true, true, blend over time, its seconds, false, false): as the PengVIn mod passes them
	local ok, why =
		pcall(vise.native.call, "MISC::SET_WEATHER_TYPE", "u32,b,b,b,f32,b,b->", vise.joaat(name), true, true, blend > 0, blend, false, false)
	if not ok then
		if not said.set then
			said.set = true
			vise.log("random_weather: the weather could not be set: " .. tostring(why))
		end
		return
	end
	local speed = -1
	if cfg.on and cfg.wind then
		speed = wind(W[i][4], math.random())
		windy = true
		native(nil, "MISC::SET_WIND_SPEED", "f32->", speed)
	end
	vise.log(string.format(
		"random_weather: weather set to %s (%s) at %02dh over %d s, wind %.0f m/s, next in %d game hours",
		W[i][1], name, hour, blend, speed, wait_h
	))
	if cfg.say then
		say("Weather: " .. W[i][1])
	end
end)

-- a reload or unload gives the wind back to the game
if type(vise.on_unload) == "function" then
	vise.on_unload(function()
		if windy then
			pcall(vise.native.call, "MISC::SET_WIND_SPEED", "f32->", -1.0)
		end
	end)
end

-- for the tests
if RANDOM_WEATHER_TEST then
	RANDOM_WEATHER_TEST.logic = { W = W, looks = looks, by_hour = by_hour, pick = pick, wait = wait, wind = wind, warns = warns }
	RANDOM_WEATHER_TEST.cfg = cfg
end
