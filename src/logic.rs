//! The choosing, apart from the title so it can be tested.

/// One weather: its name in the title, its group (fair, wet, severe, rare), how rough it is from 0 (sunny) to
/// 9 (hurricane), and which looks exist: bit 0 the plain one, then winter, spring, summer, autumn (`SUFFIX`).
pub struct W {
    pub label: &'static str,
    pub name: &'static str,
    pub group: usize,
    pub rough: i32,
    pub looks: u8,
}

/// The title's weather types (build 1.0.2.1, names from ViceHook's generated list; mission and calibration types and
/// the irregularly named seasonal ones are left out; hail is from PengVIn's cheat menu).
pub const WEATHERS: [W; 40] = [
    W { label: "High pressure", name: "am_highpressure", group: 0, rough: 0, looks: 31 },
    W { label: "High pressure, cool", name: "am_highpressure_cool", group: 0, rough: 0, looks: 1 },
    W { label: "Sunny", name: "am_sunny", group: 0, rough: 0, looks: 31 },
    W { label: "Clear", name: "am_clear", group: 0, rough: 0, looks: 31 },
    W { label: "Clear, cool", name: "am_clear_cool", group: 0, rough: 0, looks: 25 },
    W { label: "Scattered clouds", name: "am_scattered_clouds", group: 0, rough: 1, looks: 31 },
    W { label: "Cloudy", name: "am_clouds", group: 0, rough: 2, looks: 29 },
    W { label: "Mixed", name: "am_mixed", group: 0, rough: 2, looks: 31 },
    W { label: "Mixed, heavy", name: "am_mixed_heavy", group: 0, rough: 3, looks: 25 },
    W { label: "Bright overcast", name: "am_overcast_bright", group: 0, rough: 2, looks: 31 },
    W { label: "Light overcast", name: "am_overcast_light", group: 0, rough: 3, looks: 1 },
    W { label: "Overcast", name: "am_overcast", group: 0, rough: 3, looks: 25 },
    W { label: "Haze", name: "am_haze", group: 0, rough: 1, looks: 25 },
    W { label: "Haze, cool", name: "am_haze_cool", group: 0, rough: 1, looks: 9 },
    W { label: "Heavy haze", name: "am_veryhaze", group: 0, rough: 2, looks: 9 },
    W { label: "Misty", name: "am_misty", group: 1, rough: 2, looks: 23 },
    W { label: "Patchy mist", name: "am_patchymist", group: 1, rough: 2, looks: 23 },
    W { label: "Fog", name: "am_fog", group: 1, rough: 3, looks: 23 },
    W { label: "Dense fog", name: "am_veryfoggy", group: 1, rough: 4, looks: 23 },
    W { label: "Sea fog", name: "am_seafog", group: 1, rough: 3, looks: 23 },
    W { label: "Drizzle", name: "am_drizzle", group: 1, rough: 3, looks: 31 },
    W { label: "Shower", name: "am_shower", group: 1, rough: 4, looks: 31 },
    W { label: "Clearing shower", name: "am_shower_clear", group: 1, rough: 3, looks: 28 },
    W { label: "Mixed shower", name: "am_shower_mixed", group: 1, rough: 4, looks: 28 },
    W { label: "Heavy mixed shower", name: "am_shower_mixedh", group: 1, rough: 4, looks: 28 },
    W { label: "Thin shower", name: "am_shower_thin", group: 1, rough: 3, looks: 28 },
    W { label: "Thick shower", name: "am_shower_thick", group: 1, rough: 5, looks: 28 },
    W { label: "Convection", name: "am_convection", group: 1, rough: 4, looks: 31 },
    W { label: "Rain", name: "am_rain", group: 1, rough: 5, looks: 29 },
    W { label: "Heavy shower", name: "am_heavyshowera", group: 2, rough: 5, looks: 25 },
    W { label: "Long heavy shower", name: "am_heavyshowerb", group: 2, rough: 6, looks: 25 },
    W { label: "Heavy rain", name: "am_heavyrain", group: 2, rough: 6, looks: 29 },
    W { label: "Thunder", name: "am_thunder", group: 2, rough: 6, looks: 25 },
    W { label: "Thick thunder", name: "am_thunder_thick", group: 2, rough: 7, looks: 24 },
    W { label: "Lightning", name: "am_thunder_lightning", group: 2, rough: 7, looks: 25 },
    W { label: "Thunderstorm", name: "am_thunder_storm", group: 2, rough: 7, looks: 25 },
    W { label: "Tropical storm", name: "am_tropical_storm", group: 2, rough: 8, looks: 25 },
    W { label: "Hurricane", name: "am_hurricane", group: 2, rough: 9, looks: 17 },
    W { label: "Sandstorm", name: "sandstorm", group: 3, rough: 5, looks: 1 },
    W { label: "Hail", name: "hail", group: 3, rough: 6, looks: 1 },
];

pub const SUFFIX: [&str; 5] = ["", "_w", "_sp", "_su", "_au"];
pub const SEASONS: [&str; 6] = ["Any season's look", "Plain only", "Winter", "Spring", "Summer", "Autumn"];

/// The looks of weather `i` that the season setting allows, as a bit mask: any, plain only, or one season (which
/// falls back to the plain look where the weather has no look for that season).
pub fn looks(i: usize, season: usize) -> u8 {
    let all = WEATHERS[i].looks;
    match season {
        0 => all,
        1 => all & 1,
        n => if all & (1 << (n - 1).min(4)) != 0 { 1 << (n - 1).min(4) } else { all & 1 },
    }
}

/// How likely one weather of each group (fair, wet, severe, rare) is, per mix.
pub const MIXES: [(&str, [u32; 4]); 4] = [
    ("Anything, equally likely", [1, 1, 1, 1]),
    ("Balanced", [6, 4, 2, 1]),
    ("Mostly fair", [10, 3, 1, 0]),
    ("Stormy", [2, 4, 6, 1]),
];

/// The weather and its look (an index into `SUFFIX`) for random number `r`: by the mix's weights, never `last`
/// again, only weathers with a look the season setting allows. With `natural`, weathers close to `last` in roughness
/// are far more likely and those more than three steps away are left out.
pub fn pick(mix: usize, natural: bool, season: usize, hour: Option<u32>, last: Option<usize>, r: u64) -> (usize, usize) {
    let weight = |i: usize, natural: bool| {
        let near = match last {
            Some(l) if l == i => 0,
            Some(l) if natural => [6, 6, 3, 1].get((WEATHERS[i].rough - WEATHERS[l].rough).unsigned_abs() as usize).copied().unwrap_or(0),
            _ => 1,
        };
        if looks(i, season) == 0 { 0 } else { u64::from(MIXES[mix.min(MIXES.len() - 1)].1[WEATHERS[i].group]) * near * by_hour(i, hour) }
    };
    // a mix that leaves nothing near enough falls back to any weather of the mix
    let natural = natural && (0..WEATHERS.len()).any(|i| weight(i, true) > 0);
    let total: u64 = (0..WEATHERS.len()).map(|i| weight(i, natural)).sum();
    let mut left = r % total.max(1);
    let mut chosen = 0;
    for i in 0..WEATHERS.len() {
        let w = weight(i, natural);
        if left < w {
            chosen = i;
            break;
        }
        left -= w;
    }
    // the look: one of the allowed bits, by the higher bits of `r`
    let mask = looks(chosen, season).max(1);
    let nth = (r >> 32) as u32 % mask.count_ones();
    let look = (0..5).filter(|b| mask & (1 << b) != 0).nth(nth as usize).unwrap_or(0);
    (chosen, look)
}

/// How much the clock favours weather `i` (2 is neutral): mist and fog belong to the night and the morning and
/// burn off by day; thunder and convection build in the afternoon and evening. `None`: the clock does not matter.
pub fn by_hour(i: usize, hour: Option<u32>) -> u64 {
    let (Some(h), name) = (hour, WEATHERS[i].name) else { return 2 };
    if name.contains("mist") || name.contains("fog") {
        if (3..=9).contains(&h) { 6 } else if (11..=18).contains(&h) { 1 } else { 2 }
    } else if name.contains("thunder") || name.contains("convection") {
        if (13..=20).contains(&h) { 5 } else { 2 }
    } else {
        2
    }
}

/// Game hours until the next change: `every`, or with `varied` anything from half of it to double (at least one).
/// Rough weather (`rough` 6 and up: heavy rain, thunder, storms) passes in half the time.
pub fn wait(every: u32, varied: bool, rough: i32, r: u64) -> u32 {
    let every = if rough >= 6 { (every / 2).max(1) } else { every };
    if !varied {
        return every.max(1);
    }
    let (lo, hi) = ((every / 2).max(1), (every * 2).max(1));
    lo + (r % u64::from(hi - lo + 1)) as u32
}

/// xorshift64: enough for weather, and no dependency.
pub fn next(seed: &mut u64) -> u64 {
    *seed ^= *seed << 13;
    *seed ^= *seed >> 7;
    *seed ^= *seed << 17;
    *seed
}

/// Counts game hours as the clock's hour changes; true when `every` of them have passed (and at the first hour seen
/// when `at_start`). A clock set back or forward by hand counts as one hour.
#[derive(Default)]
pub struct Hours {
    last: Option<u32>,
    passed: u32,
}

impl Hours {
    pub fn due(&mut self, hour: u32, every: u32, at_start: bool) -> bool {
        match self.last {
            None => {
                self.last = Some(hour);
                return at_start;
            }
            Some(h) if h == hour => return false,
            _ => {}
        }
        self.last = Some(hour);
        self.passed += 1;
        if self.passed >= every.max(1) {
            self.passed = 0;
            return true;
        }
        false
    }

    /// Game hours left until `every` have passed (at least one).
    pub fn left(&self, every: u32) -> u32 {
        every.saturating_sub(self.passed).max(1)
    }
}

/// The title's name hash (joaat of the lower-case name).
pub fn joaat(s: &str) -> u32 {
    let mut h: u32 = 0;
    for b in s.bytes() {
        h = h.wrapping_add(u32::from(b.to_ascii_lowercase()));
        h = h.wrapping_add(h << 10);
        h ^= h >> 6;
    }
    h = h.wrapping_add(h << 3);
    h ^= h >> 11;
    h.wrapping_add(h << 15)
}

/// Wind in m/s for a weather of roughness `rough` (0 to 9) and random number `r`: about 1 to 2 when calm, up to
/// about 15 in a hurricane (ViceHook's menu offers 0 to 12), never the same twice.
pub fn wind(rough: i32, r: u64) -> f32 {
    let base = 1.0 + 1.2 * rough.clamp(0, 9) as f32;
    base + (r % 1000) as f32 / 1000.0 * (1.0 + base * 0.2)
}

/// Whether to warn now: the forecast is rough (7 or more), it is rougher than now, and at most one game hour away.
pub fn warns(next_rough: i32, now_rough: i32, hours_left: u32) -> bool {
    next_rough >= 7 && next_rough > now_rough && hours_left <= 1
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pick_follows_the_mix_and_never_repeats() {
        let mut seed = 0x9E37_79B9_7F4A_7C15;
        let mut seen = [0u32; WEATHERS.len()];
        let mut last = None;
        for _ in 0..40_000 {
            let (i, _) = pick(0, false, 0, None, last, next(&mut seed));
            assert_ne!(Some(i), last);
            seen[i] += 1;
            last = Some(i);
        }
        assert!(seen.iter().all(|n| *n > 600), "equal mix reaches every weather: {seen:?}");
        let mut last = None;
        for _ in 0..5_000 {
            let (i, _) = pick(2, false, 0, None, last, next(&mut seed));
            assert!(WEATHERS[i].group != 3, "mostly fair never picks the rare ones");
            last = Some(i);
        }
        assert!(pick(9, false, 0, None, None, 5).0 < WEATHERS.len(), "a mix out of range falls back");
    }

    #[test]
    fn natural_flow_moves_a_few_steps_and_still_reaches_everything() {
        let mut seed = 0x1234_5678_9ABC_DEF1;
        for mix in 0..MIXES.len() {
            for season in 0..SEASONS.len() {
                let (mut last, mut seen) = (None::<usize>, [false; WEATHERS.len()]);
                for _ in 0..30_000 {
                    let (i, look) = pick(mix, true, season, Some(12), last, next(&mut seed));
                    assert_ne!(Some(i), last);
                    assert!(WEATHERS[i].looks & (1 << look) != 0, "{} has look {look}", WEATHERS[i].label);
                    if let Some(l) = last {
                        assert!((WEATHERS[i].rough - WEATHERS[l].rough).abs() <= 3, "{} after {}", WEATHERS[i].label, WEATHERS[l].label);
                    }
                    seen[i] = true;
                    last = Some(i);
                }
                let allowed = |i: usize| MIXES[mix].1[WEATHERS[i].group] > 0 && looks(i, season) != 0;
                assert!((0..WEATHERS.len()).all(|i| !seen[i] || allowed(i)), "mix {mix} season {season}: nothing it leaves out");
                // the roughest storms are rare by design in a fair mix, so only the rest must show up in this many draws
                assert!((0..WEATHERS.len()).all(|i| seen[i] || !allowed(i) || WEATHERS[i].rough > 6), "mix {mix} season {season}: {seen:?}");
            }
        }
    }

    #[test]
    fn the_season_setting_picks_the_look() {
        let mut seed = 99;
        let mut any = [false; 5];
        for _ in 0..5_000 {
            let r = next(&mut seed);
            any[pick(0, false, 0, None, None, r).1] = true;
            assert_eq!(pick(0, false, 1, None, None, r).1, 0, "plain only");
            let (i, look) = pick(0, false, 2, None, None, r);
            assert!(look == 1 || (look == 0 && WEATHERS[i].looks & 2 == 0), "winter, or plain where there is no winter look");
        }
        assert_eq!(any, [true; 5], "any season reaches every look");
        assert_eq!(looks(22, 1), 0, "a shower that only exists in seasons is left out of plain only");
        assert_eq!(looks(22, 2), 0, "and of winter");
    }

    #[test]
    fn wait_stays_between_half_and_double() {
        let mut seed = 77;
        assert_eq!(wait(3, false, 0, 123), 3);
        let all: Vec<u32> = (0..2_000).map(|_| wait(2, true, 0, next(&mut seed))).collect();
        assert!(all.iter().all(|w| (1..=4).contains(w)) && all.contains(&1) && all.contains(&4));
        assert_eq!(wait(1, true, 0, 0), 1);
        assert_eq!(wait(6, false, 7, 0), 3, "a storm passes in half the time");
        assert_eq!(wait(1, false, 9, 0), 1);
    }

    #[test]
    fn the_clock_favours_fog_in_the_morning_and_thunder_in_the_afternoon() {
        let count = |hour: Option<u32>, word: &str| {
            let mut seed = 4242;
            (0..20_000).filter(|_| WEATHERS[pick(0, false, 0, hour, None, next(&mut seed)).0].name.contains(word)).count()
        };
        assert!(count(Some(6), "fog") > 2 * count(Some(14), "fog"), "fog: morning over afternoon");
        assert!(count(Some(16), "thunder") > count(Some(6), "thunder") * 3 / 2, "thunder: afternoon over morning");
        assert!(count(Some(14), "fog") > 0 && count(None, "fog") > 0, "never impossible");
    }

    #[test]
    fn hours_left_counts_down() {
        let mut h = Hours::default();
        h.due(1, 4, false);
        assert_eq!(h.left(4), 4);
        h.due(2, 4, false);
        assert_eq!(h.left(4), 3);
        assert_eq!(h.left(1), 1);
    }

    #[test]
    fn hours_count_changes_of_the_clock() {
        let mut h = Hours::default();
        assert!(h.due(22, 2, true), "first hour seen, with change at start");
        assert!(!h.due(22, 2, true));
        assert!(!h.due(23, 2, true));
        assert!(h.due(0, 2, true), "across midnight");
        assert!(!Hours::default().due(5, 1, false));
    }

    #[test]
    fn joaat_matches_a_known_hash() {
        assert_eq!(joaat("adder"), 0xB779_A091);
    }

    #[test]
    fn wind_grows_with_roughness_and_warning_is_for_rough_weather_ahead() {
        for rough in 0..9 {
            assert!(wind(rough, 999) < wind(rough + 1, 999) && wind(rough, 0) < wind(rough + 1, 0));
            assert!(rough > 5 || wind(rough, 999) < wind(rough + 4, 0), "much rougher is always windier");
        }
        assert!((1.0..2.3).contains(&wind(0, 500)) && (11.0..15.2).contains(&wind(9, 500)));
        assert!(warns(8, 3, 1) && warns(7, 6, 0));
        assert!(!warns(6, 0, 1), "not rough enough");
        assert!(!warns(8, 9, 1), "already worse");
        assert!(!warns(8, 3, 2), "too far off");
    }
}
