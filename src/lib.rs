//! Random Weather for PengVIn: every few game hours the weather is replaced by one picked at random.
//! shortcut: sets the weather with the title's own script native, so a mission's scripted weather can be replaced
//! too; hook the weather schedule (as PengVIn's cheat menu does) if that turns out to matter.

pub mod logic;

use std::panic::{AssertUnwindSafe, catch_unwind};
use std::sync::Mutex;
use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};

use logic::{Hours, MIXES, SEASONS, SUFFIX, WEATHERS};
use pengvin_mod::actions::ActionId;
use pengvin_mod::{Host, LogLevel, NativeMod, declare_mod};

// Native hashes for title 1.0.2.1, as PengVIn's own cheat-menu mod uses them.
const GET_CLOCK_HOURS: u64 = 0x3D4E_6E66_37D3_0DF7;
const SET_WEATHER_TYPE: u64 = 0x01F6_A4A5_A6E8_B0E5;
// From ViceHook's native table for the same title: both take nothing and answer a bool.
const IS_CUTSCENE_PLAYING: u64 = 0x5729_0336_25ED_A6F2;
const IS_SCREEN_FADED_OUT: u64 = 0x20D0_07B8_0AB8_D37F;
// (float m/s): an override; a negative speed gives the wind back to the title (PengVIn's `script_hook.rs`).
const SET_WIND_SPEED: u64 = 0x23FB_5660_2FF3_D27D;

const EVERY: &[&str] = &["1 game hour", "2 game hours", "3 game hours", "6 game hours", "12 game hours"];
const EVERY_HOURS: [u32; 5] = [1, 2, 3, 6, 12];
const FLOWS: &[&str] = &["Natural: drifts a few steps at a time", "Wild: anything can follow"];
const TIMINGS: &[&str] = &["Varied: half to double the time", "Exact"];
const BLENDS: &[&str] = &["At once", "15 seconds", "30 seconds", "60 seconds", "2 minutes"];
const BLEND_SECONDS: [f32; 5] = [0.0, 15.0, 30.0, 60.0, 120.0];

#[derive(Default)]
struct State {
    hours: Hours,
    last: Option<usize>,
    seed: u64,
    wait: u32,     // game hours to the next change; 0 until the first is drawn
    pending: bool, // a change is due and waits for a cutscene or a black screen to end
    held: bool,    // what was last said about holding
    next: Option<(usize, usize, [usize; 4])>, // the forecast: weather, look, and the settings it was drawn under
    warned: bool,  // the forecast's storm warning was shown
    windy: bool,   // this mod holds the wind
}

struct Weather {
    host: Host,
    state: Mutex<State>,
    ids: [AtomicU32; 12],
    now: AtomicBool,
    hold: AtomicBool,
    tell: AtomicBool,
}

impl Weather {
    fn id(&self, i: usize) -> u32 { self.ids[i].load(Ordering::Relaxed) }
}

impl NativeMod for Weather {
    fn init(host: Host) -> Result<Self, String> {
        use std::hash::BuildHasher;
        let seed = std::collections::hash_map::RandomState::new().hash_one(0u8) | 1;
        Ok(Self { host, state: Mutex::new(State { seed, ..State::default() }), ids: Default::default(), now: AtomicBool::new(false), hold: AtomicBool::new(false), tell: AtomicBool::new(false) })
    }

    fn register(&self, host: Host) -> Result<(), String> {
        let cfg = host.config();
        let mixes: Vec<&str> = MIXES.iter().map(|m| m.0).collect();
        let ids = [
            cfg.register_bool("on", "Random weather", "Replaces the weather with a random one on a schedule.", true, None, 0),
            cfg.register_choice("every", "Change every", "Game hours between two changes.", EVERY, 1, None, 0),
            cfg.register_choice("mix", "Mix", "Which weathers are likely.", &mixes, 0, None, 0),
            cfg.register_bool("start", "Change when the game starts", "Picks a weather as soon as you are in the world.", true, None, 0),
            cfg.register_bool("say", "Say the new weather", "Shows a short note when the weather changes.", true, None, 0),
            cfg.register_choice("flow", "Flow", "Natural moves from sun over clouds and rain to storms; Wild jumps.", FLOWS, 0, None, 0),
            cfg.register_choice("timing", "Timing", "Whether the time between two changes varies.", TIMINGS, 0, None, 0),
            cfg.register_choice("season", "Seasonal looks", "The title has winter, spring, summer and autumn looks of many weathers.", &SEASONS, 0, None, 0),
            cfg.register_choice("blend", "Change over", "How long the old weather takes to turn into the new.", BLENDS, 2, None, 0),
            cfg.register_bool("clock", "Follow the time of day", "Fog and mist favour the night and morning, thunder the afternoon.", true, None, 0),
            cfg.register_bool("wind", "Wind follows the weather", "Calm in fair weather, a gale in a storm. Off gives the wind back to the game.", true, None, 0),
            cfg.register_bool("warn", "Storm warning", "Says so about a game hour before rough weather arrives.", true, None, 0),
        ];
        for (slot, id) in self.ids.iter().zip(ids) {
            slot.store(id.ok_or("a setting could not be registered")?, Ordering::Relaxed);
        }
        let me = std::ptr::from_ref(self) as usize;
        let actions = host.actions();
        actions.action("now", "Change the weather now").description("Brings the forecast weather in at once.").on_trigger(on_now, me).ok_or("the action could not be registered")?;
        actions.action("tell", "Weather forecast").description("Says the weather now, what comes next and when.").on_trigger(on_tell, me).ok_or("the action could not be registered")?;
        actions.action("hold", "Hold or release the weather").description("Keeps the weather as it is until pressed again.").on_trigger(on_hold, me).ok_or("the action could not be registered")?;
        Ok(())
    }

    fn tick(&self, _frame: u32, _dt: f64, player_ready: bool) {
        let n = self.host.natives();
        if !player_ready || !n.on_script_thread() || !n.exists(SET_WEATHER_TYPE) {
            return;
        }
        let cfg = self.host.config();
        let Ok(mut s) = self.state.lock() else { return };
        // SAFETY: on the title's script thread; the native takes no arguments and returns one cell.
        let Some(hour) = (unsafe { n.call::<1>(GET_CLOCK_HOURS, &[]) }).map(|r| r[0] as u32) else { return };
        let every = EVERY_HOURS[(cfg.get_choice(self.id(1)) as usize).min(EVERY_HOURS.len() - 1)];
        let varied = cfg.get_choice(self.id(6)) == 0;
        let rough = s.last.map_or(0, |i| WEATHERS[i].rough);
        if s.wait == 0 {
            s.wait = logic::wait(every, varied, rough, logic::next(&mut s.seed));
        }
        let (wait, hold) = (s.wait, self.hold.load(Ordering::Relaxed));
        if hold != s.held {
            s.held = hold;
            self.host.toast(if hold { "Weather held" } else { "Weather released" }, 3000);
        }
        // the forecast: drawn ahead for the hour it is due, and again when a setting it depends on changes
        let clock = cfg.get_bool(self.id(9));
        let season = (cfg.get_choice(self.id(7)) as usize).min(SEASONS.len() - 1);
        let sig = [cfg.get_choice(self.id(2)) as usize, cfg.get_choice(self.id(5)) as usize, season, usize::from(clock)];
        if s.next.is_none_or(|n| n.2 != sig) {
            let at = clock.then(|| (hour + s.hours.left(wait)) % 24);
            let r = logic::next(&mut s.seed);
            let (i, look) = logic::pick(sig[0], sig[1] == 0, season, at, s.last, r);
            s.next = Some((i, look, sig));
            s.warned = false;
        }
        let (on, left) = (cfg.get_bool(self.id(0)), s.hours.left(wait));
        if let Some(n) = s.next.filter(|n| !s.warned && on && !hold && cfg.get_bool(self.id(11)) && logic::warns(WEATHERS[n.0].rough, rough, left)) {
            s.warned = true;
            self.host.toast(&format!("Storm warning: {} within the hour", WEATHERS[n.0].label.to_lowercase()), 5000);
        }
        // the wind is given back once when the setting or the mod is turned off
        if s.windy && !(on && cfg.get_bool(self.id(10))) && n.exists(SET_WIND_SPEED) {
            s.windy = false;
            // SAFETY: on the script thread; one float cell. Negative: the title's own wind again.
            unsafe { n.call_void(SET_WIND_SPEED, &[u64::from((-1.0f32).to_bits())]) };
        }
        if self.tell.swap(false, Ordering::Relaxed) {
            let now = s.last.map_or("the game's own", |i| WEATHERS[i].label);
            let then = s.next.map_or("?", |n| WEATHERS[n.0].label);
            let when = if hold { "held".to_owned() } else { format!("in about {} game hours", s.hours.left(wait)) };
            self.host.toast(&format!("Weather now: {now}. Next: {then}, {when}"), 5000);
        }
        if s.hours.due(hour, wait, cfg.get_bool(self.id(3))) && cfg.get_bool(self.id(0)) && !hold {
            s.pending = true;
        }
        s.pending |= self.now.swap(false, Ordering::Relaxed);
        if !s.pending {
            return;
        }
        // SAFETY: on the script thread; both natives take nothing and return one cell. A scene keeps its own weather.
        let busy = [IS_CUTSCENE_PLAYING, IS_SCREEN_FADED_OUT].iter().any(|h| n.exists(*h) && unsafe { n.call::<1>(*h, &[]) }.is_some_and(|r| r[0] & 0xFF != 0));
        if busy {
            return;
        }
        s.pending = false;
        let Some((i, look, _)) = s.next.take() else { return };
        s.last = Some(i);
        s.wait = logic::wait(every, varied, WEATHERS[i].rough, logic::next(&mut s.seed));
        let (label, name) = (WEATHERS[i].label, format!("{}{}", WEATHERS[i].name, SUFFIX[look]));
        let blend = BLEND_SECONDS[(cfg.get_choice(self.id(8)) as usize).min(BLEND_SECONDS.len() - 1)];
        // SAFETY: on the script thread. Cells as PengVIn's cheat menu passes them (name hash, 1, 1, ...); the fourth
        // and fifth are "transition" and its seconds by the native's signature in ViceHook's table.
        unsafe { n.call_void(SET_WEATHER_TYPE, &[u64::from(logic::joaat(&name)), 1, 1, u64::from(blend > 0.0), u64::from(blend.to_bits()), 0, 0]) };
        let mut wind = -1.0;
        if on && cfg.get_bool(self.id(10)) && n.exists(SET_WIND_SPEED) {
            wind = logic::wind(WEATHERS[i].rough, logic::next(&mut s.seed));
            s.windy = true;
            // SAFETY: on the script thread; one float cell, metres a second.
            unsafe { n.call_void(SET_WIND_SPEED, &[u64::from(wind.to_bits())]) };
        }
        self.host.log(LogLevel::Info, &format!("weather set to {label} ({name}) at {hour:02}h over {blend:.0} s, wind {wind:.0} m/s, next in {} game hours", s.wait));
        if cfg.get_bool(self.id(4)) {
            self.host.toast(&format!("Weather: {label}"), 3000);
        }
    }
}

/// Runs `f` on the mod an action was registered with.
fn with(user: usize, f: impl FnOnce(&Weather)) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        // SAFETY: `user` is the live `Weather` registered in `NativeMod::register`.
        if let Some(m) = unsafe { (user as *const Weather).as_ref() } {
            f(m);
        }
    }));
}
unsafe extern "C" fn on_now(user: usize, _id: ActionId) {
    with(user, |m| m.now.store(true, Ordering::Relaxed));
}
unsafe extern "C" fn on_tell(user: usize, _id: ActionId) {
    with(user, |m| m.tell.store(true, Ordering::Relaxed));
}
unsafe extern "C" fn on_hold(user: usize, _id: ActionId) {
    with(user, |m| { m.hold.fetch_xor(true, Ordering::Relaxed); }); // said from `tick`, on the script thread
}

declare_mod!(Weather);
