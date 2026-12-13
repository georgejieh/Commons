//! Checks each seat's bonus per play kind: how a decision reads the tables, that the recorded
//! rollouts with bonuses are not the rollouts without them, and that the replay of the round
//! so far plays by the replay table.

use std::fs;

use search::decision::{Decision, TYPE_BIAS_LENGTH, TypeBias};
use search::fixtures::{self, RecordedDecision};
use search::infer::{self, Inference, PastPlay};
use search::pattern::KIND_COUNT;
use search::ranks::Counts;
use search::rollout::Rollout;
use search::table::SEATS;

/// Inference that counts any decision the policy would not have made as impossible.
const STRICT: Inference = Inference {
    oversample: 2,
    doubt: 0.0,
    partial: 0.0,
    pool: 0,
    cutoff: 0.0,
};
const NO_BIAS: TypeBias = [[0.0; KIND_COUNT]; SEATS];

fn recorded() -> Vec<RecordedDecision> {
    let folder = fixtures::folder();
    let files = fixtures::decision_files(&folder);
    assert!(
        !files.is_empty(),
        "no fixtures in {}: run tools/search_fixtures.gd first",
        folder.display()
    );
    files
        .iter()
        .flat_map(|file| fixtures::read_decisions(file).unwrap_or_else(|fault| panic!("{fault}")))
        .collect()
}

// The recorded decisions whose seats carry a bonus.
fn with_habits() -> Vec<RecordedDecision> {
    let found: Vec<RecordedDecision> = recorded()
        .into_iter()
        .filter(|recorded| recorded.decision.type_bias != NO_BIAS)
        .collect();
    assert!(
        !found.is_empty(),
        "no recorded decision with bonuses: run tools/search_fixtures.gd with the habits variant"
    );
    found
}

// The moves of `recorded`'s roll `index` played again by the decision as given.
fn moves_of(decision: &Decision, recorded: &RecordedDecision, index: usize) -> Vec<String> {
    let roll = &recorded.rolls[index];
    let candidate = &decision.candidates[roll.candidate];
    let mut played = vec![fixtures::move_token(candidate)];
    let mut rollout = Rollout::new(decision, &recorded.samples[roll.sample]);
    rollout.step(candidate);
    rollout.play_out_with(decision.weights.step_limit, |play| {
        played.push(fixtures::move_token(play));
    });
    played
}

/// The replay test compares the recorded rollouts move by move; this shows the bonuses in
/// them change play, so that comparison is not the one without bonuses.
#[test]
fn rollouts_with_bonuses_differ_from_rollouts_without() {
    let mut rollouts = 0;
    let mut differ = 0;
    for recorded in with_habits() {
        let plain = Decision {
            type_bias: NO_BIAS,
            replay_type_bias: NO_BIAS,
            ..recorded.decision.clone()
        };
        for index in 0..recorded.rolls.len() {
            rollouts += 1;
            if moves_of(&plain, &recorded, index) != recorded.rolls[index].moves {
                differ += 1;
            }
        }
    }
    eprintln!("{differ} of {rollouts} rollouts with bonuses differ from the plain rollouts");
    assert!(differ > 0, "no rollout changes with its seats' bonuses");
}

// Reads the first recorded decision's input lines as `Decision::decode` takes them.
fn first_input() -> (Vec<i64>, Vec<f64>, Vec<i64>) {
    let file = fixtures::decision_files(&fixtures::folder())
        .into_iter()
        .next()
        .expect("a fixture file");
    let text = fs::read_to_string(&file).expect("a readable fixture");
    let line = |word: &str| {
        text.lines()
            .find_map(|line| line.strip_prefix(word))
            .expect("an input line")
            .split(' ')
            .map(str::to_string)
            .collect::<Vec<String>>()
    };
    let integers = |words: Vec<String>| words.iter().map(|word| word.parse().unwrap()).collect();
    let floats = line("weights ")
        .iter()
        .map(|word| {
            let bits = u64::from_str_radix(word, 16).expect("hex bytes");
            f64::from_le_bytes(bits.to_be_bytes())
        })
        .collect();
    (
        integers(line("rules ")),
        floats,
        integers(line("position ")),
    )
}

#[test]
fn a_decision_reads_no_table_one_table_or_two() {
    let (rules, weights, position) = first_input();
    let base = &weights[..search::weights::ENCODED_LENGTH];
    let table = |offset: f64| -> Vec<f64> {
        (0..TYPE_BIAS_LENGTH)
            .map(|index| offset + index as f64 / 8.0)
            .collect()
    };
    let decode = |tables: &[Vec<f64>]| {
        let mut values = base.to_vec();
        tables.iter().for_each(|table| values.extend(table));
        Decision::decode(&rules, &values, &position)
    };
    let none = decode(&[]).expect("weights alone");
    assert_eq!((none.type_bias, none.replay_type_bias), (NO_BIAS, NO_BIAS));
    let one = decode(&[table(0.0)]).expect("one table");
    assert_eq!(one.type_bias, one.replay_type_bias);
    assert_eq!(one.type_bias[1][2], (KIND_COUNT + 2) as f64 / 8.0);
    let two = decode(&[table(0.0), table(-1.0)]).expect("two tables");
    assert_eq!(two.type_bias, one.type_bias);
    assert_eq!(two.replay_type_bias[0][0], -1.0);
    assert!(decode(&[table(0.0)[1..].to_vec()]).is_none());
    assert!(decode(&[table(0.0), table(0.0), table(0.0)]).is_none());
}

/// A recorded rollout from a lead is a round the rollout policy played with the bonuses, so
/// a replay by the same table explains every decision and a replay without them does not.
#[test]
fn the_replay_plays_by_the_replay_table() {
    let (mut explained, mut unexplained) = (0, 0);
    for recorded in with_habits() {
        let biased = &recorded.decision;
        if biased.current.is_some() {
            continue;
        }
        let plain = Decision {
            replay_type_bias: NO_BIAS,
            ..biased.clone()
        };
        for roll in &recorded.rolls {
            let history: Vec<PastPlay> = roll
                .moves
                .iter()
                .enumerate()
                .map(|(index, token)| PastPlay {
                    seat: (biased.seat + index) % SEATS,
                    play: fixtures::read_move(token).expect("a move token"),
                })
                .collect();
            let world = world_now(recorded.samples[roll.sample], &history);
            let mut by_table = Rollout::for_replay(biased, &world);
            let weight = infer::weigh(&mut by_table, &world, &history, biased.seat, &STRICT);
            assert_eq!(weight, 1.0, "{}: roll {:?}", recorded.header, roll.moves);
            explained += 1;
            let mut without = Rollout::for_replay(&plain, &world);
            if infer::weigh(&mut without, &world, &history, biased.seat, &STRICT) < 1.0 {
                unexplained += 1;
            }
        }
    }
    eprintln!("{explained} rollouts replayed; {unexplained} not explained without bonuses");
    assert!(
        explained > 0,
        "no recorded rollout with bonuses starts from a lead"
    );
    assert!(unexplained > 0, "the replay ignores its table");
}

// The hands left once every past play is taken from the hands dealt.
fn world_now(mut hands: [Counts; SEATS], history: &[PastPlay]) -> [Counts; SEATS] {
    for past in history {
        for (count, &spent) in hands[past.seat].iter_mut().zip(&past.play.spent_counts()) {
            *count -= spent;
        }
    }
    hands
}
