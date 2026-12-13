//! Checks dealing by inference: the replay of a round against the moves GDScript recorded,
//! the weight of a world against a hand-built history, the resampling, and that a ranking on
//! inferred deals plays as many deals as a ranking on uniform ones.

use search::deal::{self, Deal};
use search::decision::Decision;
use search::fixtures::{self, RecordedDecision};
use search::infer::{self, Inference, PastPlay};
use search::pattern::{Kind, Pattern};
use search::random::Pcg32;
use search::rank::{self, Halving};
use search::ranks::{self, Counts};
use search::rollout::Rollout;
use search::table::SEATS;

const THREE: usize = 0;
const FOUR: usize = 1;
const FIVE: usize = 2;
const EIGHT: usize = 5;
const NINE: usize = 6;
const KING: usize = 10;
const ACE: usize = 11;
/// Inference that counts any decision the policy would not have made as impossible.
const STRICT: Inference = Inference {
    oversample: 2,
    doubt: 0.0,
    partial: 0.0,
    pool: 0,
    cutoff: 0.0,
};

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

fn counts(cards: &[usize]) -> Counts {
    let mut found = [0; ranks::COUNT];
    for &rank in cards {
        found[rank] += 1;
    }
    found
}

fn minus(hand: &mut Counts, spent: &Counts) {
    for (count, &taken) in hand.iter_mut().zip(spent) {
        *count -= taken;
    }
}

/// A recorded rollout from a lead is a round played by the rollout policy from that lead,
/// so replaying it with the hands it was dealt must agree at every decision of the other
/// seats.
#[test]
fn the_replay_agrees_with_every_recorded_rollout_from_a_lead() {
    let mut replayed = 0;
    for recorded in recorded() {
        let decision = &recorded.decision;
        if decision.current.is_some() {
            continue;
        }
        let mut rollout = Rollout::new(decision, &recorded.samples[0]);
        for roll in &recorded.rolls {
            let history: Vec<PastPlay> = roll
                .moves
                .iter()
                .enumerate()
                .map(|(index, token)| PastPlay {
                    seat: (decision.seat + index) % SEATS,
                    play: fixtures::read_move(token).expect("a move token"),
                })
                .collect();
            let mut world = recorded.samples[roll.sample];
            for past in &history {
                minus(&mut world[past.seat], &past.play.spent_counts());
            }
            let weight = infer::weigh(&mut rollout, &world, &history, decision.seat, &STRICT);
            assert_eq!(weight, 1.0, "{}: roll {:?}", recorded.header, roll.moves);
            replayed += 1;
        }
    }
    assert!(replayed > 0, "no recorded rollout starts from a lead");
    eprintln!("{replayed} recorded rollouts replayed");
}

// The landlord at seat 0 led a single 3 and both peasants passed; seat 0 leads again.
fn passed_on_a_three() -> (Decision, Vec<PastPlay>) {
    let first = recorded().into_iter().next().expect("a recorded decision");
    let mut decision = first.decision;
    let standing = decision.table.seat(0, false).standing;
    let single = |rank: usize| {
        Pattern::new(
            Kind::Single,
            rank as i32,
            1,
            1,
            [0; ranks::COUNT],
            i32::from(standing[rank]),
        )
    };
    decision.landlord = 0;
    decision.seat = 0;
    decision.current = None;
    decision.owner = -1;
    decision.passes = 0;
    decision.table.bombed = false;
    decision.candidates = [FIVE, EIGHT, KING, ACE].map(single).to_vec();
    let history = vec![
        PastPlay {
            seat: 0,
            play: single(THREE),
        },
        PastPlay {
            seat: 1,
            play: Pattern::pass(),
        },
        PastPlay {
            seat: 2,
            play: Pattern::pass(),
        },
    ];
    (decision, history)
}

#[test]
fn a_seat_that_passed_on_a_cheap_single_is_unlikely_to_hold_one() {
    let (decision, history) = passed_on_a_three();
    let landlord = counts(&[FIVE, FIVE, EIGHT, KING, ACE]);
    let holds_a_four = [landlord, counts(&[FOUR, NINE]), counts(&[THREE])];
    let holds_threes = [landlord, counts(&[THREE, THREE]), counts(&[THREE])];
    let mut rollout = Rollout::new(&decision, &holds_threes);
    let inference = Inference {
        oversample: 4,
        doubt: 0.25,
        partial: 0.25,
        ..Inference::OFF
    };
    let with_four = infer::weigh(&mut rollout, &holds_a_four, &history, 0, &inference);
    let with_threes = infer::weigh(&mut rollout, &holds_threes, &history, 0, &inference);
    assert!(
        with_four < with_threes,
        "a four weighs {with_four}, two threes {with_threes}"
    );
    let off = Inference::OFF;
    assert_eq!(
        infer::weigh(&mut rollout, &holds_a_four, &history, 0, &off),
        1.0
    );
}

#[test]
fn with_no_doubt_the_deals_are_the_uniform_deals() {
    let (decision, history) = passed_on_a_three();
    let deal = hand_built_deal();
    let wanted = 24;
    let inference = Inference {
        oversample: 4,
        ..Inference::OFF
    };
    let uniform: Option<Vec<[Counts; SEATS]>> =
        (0..wanted).map(|sample| deal.deal(sample)).collect();
    let dealt = infer::worlds(&decision, &deal, &history, &inference, wanted);
    assert_eq!(dealt.map(|drawn| drawn.worlds), uniform);
    let inferred = Inference {
        doubt: 0.25,
        ..inference
    };
    let drawn = infer::worlds(&decision, &deal, &history, &inferred, wanted).map(|d| d.worlds);
    assert_eq!(drawn.as_ref().map(Vec::len), Some(wanted));
    assert_ne!(drawn, uniform);
}

// Seat 0's deal after the history above: it holds 5 5 8 K A and the peasants hold two cards
// each from 3 3 4 9.
fn hand_built_deal() -> Deal {
    let mut values: Vec<i64> = vec![7, 3, 5, 2, 2, 0, 0, 0];
    let blocks = [
        counts(&[FIVE, FIVE, EIGHT, KING, ACE]),
        counts(&[THREE, THREE, FOUR, NINE]),
        [0; ranks::COUNT],
        counts(&[THREE]),
        [0; ranks::COUNT],
        [0; ranks::COUNT],
        [0; ranks::COUNT],
    ];
    for block in blocks {
        values.extend(block.iter().map(|&count| i64::from(count)));
    }
    assert_eq!(values.len(), deal::ENCODED_LENGTH);
    Deal::decode(&values, 0, 0).expect("a deal")
}

#[test]
fn resampling_follows_the_weights_and_repeats() {
    let weights = [0.0, 1.0, 0.0, 3.0, 0.0];
    let draw = |seed: u64| infer::resample(&weights, 8, &mut Pcg32::seeded(seed));
    let picked = draw(11);
    assert_eq!(picked, draw(11));
    assert_eq!(picked.iter().filter(|&&index| index == 1).count(), 2);
    assert_eq!(picked.iter().filter(|&&index| index == 3).count(), 6);
    assert!(picked.is_sorted());
    for seed in 0..50 {
        let uneven = infer::resample(&[0.5, 0.2, 0.3], 10, &mut Pcg32::seeded(seed));
        let taken = |index: usize| uneven.iter().filter(|&&found| found == index).count();
        assert_eq!((taken(0), taken(1), taken(2)), (5, 2, 3), "seed {seed}");
    }
    let even = infer::resample(&[0.0, 0.0, 0.0, 0.0], 4, &mut Pcg32::seeded(3));
    assert_eq!(even, vec![0, 1, 2, 3]);
}

#[test]
fn a_ranking_plays_as_many_deals_as_it_needs() {
    let halving = Halving {
        budget: 1000,
        first: 4,
        keep: 2,
        protect: Some(0),
    };
    let mut ranked = 0;
    for recorded in recorded() {
        let Some(deal) = recorded.deal.as_ref() else {
            continue;
        };
        let tallies = rank::rank(&recorded.decision, deal, &halving).expect("a ranking");
        if tallies[0].deals == 0 {
            continue;
        }
        let needed = rank::deals_needed(recorded.decision.candidates.len(), &halving);
        assert_eq!(tallies[0].deals as usize, needed, "{}", recorded.header);
        ranked += 1;
    }
    assert!(ranked > 0);
    let (decision, history) = passed_on_a_three();
    let inference = Inference {
        oversample: 4,
        doubt: 0.25,
        partial: 0.25,
        ..Inference::OFF
    };
    let deal = hand_built_deal();
    let ranking =
        rank::rank_inferred(&decision, &deal, &history, &inference, &halving).expect("a ranking");
    let needed = rank::deals_needed(decision.candidates.len(), &halving);
    assert_eq!(ranking.tallies[0].deals as usize, needed);
    let drawn = infer::worlds(&decision, &deal, &history, &inference, needed);
    assert_eq!(Some(ranking.worlds), drawn.map(|drawn| drawn.worlds));
    let uniform = rank::rank_inferred(&decision, &deal, &history, &Inference::OFF, &halving)
        .expect("a ranking");
    assert_eq!(
        Some(uniform.tallies),
        rank::rank(&decision, &deal, &halving)
    );
}
