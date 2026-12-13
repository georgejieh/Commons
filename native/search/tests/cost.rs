//! Checks what bounds the cost of a ranking on inferred deals: with no pool and no cutoff the
//! ranking is the one every candidate weighed in full and every deal rolled out gives; a
//! pool bounds the candidates replayed and the deals per play; a cutoff no candidate falls
//! below changes nothing, and one that stops a replay leaves its weight above the full one.

use search::fixtures::{self, RecordedDecision};
use search::infer::{self, Inference};
use search::midround::{self, Midround};
use search::rank::{self, Halving, Tally};
use search::rollout::Rollout;

const HALVING: Halving = Halving {
    budget: 1000,
    first: 4,
    keep: 2,
    protect: Some(0),
};
const INFERRED: Inference = Inference {
    oversample: 4,
    doubt: 0.1,
    partial: 0.1,
    pool: 0,
    cutoff: 0.0,
};
/// Moves into a recorded round at which decisions are taken.
const CUTS: [usize; 4] = [5, 10, 15, 20];
/// Decisions each test ranks.
const DECISIONS: usize = 24;

// Decisions part way through recorded rounds, from every fixture file in turn.
fn midrounds() -> Vec<Midround> {
    let folder = fixtures::folder();
    let files = fixtures::decision_files(&folder);
    assert!(
        !files.is_empty(),
        "no fixtures in {}: run tools/search_fixtures.gd first",
        folder.display()
    );
    let recorded: Vec<Vec<RecordedDecision>> = files
        .iter()
        .map(|file| fixtures::read_decisions(file).unwrap_or_else(|fault| panic!("{fault}")))
        .collect();
    let mut found = Vec::new();
    for (index, cut) in CUTS.iter().cycle().take(DECISIONS * 4).enumerate() {
        let decisions = &recorded[index % recorded.len()];
        let Some(decision) = decisions
            .iter()
            .filter(|decision| decision.decision.current.is_none())
            .nth(index / recorded.len())
        else {
            continue;
        };
        let roll = &decision.rolls[index % decision.rolls.len()];
        if let Some(midround) = midround::after(decision, roll, *cut, index as i64) {
            found.push(midround);
        }
        if found.len() == DECISIONS {
            break;
        }
    }
    assert!(
        found.len() >= DECISIONS / 2,
        "too few decisions part way through a round"
    );
    found
}

// The halving `rank` runs, with each play rolled out on every deal it is given.
fn plain_halving(midround: &Midround, worlds: &[[search::ranks::Counts; 3]]) -> Vec<(u32, u32)> {
    let decision = &midround.decision;
    let plays = decision.candidates.len();
    let mut tallies = vec![(0u32, 0u32); plays];
    let keep = HALVING.keep.clamp(1, plays);
    let mut alive: Vec<usize> = (0..plays).collect();
    let (mut spent, mut next, mut batch) = (0, 0, HALVING.first);
    loop {
        let share = HALVING.budget.saturating_sub(spent) / alive.len();
        let mut deals = if alive.len() <= keep {
            share
        } else {
            batch.min(share)
        };
        if next == 0 {
            deals = deals.max(1);
        }
        deals = deals.min(worlds.len() - next);
        if deals == 0 {
            break;
        }
        for hands in &worlds[next..next + deals] {
            for &index in &alive {
                tallies[index].0 += 1;
                tallies[index].1 +=
                    u32::from(search::roll(decision, hands, &decision.candidates[index]));
            }
        }
        spent += deals * alive.len();
        next += deals;
        if alive.len() <= keep {
            break;
        }
        alive.sort_by(|&a, &b| tallies[b].1.cmp(&tallies[a].1));
        alive.truncate(alive.len().div_ceil(2).max(keep));
        if !alive.contains(&0) {
            *alive.last_mut().unwrap() = 0;
        }
        alive.sort_unstable();
        batch *= 2;
    }
    tallies
}

fn deals_and_wins(tallies: &[Tally]) -> Vec<(u32, u32)> {
    tallies
        .iter()
        .map(|tally| (tally.deals, tally.wins))
        .collect()
}

#[test]
fn with_no_pool_and_no_cutoff_the_ranking_weighs_and_rolls_out_everything() {
    for midround in midrounds() {
        let (decision, deal, history) = (&midround.decision, &midround.deal, &midround.history);
        let ranking =
            rank::rank_inferred(decision, deal, history, &INFERRED, &HALVING).expect("a ranking");
        let needed = rank::deals_needed(decision.candidates.len(), &HALVING);
        let mut rollout = Rollout::new(decision, &midround.truth);
        let candidates: Vec<_> = (0..needed * INFERRED.oversample)
            .map(|sample| deal.deal(sample).expect("a deal"))
            .collect();
        let weights: Vec<f64> = candidates
            .iter()
            .map(|world| infer::weigh(&mut rollout, world, history, decision.seat, &INFERRED))
            .collect();
        let worlds: Vec<_> = infer::draw(&weights, needed, deal.seed())
            .iter()
            .map(|&index| candidates[index])
            .collect();
        assert_eq!(ranking.worlds, worlds);
        assert_eq!(
            deals_and_wins(&ranking.tallies),
            plain_halving(&midround, &worlds)
        );
        assert!(
            ranking.cost.rollouts as usize
                <= ranking.tallies.iter().map(|t| t.deals as usize).sum()
        );
    }
}

#[test]
fn a_pool_bounds_the_candidates_and_the_deals_per_play() {
    for pool in [10, 60] {
        let inference = Inference { pool, ..INFERRED };
        for midround in midrounds() {
            let (decision, deal, history) = (&midround.decision, &midround.deal, &midround.history);
            let ranking = rank::rank_inferred(decision, deal, history, &inference, &HALVING)
                .expect("a ranking");
            let needed = rank::deals_needed(decision.candidates.len(), &HALVING);
            assert_eq!(ranking.worlds.len(), needed.min(pool));
            assert!(ranking.cost.replays as usize <= pool * inference.oversample);
            assert!(
                ranking
                    .tallies
                    .iter()
                    .all(|tally| tally.deals as usize <= pool)
            );
            let worlds = ranking.worlds.clone();
            assert_eq!(
                deals_and_wins(&ranking.tallies),
                plain_halving(&midround, &worlds)
            );
        }
    }
}

#[test]
fn a_cutoff_no_candidate_falls_below_changes_nothing() {
    let mut compared = 0;
    for midround in midrounds() {
        let (decision, deal, history) = (&midround.decision, &midround.deal, &midround.history);
        let needed = rank::deals_needed(decision.candidates.len(), &HALVING);
        let mut rollout = Rollout::new(decision, &midround.truth);
        let weights: Vec<f64> = (0..needed * INFERRED.oversample)
            .map(|sample| {
                let world = deal.deal(sample).expect("a deal");
                infer::weigh(&mut rollout, &world, history, decision.seat, &INFERRED)
            })
            .collect();
        let best = weights.iter().copied().fold(0.0, f64::max);
        let lowest = weights.iter().copied().fold(f64::INFINITY, f64::min);
        if lowest <= 0.0 || lowest == best {
            continue;
        }
        let cutoff = lowest / best * (1.0 - 1e-9);
        let full = rank::rank_inferred(decision, deal, history, &INFERRED, &HALVING);
        let cut = Inference { cutoff, ..INFERRED };
        let ranking =
            rank::rank_inferred(decision, deal, history, &cut, &HALVING).expect("a ranking");
        assert_eq!(ranking.cost.stopped, 0);
        assert_eq!(Some(ranking.tallies), full.map(|full| full.tallies));
        compared += 1;
    }
    assert!(compared > 0);
}

#[test]
fn a_stopped_replay_keeps_a_weight_between_the_full_weight_and_the_floor() {
    let mut stopped = 0;
    for midround in midrounds() {
        let (decision, deal, history) = (&midround.decision, &midround.deal, &midround.history);
        let mut rollout = Rollout::new(decision, &midround.truth);
        for sample in 0..64 {
            let world = deal.deal(sample).expect("a deal");
            let full = infer::weigh(&mut rollout, &world, history, decision.seat, &INFERRED);
            let floor = 0.05;
            let weighing = infer::weigh_until(
                &mut rollout,
                &world,
                history,
                decision.seat,
                &INFERRED,
                floor,
            );
            if weighing.stopped {
                stopped += 1;
                assert!(weighing.weight >= full && weighing.weight < floor);
            } else {
                assert_eq!(weighing.weight, full);
            }
        }
    }
    assert!(stopped > 0);
}
