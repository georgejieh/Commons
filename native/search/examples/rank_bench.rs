//! Times rankings of the fixtures' decisions: each recorded decision's candidates ranked by
//! `rank::rank` on samples the library deals, the first candidate (the policy's play)
//! protected. Run with
//! `cargo run --release --example rank_bench -- [budget] [first] [keep]`.

use std::hint::black_box;
use std::time::Instant;

use search::fixtures;
use search::rank::{self, Halving};

fn main() {
    let numbers: Vec<usize> = std::env::args()
        .skip(1)
        .filter_map(|text| text.parse().ok())
        .collect();
    let halving = Halving {
        budget: numbers.first().copied().unwrap_or(1000),
        first: numbers.get(1).copied().unwrap_or(4),
        keep: numbers.get(2).copied().unwrap_or(2),
        protect: Some(0),
    };
    let files = fixtures::decision_files(&fixtures::folder());
    if files.is_empty() {
        eprintln!("no fixtures: run tools/search_fixtures.gd first");
        std::process::exit(1);
    }
    let mut times: Vec<f64> = Vec::new();
    let mut rollouts = 0u64;
    for file in &files {
        let decisions = fixtures::read_decisions(file).unwrap_or_else(|fault| panic!("{fault}"));
        for recorded in &decisions {
            let Some(deal) = recorded.deal.as_ref() else {
                continue;
            };
            let started = Instant::now();
            let tallies = black_box(rank::rank(&recorded.decision, deal, &halving));
            times.push(started.elapsed().as_secs_f64() * 1e3);
            rollouts += tallies.map_or(0, |found| {
                found.iter().map(|tally| u64::from(tally.deals)).sum()
            });
        }
    }
    let total: f64 = times.iter().sum();
    times.sort_by(f64::total_cmp);
    let at = |share: f64| times[((share * times.len() as f64) as usize).min(times.len() - 1)];
    println!(
        "{} decisions, {rollouts} rollouts, {:.1} us a rollout, per decision: mean {:.2} ms, \
         median {:.2} ms, p95 {:.2} ms, max {:.2} ms",
        times.len(),
        total * 1e3 / rollouts.max(1) as f64,
        total / times.len() as f64,
        at(0.5),
        at(0.95),
        times[times.len() - 1],
    );
}
