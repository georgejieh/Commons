//! Checks the library's dealing and ranking against the fixtures `tools/search_fixtures.gd`
//! writes: every sample is dealt as GDScript dealt it, and a ranking that rolls every
//! candidate on every recorded sample counts the recorded results.

use search::fixtures::{self, RecordedDecision};
use search::rank::{self, Halving, Tally};

fn recorded() -> Vec<(String, RecordedDecision)> {
    let folder = fixtures::folder();
    let files = fixtures::decision_files(&folder);
    assert!(
        !files.is_empty(),
        "no fixtures in {}: run tools/search_fixtures.gd first",
        folder.display()
    );
    let mut all = Vec::new();
    for file in &files {
        let decisions = fixtures::read_decisions(file).unwrap_or_else(|fault| panic!("{fault}"));
        for recorded in decisions {
            all.push((file.display().to_string(), recorded));
        }
    }
    all
}

#[test]
fn every_sample_is_dealt_as_gdscript_dealt_it() {
    let mut samples = 0;
    for (file, recorded) in recorded() {
        let place = format!("{file}: {}", recorded.header);
        let deal = recorded
            .deal
            .as_ref()
            .unwrap_or_else(|| panic!("{place}: no deal line; run tools/search_fixtures.gd again"));
        for (sample, expected) in recorded.samples.iter().enumerate() {
            assert_eq!(
                deal.deal(sample).as_ref(),
                Some(expected),
                "{place}: sample {sample}"
            );
            samples += 1;
        }
    }
    eprintln!("{samples} samples dealt and compared");
}

#[test]
fn a_ranking_over_every_sample_counts_the_recorded_results() {
    let mut ranked = 0;
    for (file, recorded) in recorded() {
        let Some(deal) = recorded.deal.as_ref() else {
            continue;
        };
        let decision = &recorded.decision;
        let plays = decision.candidates.len();
        let samples = recorded.samples.len();
        let hand_size = search::ranks::total(&recorded.samples[0][decision.seat]);
        if decision
            .candidates
            .iter()
            .any(|play| play.card_count == hand_size)
        {
            continue;
        }
        let mut expected = vec![Tally::default(); plays];
        for roll in &recorded.rolls {
            expected[roll.candidate].deals += 1;
            expected[roll.candidate].wins += u32::from(roll.result);
        }
        let halving = Halving {
            budget: plays * samples,
            first: samples,
            keep: plays,
            protect: None,
        };
        let results = |tallies: &[Tally]| -> Vec<(u32, u32)> {
            tallies
                .iter()
                .map(|tally| (tally.deals, tally.wins))
                .collect()
        };
        let tallies = rank::rank(decision, deal, &halving).map(|found| results(&found));
        assert_eq!(
            tallies,
            Some(results(&expected)),
            "{file}: {}",
            recorded.header
        );
        ranked += 1;
    }
    assert!(ranked > 0, "no recorded decision could be ranked");
}

#[test]
fn a_play_that_empties_the_hand_ends_the_ranking() {
    let (file, mut recorded) = recorded().swap_remove(0);
    let deal = recorded.deal.clone().expect("a deal line");
    let hand_size = search::ranks::total(&recorded.samples[0][recorded.decision.seat]);
    recorded.decision.candidates[1].card_count = hand_size;
    let halving = Halving {
        budget: 1000,
        first: 8,
        keep: 1,
        protect: None,
    };
    let tallies = rank::rank(&recorded.decision, &deal, &halving).expect("a ranking");
    assert!(
        tallies.iter().all(|tally| tally.deals == 0),
        "{file}: {}",
        recorded.header
    );
}

#[test]
fn halving_spends_the_budget_and_keeps_the_most_wins() {
    let (file, recorded) = recorded().swap_remove(0);
    let deal = recorded.deal.as_ref().expect("a deal line");
    let plays = recorded.decision.candidates.len();
    let halving = Halving {
        budget: 40 * plays,
        first: 4,
        keep: 1,
        protect: None,
    };
    let tallies = rank::rank(&recorded.decision, deal, &halving).expect("a ranking");
    let spent: u32 = tallies.iter().map(|tally| tally.deals).sum();
    assert!(spent as usize <= halving.budget, "{file}: {spent} rollouts");
    assert!(
        tallies.iter().all(|tally| tally.deals >= 4),
        "{file}: a play went unplayed"
    );
    let most = tallies.iter().map(|tally| tally.deals).max().unwrap_or(0);
    assert!(most > 4, "{file}: no play reached a second round");
}

#[test]
fn a_protected_play_reaches_the_last_round() {
    let mut protected_checked = 0;
    for (file, recorded) in recorded() {
        let Some(deal) = recorded.deal.as_ref() else {
            continue;
        };
        let plays = recorded.decision.candidates.len();
        let open = Halving {
            budget: 40 * plays,
            first: 4,
            keep: 1,
            protect: None,
        };
        let Some(tallies) = rank::rank(&recorded.decision, deal, &open) else {
            continue;
        };
        let most = tallies.iter().map(|tally| tally.deals).max().unwrap_or(0);
        let Some(dropped) = tallies.iter().position(|tally| tally.deals < most) else {
            continue;
        };
        let kept = Halving {
            protect: Some(dropped),
            ..open
        };
        let tallies = rank::rank(&recorded.decision, deal, &kept).expect("a ranking");
        let most = tallies.iter().map(|tally| tally.deals).max().unwrap_or(0);
        assert_eq!(
            tallies[dropped].deals, most,
            "{file}: {}: play {dropped} was dropped",
            recorded.header
        );
        let spent: u32 = tallies.iter().map(|tally| tally.deals).sum();
        assert!(spent as usize <= kept.budget, "{file}: {spent} rollouts");
        protected_checked += 1;
    }
    assert!(protected_checked > 0, "no ranking dropped a play");
}
