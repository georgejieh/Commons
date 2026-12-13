//! Times the fixtures' rollouts: every recorded decision played through `roll_many`, as one
//! call per decision. Run with `cargo run --release --example bench -- [repeats]`.

use std::hint::black_box;
use std::time::{Duration, Instant};

use search::fixtures::{self, RecordedDecision};

/// Samples by candidates in a full Expert decision.
const FULL_DECISION: f64 = 48.0 * 3.0;

fn main() {
    let repeats: usize = std::env::args()
        .nth(1)
        .and_then(|text| text.parse().ok())
        .unwrap_or(3);
    let folder = fixtures::folder();
    let files = fixtures::decision_files(&folder);
    if files.is_empty() {
        eprintln!(
            "no fixtures in {}: run tools/search_fixtures.gd first",
            folder.display()
        );
        std::process::exit(1);
    }
    let mut all: Vec<RecordedDecision> = Vec::new();
    println!("variant      decisions  rollouts  per rollout  per decision (median)  per 48x3");
    for file in &files {
        let decisions = fixtures::read_decisions(file).unwrap_or_else(|fault| panic!("{fault}"));
        let name = file
            .file_stem()
            .map_or_else(String::new, |stem| stem.to_string_lossy().into());
        report(&name, &decisions, repeats);
        all.extend(decisions);
    }
    report("all", &all, repeats);
}

// Times each decision `repeats` times and keeps the fastest run of each.
fn report(name: &str, decisions: &[RecordedDecision], repeats: usize) {
    let mut times: Vec<Duration> = Vec::with_capacity(decisions.len());
    let mut rollouts = 0;
    for recorded in decisions {
        rollouts += recorded.rolls.len();
        let mut fastest = Duration::MAX;
        for _ in 0..repeats {
            let started = Instant::now();
            black_box(search::roll_many(
                black_box(&recorded.decision),
                &recorded.samples,
            ));
            fastest = fastest.min(started.elapsed());
        }
        times.push(fastest);
    }
    let total: Duration = times.iter().sum();
    times.sort();
    let median = times.get(times.len() / 2).copied().unwrap_or_default();
    let per_rollout = total.as_secs_f64() / rollouts.max(1) as f64;
    println!(
        "{name:<12} {:>9}  {rollouts:>8}  {:>8.1} us  {:>10.2} ms ({:.2} ms)  {:>7.2} ms",
        decisions.len(),
        per_rollout * 1e6,
        total.as_secs_f64() * 1e3 / decisions.len().max(1) as f64,
        median.as_secs_f64() * 1e3,
        per_rollout * FULL_DECISION * 1e3,
    );
}
