//! Reads the rollout fixtures `tools/search_fixtures.gd` writes: per searched decision, the
//! encoded input, what its unseen cards are dealt from, the hands GDScript dealt and, per
//! rollout, the GDScript rollout's result, winner and moves.

use std::fs;
use std::path::{Path, PathBuf};

use crate::deal::Deal;
use crate::decision::{self, Decision};
use crate::pattern::{KEY_CHAIN_SHIFT, KEY_COUNT_SHIFT, KEY_TYPE_SHIFT, Kind, Pattern};
use crate::ranks::{self, Counts};
use crate::table::SEATS;

/// The file of random floats among the fixtures.
pub const RANDOM_FILE: &str = "random.txt";
/// The variants the tool records, one decision file each, named after the variant; other
/// files in the folder are not read.
pub const VARIANTS: [&str; 8] = [
    "plain",
    "wild1",
    "wild2",
    "big_bombs",
    "deck",
    "seats",
    "household",
    "rules",
];

/// One rollout as the GDScript rollout played it.
#[derive(Clone, Debug)]
pub struct RecordedRoll {
    /// The sample the rollout was dealt.
    pub sample: usize,
    /// The candidate it started with.
    pub candidate: usize,
    /// 1 when the searching seat's side won.
    pub result: u8,
    /// The seat that went out, or -1.
    pub winner: i32,
    /// Every move, the candidate first, as `move_token` writes them.
    pub moves: Vec<String>,
}

/// One searched decision and its recorded rollouts.
#[derive(Clone, Debug)]
pub struct RecordedDecision {
    /// The fixture's header line for the decision.
    pub header: String,
    /// The decision's input.
    pub decision: Decision,
    /// What the decision's unseen cards are dealt from.
    pub deal: Option<Deal>,
    /// The sampled deals.
    pub samples: Vec<[Counts; SEATS]>,
    /// The rollouts, sample by sample, candidate by candidate.
    pub rolls: Vec<RecordedRoll>,
}

/// Returns the fixture folder: `SEARCH_FIXTURES` when set, else `tests/fixtures` in this
/// crate.
pub fn folder() -> PathBuf {
    std::env::var_os("SEARCH_FIXTURES").map_or_else(
        || {
            Path::new(env!("CARGO_MANIFEST_DIR"))
                .join("tests")
                .join("fixtures")
        },
        PathBuf::from,
    )
}

/// Returns the decision fixture files of `VARIANTS` found in `folder`, sorted by name.
pub fn decision_files(folder: &Path) -> Vec<PathBuf> {
    let mut files: Vec<PathBuf> = VARIANTS
        .iter()
        .map(|variant| folder.join(format!("{variant}.txt")))
        .filter(|path| path.is_file())
        .collect();
    files.sort();
    files
}

/// Reads one fixture file. Returns an error naming the line that does not parse.
pub fn read_decisions(path: &Path) -> Result<Vec<RecordedDecision>, String> {
    let text = fs::read_to_string(path).map_err(|error| format!("{}: {error}", path.display()))?;
    let mut decisions = Vec::new();
    let mut header = String::new();
    let mut rules: Vec<i64> = Vec::new();
    let mut weights: Vec<f64> = Vec::new();
    for (number, line) in text.lines().enumerate() {
        let fault = || format!("{}:{}: cannot read this line", path.display(), number + 1);
        let (word, rest) = line.split_once(' ').unwrap_or((line, ""));
        match word {
            "decision" => header = line.to_string(),
            "rules" => rules = integers(rest).ok_or_else(fault)?,
            "weights" => weights = float_bits(rest).ok_or_else(fault)?,
            "position" => {
                let position = integers(rest).ok_or_else(fault)?;
                let decision = Decision::decode(&rules, &weights, &position).ok_or_else(fault)?;
                decisions.push(RecordedDecision {
                    header: header.clone(),
                    decision,
                    deal: None,
                    samples: Vec::new(),
                    rolls: Vec::new(),
                });
            }
            "deal" => {
                let values = integers(rest).ok_or_else(fault)?;
                let current = decisions.last_mut().ok_or_else(fault)?;
                let (seat, landlord) = (current.decision.seat, current.decision.landlord);
                current.deal = Some(Deal::decode(&values, seat, landlord).ok_or_else(fault)?);
            }
            "hands" => {
                let bytes = hex_bytes(rest).ok_or_else(fault)?;
                let current = decisions.last_mut().ok_or_else(fault)?;
                current.samples = decision::decode_hands(&bytes).ok_or_else(fault)?;
            }
            "roll" => {
                let roll = read_roll(rest).ok_or_else(fault)?;
                decisions.last_mut().ok_or_else(fault)?.rolls.push(roll);
            }
            _ if line.is_empty() || line.starts_with('#') => {}
            _ => return Err(fault()),
        }
    }
    Ok(decisions)
}

/// Reads the random fixture: each seed with the bits of the float the engine rolls for it.
pub fn read_random(path: &Path) -> Result<Vec<(i64, u64)>, String> {
    let text = fs::read_to_string(path).map_err(|error| format!("{}: {error}", path.display()))?;
    let mut floats = Vec::new();
    for (number, line) in text.lines().enumerate() {
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        let words: Vec<&str> = line.split(' ').collect();
        let parsed = match words.as_slice() {
            ["float", seed, bits] => seed
                .parse()
                .ok()
                .zip(float_bits(bits).map(|bits| bits[0].to_bits())),
            _ => None,
        };
        floats
            .push(parsed.ok_or_else(|| format!("{}:{}: cannot read", path.display(), number + 1))?);
    }
    Ok(floats)
}

/// Returns a play as `tools/search_fixtures.gd` writes it: "p" for a pass, else the key in
/// hex and the main rank, then "k" and the kickers' count key, "s" and the spent count key,
/// and "w" when the main rank is wild, each only when it applies.
pub fn move_token(play: &Pattern) -> String {
    if play.kind == Kind::Pass {
        return "p".to_string();
    }
    let mut token = format!("{:x}.{}", play.key, play.main_rank);
    let kickers = ranks::count_key(&play.kickers);
    if kickers != 0 {
        token.push_str(&format!("k{kickers:x}"));
    }
    if let Some(spent) = play.spent {
        token.push_str(&format!("s{:x}", ranks::count_key(&spent)));
    }
    if play.main_wild {
        token.push('w');
    }
    token
}

/// Reads a play written by `move_token`. Returns `None` for a token it cannot read.
pub fn read_move(token: &str) -> Option<Pattern> {
    if token == "p" {
        return Some(Pattern::pass());
    }
    let main_wild = token.ends_with('w');
    let token = token.trim_end_matches('w');
    let (token, spent) = match token.split_once('s') {
        Some((head, spent)) => (head, Some(u64::from_str_radix(spent, 16).ok()?)),
        None => (token, None),
    };
    let (token, kickers) = match token.split_once('k') {
        Some((head, kickers)) => (head, u64::from_str_radix(kickers, 16).ok()?),
        None => (token, 0),
    };
    let (key, main_rank) = token.split_once('.')?;
    let key = i64::from_str_radix(key, 16).ok()?;
    let field = |shift: u32| i32::try_from((key >> shift) & 0xFF).ok();
    let mut play = Pattern::new(
        Kind::from_index(key >> KEY_TYPE_SHIFT)?,
        main_rank.parse().ok()?,
        field(KEY_CHAIN_SHIFT)?,
        field(KEY_COUNT_SHIFT)?,
        ranks::counts_of_key(kickers),
        field(0)?,
    );
    play.key = key;
    play.spent = spent.map(ranks::counts_of_key);
    play.main_wild = main_wild;
    Some(play)
}

fn read_roll(text: &str) -> Option<RecordedRoll> {
    let mut words = text.split(' ');
    let mut number = || words.next()?.parse::<i64>().ok();
    let sample = usize::try_from(number()?).ok()?;
    let candidate = usize::try_from(number()?).ok()?;
    let result = u8::try_from(number()?).ok()?;
    let winner = i32::try_from(number()?).ok()?;
    let moves = words.map(str::to_string).collect();
    Some(RecordedRoll {
        sample,
        candidate,
        result,
        winner,
        moves,
    })
}

fn integers(text: &str) -> Option<Vec<i64>> {
    text.split(' ').map(|word| word.parse().ok()).collect()
}

// Each float is written as its eight bytes, little-endian, in hex.
fn float_bits(text: &str) -> Option<Vec<f64>> {
    text.split(' ')
        .map(|word| {
            let bytes: [u8; 8] = hex_bytes(word)?.try_into().ok()?;
            Some(f64::from_le_bytes(bytes))
        })
        .collect()
}

fn hex_bytes(text: &str) -> Option<Vec<u8>> {
    if !text.len().is_multiple_of(2) {
        return None;
    }
    (0..text.len())
        .step_by(2)
        .map(|index| u8::from_str_radix(text.get(index..index + 2)?, 16).ok())
        .collect()
}
