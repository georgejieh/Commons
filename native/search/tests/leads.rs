//! Checks each seat's lead liking: a seat leads the weakest group of the kind it likes best,
//! the rules before the weakest-group rule still decide first, a liking at zero or below
//! changes no rollout, the replay plays by its own table, and four tables are read.

use std::fs;

use search::decision::{Decision, LeadLiking, TYPE_BIAS_LENGTH};
use search::fixtures::{self, RecordedDecision};
use search::pattern::{KIND_COUNT, Kind, Pattern};
use search::ranks::{self, Counts};
use search::rollout::Rollout;
use search::table::SEATS;

const NO_LIKING: LeadLiking = [[0.0; KIND_COUNT]; SEATS];
const THREE: usize = 0;
const FOUR: usize = 1;
const FIVE: usize = 2;
const SIX: usize = 3;
const SEVEN: usize = 4;
const QUEEN: usize = 9;
const KING: usize = 10;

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

// A recorded lead under one table with no wild ranks and no habits, seated as asked.
fn lead_position(seat: usize, landlord: usize) -> Decision {
    let template = recorded()
        .into_iter()
        .map(|recorded| recorded.decision)
        .find(|decision| {
            decision.current.is_none()
                && decision.table.seats.len() == 1
                && decision.rules[0].wild_ranks.is_empty()
                && decision.type_bias == NO_LIKING
        })
        .expect("a recorded lead with no wild ranks");
    Decision {
        seat,
        landlord,
        ..template
    }
}

fn hand(cards: &[(usize, u8)]) -> Counts {
    let mut counts = [0; ranks::COUNT];
    for &(rank, count) in cards {
        counts[rank] = count;
    }
    counts
}

// Ten cards for a seat that is neither out nor close to it.
fn other_hand() -> Counts {
    hand(&[(FOUR, 2), (6, 2), (7, 2), (8, 2), (11, 2)])
}

fn liking(seat: usize, liked: &[(Kind, f64)]) -> LeadLiking {
    let mut table = NO_LIKING;
    for &(kind, value) in liked {
        table[seat][kind as usize] = value;
    }
    table
}

fn lead_with(decision: &Decision, liked: LeadLiking, hands: &[Counts; SEATS]) -> Pattern {
    let decision = Decision {
        lead_liking: liked,
        ..decision.clone()
    };
    search::policy_play(&decision, hands)
}

fn is(play: &Pattern, kind: Kind, rank: usize) -> bool {
    play.kind == kind && play.main_rank == rank as i32
}

/// The landlord holds a 3, a 5, two queens and two kings: Medium leads the 3, the group with
/// the most low cards and then the lowest.
#[test]
fn a_seat_leads_the_weakest_group_of_the_kind_it_likes_best() {
    let decision = lead_position(0, 0);
    let own = hand(&[(THREE, 1), (FIVE, 1), (QUEEN, 2), (KING, 2)]);
    let hands = [own, other_hand(), other_hand()];
    let plain = lead_with(&decision, NO_LIKING, &hands);
    assert!(is(&plain, Kind::Single, THREE), "{plain:?}");
    let pairs = lead_with(&decision, liking(0, &[(Kind::Pair, 1.0)]), &hands);
    assert!(is(&pairs, Kind::Pair, QUEEN), "{pairs:?}");
    let singles_first = liking(0, &[(Kind::Pair, 1.0), (Kind::Single, 2.0)]);
    let best_liked = lead_with(&decision, singles_first, &hands);
    assert!(is(&best_liked, Kind::Single, THREE), "{best_liked:?}");
    let not_held = lead_with(&decision, liking(0, &[(Kind::Straight, 1.0)]), &hands);
    assert_eq!(not_held, plain);
    let other_seat = lead_with(&decision, liking(1, &[(Kind::Pair, 1.0)]), &hands);
    assert_eq!(other_seat, plain);
}

#[test]
fn going_out_a_forced_win_and_feeding_a_teammate_come_first() {
    let every_kind: Vec<(Kind, f64)> = (1..KIND_COUNT as i64)
        .filter_map(Kind::from_index)
        .map(|kind| (kind, 1.0))
        .collect();
    let landlord = lead_position(0, 0);
    let out = [hand(&[(THREE, 3), (FOUR, 1)]), other_hand(), other_hand()];
    let going_out = lead_with(&landlord, liking(0, &every_kind), &out);
    assert_eq!(going_out.card_count, 4, "{going_out:?}");
    let straight = [(THREE, 1), (FOUR, 1), (FIVE, 1), (SIX, 1), (SEVEN, 1)];
    let mut forced = hand(&straight);
    forced[ranks::TWO] = 2;
    let forced_hands = [forced, other_hand(), other_hand()];
    let forced_play = lead_with(
        &landlord,
        liking(0, &[(Kind::Straight, 1.0)]),
        &forced_hands,
    );
    assert!(is(&forced_play, Kind::Pair, ranks::TWO), "{forced_play:?}");
    let peasant = lead_position(1, 0);
    let own = hand(&[(THREE, 1), (FIVE, 1), (QUEEN, 2), (KING, 2)]);
    let pairs = liking(1, &[(Kind::Pair, 1.0)]);
    let feeding = [other_hand(), own, hand(&[(KING, 1)])];
    assert!(is(
        &lead_with(&peasant, pairs, &feeding),
        Kind::Single,
        THREE
    ));
    let not_feeding = [other_hand(), own, other_hand()];
    assert!(is(
        &lead_with(&peasant, pairs, &not_feeding),
        Kind::Pair,
        QUEEN
    ));
}

#[test]
fn the_replay_plays_by_its_own_table() {
    let decision = lead_position(0, 0);
    let own = hand(&[(THREE, 1), (FIVE, 1), (QUEEN, 2), (KING, 2)]);
    let hands = [own, other_hand(), other_hand()];
    let pairs = liking(0, &[(Kind::Pair, 1.0)]);
    let in_rollouts = Decision {
        lead_liking: pairs,
        ..decision.clone()
    };
    assert!(is(
        &Rollout::new(&in_rollouts, &hands).decide(),
        Kind::Pair,
        QUEEN
    ));
    let replayed = Rollout::for_replay(&in_rollouts, &hands).decide();
    assert!(is(&replayed, Kind::Single, THREE));
    let in_replay = Decision {
        replay_lead_liking: pairs,
        ..decision
    };
    assert!(is(
        &Rollout::new(&in_replay, &hands).decide(),
        Kind::Single,
        THREE
    ));
    let replayed = Rollout::for_replay(&in_replay, &hands).decide();
    assert!(is(&replayed, Kind::Pair, QUEEN));
}

/// Every recorded rollout with no habits is played again with every seat's liking at zero or
/// below for every kind, in the rollouts and the replay, and must play the recorded moves.
#[test]
fn a_liking_at_zero_or_below_changes_no_rollout() {
    let mut rollouts = 0;
    for recorded in recorded() {
        if recorded.decision.type_bias != NO_LIKING {
            continue;
        }
        let mut disliked = NO_LIKING;
        for (seat, row) in disliked.iter_mut().enumerate() {
            row.iter_mut().for_each(|value| *value = -(seat as f64));
        }
        let decision = Decision {
            lead_liking: disliked,
            replay_lead_liking: disliked,
            ..recorded.decision.clone()
        };
        for roll in &recorded.rolls {
            let candidate = &decision.candidates[roll.candidate];
            let mut played = vec![fixtures::move_token(candidate)];
            let mut rollout = Rollout::new(&decision, &recorded.samples[roll.sample]);
            rollout.step(candidate);
            rollout.play_out_with(decision.weights.step_limit, |play| {
                played.push(fixtures::move_token(play));
            });
            assert_eq!(played, roll.moves, "{}", recorded.header);
            rollouts += 1;
        }
    }
    eprintln!("{rollouts} recorded rollouts replayed with likings at zero or below");
    assert!(rollouts > 0);
}

/// Each recorded lead of a seat with no habits, decided again with a liking for pairs: every
/// lead that changes is a pair, and some change.
#[test]
fn a_liking_for_pairs_moves_recorded_leads_to_pairs() {
    let (mut leads, mut moved) = (0, 0);
    for recorded in recorded() {
        let decision = &recorded.decision;
        if decision.current.is_some() || decision.type_bias != NO_LIKING {
            continue;
        }
        let pairs = liking(decision.seat, &[(Kind::Pair, 1.0)]);
        for hands in &recorded.samples {
            leads += 1;
            let plain = search::policy_play(decision, hands);
            let liked = lead_with(decision, pairs, hands);
            if liked != plain {
                moved += 1;
                assert_eq!(liked.kind, Kind::Pair, "{}: {liked:?}", recorded.header);
            }
        }
    }
    eprintln!("{moved} of {leads} recorded leads move to a pair");
    assert!(moved > 0, "no recorded lead moves to a pair");
}

#[test]
fn a_decision_reads_four_tables() {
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
    let zeros = vec![0.0; TYPE_BIAS_LENGTH];
    let two = decode(&[table(0.0), table(-1.0)]).expect("two tables");
    assert_eq!(
        (two.lead_liking, two.replay_lead_liking),
        (NO_LIKING, NO_LIKING)
    );
    let with_zeros = decode(&[table(0.0), table(-1.0), zeros.clone(), zeros]);
    assert_eq!(with_zeros.as_ref(), Some(&two));
    let four = decode(&[table(0.0), table(-1.0), table(1.0), table(2.0)]).expect("four tables");
    assert_eq!(
        (four.type_bias, four.replay_type_bias),
        (two.type_bias, two.replay_type_bias)
    );
    assert_eq!(four.lead_liking[1][2], 1.0 + (KIND_COUNT + 2) as f64 / 8.0);
    assert_eq!(four.replay_lead_liking[0][0], 2.0);
    assert!(decode(&[table(0.0), table(0.0), table(0.0), table(0.0), table(0.0)]).is_none());
}

// Reads the first recorded decision's input lines as `Decision::decode` takes them.
fn first_input() -> (Vec<i64>, Vec<f64>, Vec<i64>) {
    let file = fixtures::decision_files(&fixtures::folder())
        .into_iter()
        .next()
        .expect("a fixture file");
    let text = fs::read_to_string(&file).expect("a readable fixture");
    let words = |word: &str| -> Vec<String> {
        text.lines()
            .find_map(|line| line.strip_prefix(word))
            .expect("an input line")
            .split(' ')
            .map(str::to_string)
            .collect()
    };
    let integers = |words: Vec<String>| words.iter().map(|word| word.parse().unwrap()).collect();
    let floats = words("weights ")
        .iter()
        .map(|word| {
            let bits = u64::from_str_radix(word, 16).expect("hex bytes");
            f64::from_le_bytes(bits.to_be_bytes())
        })
        .collect();
    (
        integers(words("rules ")),
        floats,
        integers(words("position ")),
    )
}
