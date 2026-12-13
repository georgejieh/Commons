//! Checks what bounds the cost of a ranking on inferred deals: with no pool the ranking is the
//! one every candidate weighed and every deal rolled out gives, and a pool bounds the
//! candidates replayed and the deals per play.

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
fn with_no_pool_the_ranking_weighs_and_rolls_out_everything() {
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
