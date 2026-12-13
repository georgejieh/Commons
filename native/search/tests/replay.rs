//! Replays the rollout fixtures written by `tools/search_fixtures.gd` and compares every
//! rollout with the GDScript one, move by move. Run the tool first; with no fixtures the
//! tests fail and say so.

use search::fixtures::{self, RecordedDecision, RecordedRoll};
use search::random::Pcg32;
use search::rollout::Rollout;

/// Most mismatches printed before the rest are only counted.
const SHOWN_MISMATCHES: usize = 20;

#[test]
fn every_rollout_plays_the_recorded_moves() {
    let folder = fixtures::folder();
    let files = fixtures::decision_files(&folder);
    assert!(
        !files.is_empty(),
        "no fixtures in {}: run tools/search_fixtures.gd first",
        folder.display()
    );
    let mut rollouts = 0;
    let mut moves = 0;
    let mut mismatches = 0;
    for file in &files {
        let decisions = fixtures::read_decisions(file).unwrap_or_else(|fault| panic!("{fault}"));
        for recorded in &decisions {
            for roll in &recorded.rolls {
                rollouts += 1;
                moves += roll.moves.len();
                if let Some(fault) = replay(recorded, roll) {
                    mismatches += 1;
                    if mismatches <= SHOWN_MISMATCHES {
                        eprintln!("{}: {}: {fault}", file.display(), recorded.header);
                    }
                }
            }
        }
    }
    eprintln!("{rollouts} rollouts and {moves} moves compared, {mismatches} mismatches");
    assert_eq!(mismatches, 0, "{mismatches} of {rollouts} rollouts differ");
}

/// The memo only caches scores, so a memo that fills early must change no move. The game's
/// cap is far above what one rollout stores; this plays the first decision of each fixture
/// file with a cap the rollouts pass at once.
#[test]
fn a_full_memo_changes_no_move() {
    const SMALL_CAP: usize = 64;
    for file in fixtures::decision_files(&fixtures::folder()) {
        let decisions = fixtures::read_decisions(&file).unwrap_or_else(|fault| panic!("{fault}"));
        let Some(first) = decisions.first() else {
            continue;
        };
        let mut capped = first.clone();
        capped.decision.weights.memo_cap = SMALL_CAP;
        for roll in &capped.rolls {
            if let Some(fault) = replay(&capped, roll) {
                panic!("{}: {}: {fault}", file.display(), capped.header);
            }
        }
    }
}

#[test]
fn roll_many_returns_the_recorded_results() {
    let folder = fixtures::folder();
    for file in fixtures::decision_files(&folder) {
        let decisions = fixtures::read_decisions(&file).unwrap_or_else(|fault| panic!("{fault}"));
        for recorded in &decisions {
            let expected: Vec<u8> = recorded.rolls.iter().map(|roll| roll.result).collect();
            let results = search::roll_many(&recorded.decision, &recorded.samples);
            assert_eq!(results, expected, "{}: {}", file.display(), recorded.header);
        }
    }
}

#[test]
fn the_generator_rolls_the_engines_floats() {
    let path = fixtures::folder().join(fixtures::RANDOM_FILE);
    let floats = fixtures::read_random(&path).unwrap_or_else(|fault| panic!("{fault}"));
    assert!(!floats.is_empty(), "no random floats in {}", path.display());
    for (seed, bits) in floats {
        let rolled = Pcg32::seeded(seed as u64).next_float();
        assert_eq!(
            rolled.to_bits(),
            bits,
            "seed {seed}: rolled {rolled}, the engine {}",
            f64::from_bits(bits)
        );
    }
}

// Returns a description of the first difference, or None when the rollout agrees.
fn replay(recorded: &RecordedDecision, roll: &RecordedRoll) -> Option<String> {
    let decision = &recorded.decision;
    let hands = recorded.samples.get(roll.sample)?;
    let candidate = decision.candidates.get(roll.candidate)?;
    let mut played = vec![fixtures::move_token(candidate)];
    let mut rollout = Rollout::new(decision, hands);
    rollout.step(candidate);
    let winner = rollout.play_out_with(decision.weights.step_limit, |play| {
        played.push(fixtures::move_token(play));
    });
    let place = format!("sample {} candidate {}", roll.sample, roll.candidate);
    for (step, (expected, actual)) in roll.moves.iter().zip(&played).enumerate() {
        if expected != actual {
            return Some(format!(
                "{place} step {step}: GDScript {expected}, Rust {actual}"
            ));
        }
    }
    if roll.moves.len() != played.len() {
        let lengths = (roll.moves.len(), played.len());
        return Some(format!(
            "{place}: GDScript played {} moves, Rust {}",
            lengths.0, lengths.1
        ));
    }
    if winner != roll.winner || search::side_won(decision, winner) != roll.result {
        return Some(format!(
            "{place}: GDScript winner {}, Rust {winner}",
            roll.winner
        ));
    }
    None
}
