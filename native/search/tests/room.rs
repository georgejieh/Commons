//! Checks the room test: it finds an answer without a bomb exactly when lean move generation
//! lists one, on hands part way through recorded rounds; it gives the landlord nothing; and
//! on hand-built deals it tells a play the landlord cannot answer and the partner can from
//! one the landlord can answer.

use search::fixtures;
use search::midround;
use search::move_generator;
use search::pattern::{Kind, Pattern};
use search::rank::{self, Halving};
use search::ranks::{self, Counts};
use search::room::{self, Room};
use search::table::SEATS;
use search::wild_supply;

const THREE: usize = 0;
const NINE: usize = 6;
const TEN: usize = 7;
const KING: usize = 10;
const ACE: usize = 11;

// True when lean move generation lists a play other than a bomb or the rocket that beats
// `play` for seat `seat` of `decision` holding `counts`.
fn generation_answers(
    decision: &search::decision::Decision,
    seat: usize,
    counts: &Counts,
    play: &Pattern,
    legal: &mut Vec<Pattern>,
) -> bool {
    let table = decision.table.seat(seat, decision.table.bombed);
    let rules = &decision.rules[table.rules];
    move_generator::generate(
        counts,
        ranks::mask_of(counts),
        Some(play),
        rules,
        &table.standing,
        true,
        legal,
    );
    legal
        .iter()
        .any(|answer| !answer.is_bomb() && wild_supply::is_lean(answer))
}

#[test]
fn the_room_test_answers_as_lean_move_generation() {
    let mut legal = Vec::new();
    let (mut compared, mut wild_compared, mut wild_differ) = (0, 0, 0);
    for file in fixtures::decision_files(&fixtures::folder()) {
        let decisions = fixtures::read_decisions(&file).unwrap_or_else(|fault| panic!("{fault}"));
        for recorded in decisions
            .iter()
            .filter(|found| found.decision.current.is_none())
        {
            for (index, roll) in recorded.rolls.iter().enumerate().step_by(11) {
                for cut in [3, 7, 11, 15, 19, 23] {
                    let Some(found) = midround::after(recorded, roll, cut, index as i64) else {
                        continue;
                    };
                    let decision = &found.decision;
                    let plays = decision.candidates.iter().chain(decision.current.iter());
                    for play in plays.filter(|play| play.kind != Kind::Pass && !play.is_bomb()) {
                        for other in (0..SEATS).filter(|&other| other != decision.seat) {
                            let table = decision.table.seat(other, decision.table.bombed);
                            let rules = &decision.rules[table.rules];
                            let hand = &found.truth[other];
                            let tested =
                                room::beats_without_bomb(hand, play, rules, &table.standing);
                            let listed =
                                generation_answers(decision, other, hand, play, &mut legal);
                            if rules.wild_ranks.is_empty() {
                                assert_eq!(
                                    tested, listed,
                                    "{}: {play:?} {hand:?}",
                                    recorded.header
                                );
                                compared += 1;
                            } else {
                                wild_compared += 1;
                                wild_differ += usize::from(tested != listed);
                            }
                        }
                    }
                }
            }
        }
    }
    eprintln!(
        "{compared} plain tests agree; with wild ranks {wild_differ} of {wild_compared} differ"
    );
    assert!(compared > 1000);
    assert!(
        wild_differ * 100 <= wild_compared,
        "{wild_differ} of {wild_compared} differ"
    );
}

// Seat 1 leads or follows as a peasant; the landlord is seat 0 and the partner seat 2.
fn peasant_decision(current: Option<Pattern>, owner: i32) -> search::decision::Decision {
    let recorded = fixtures::decision_files(&fixtures::folder())
        .iter()
        .find_map(|file| fixtures::read_decisions(file).ok()?.into_iter().next())
        .expect("a recorded decision");
    let mut decision = recorded.decision;
    decision.landlord = 0;
    decision.seat = 1;
    decision.current = current;
    decision.owner = owner;
    decision.passes = 0;
    decision.table.bombed = false;
    decision
}

// A single keyed on the landlord's scale, which every seat of a recorded table shares.
fn single(rank: usize) -> Pattern {
    let decision = peasant_decision(None, -1);
    let standing = decision.table.seat(0, false).standing;
    Pattern::new(
        Kind::Single,
        rank as i32,
        1,
        1,
        [0; ranks::COUNT],
        i32::from(standing[rank]),
    )
}

fn counts(cards: &[usize]) -> Counts {
    let mut found = [0; ranks::COUNT];
    for &rank in cards {
        found[rank] += 1;
    }
    found
}

#[test]
fn a_ten_above_the_landlord_and_below_the_partner_has_room() {
    let decision = peasant_decision(None, -1);
    let hands = [counts(&[THREE, NINE]), counts(&[TEN, TEN]), counts(&[KING])];
    let ten = room::of(&decision, &hands, &single(TEN));
    assert_eq!(
        ten,
        Room {
            landlord_above: false,
            partner_above: true
        }
    );
    assert!(ten.has_room());
    let three = room::of(&decision, &hands, &single(THREE));
    assert!(three.landlord_above && !three.has_room());
    let landlords_own = search::decision::Decision {
        seat: 0,
        ..decision.clone()
    };
    assert_eq!(
        room::of(&landlords_own, &hands, &single(TEN)),
        Room::default()
    );
}

#[test]
fn a_pass_on_the_partners_play_has_room_when_the_landlord_cannot_answer() {
    let pass = Pattern::pass();
    let on_partner = peasant_decision(Some(single(ACE)), 2);
    let hands = [counts(&[KING, NINE]), counts(&[TEN]), counts(&[THREE])];
    assert!(room::of(&on_partner, &hands, &pass).has_room());
    let on_landlord = peasant_decision(Some(single(NINE)), 0);
    let landlord_owns = room::of(&on_landlord, &hands, &pass);
    assert!(landlord_owns.landlord_above && !landlord_owns.has_room());
}

#[test]
fn a_ranking_counts_room_only_for_a_peasant() {
    let halving = Halving {
        budget: 200,
        first: 4,
        keep: 2,
        protect: Some(0),
    };
    let mut peasants = 0;
    for file in fixtures::decision_files(&fixtures::folder()).iter().take(3) {
        let decisions = fixtures::read_decisions(file).unwrap_or_else(|fault| panic!("{fault}"));
        for recorded in decisions.iter().take(20) {
            let Some(deal) = recorded.deal.as_ref() else {
                continue;
            };
            let decision = &recorded.decision;
            let tallies = rank::rank(decision, deal, &halving).expect("a ranking");
            for tally in &tallies {
                assert!(tally.room <= tally.partner_above && tally.partner_above <= tally.deals);
                if decision.seat == decision.landlord {
                    assert_eq!(
                        (tally.room, tally.landlord_above, tally.partner_above),
                        (0, 0, 0)
                    );
                }
            }
            peasants += usize::from(decision.seat != decision.landlord);
        }
    }
    assert!(peasants > 0);
}
