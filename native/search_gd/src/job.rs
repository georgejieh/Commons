//! A ranking on inferred deals held in plain Rust values, so that it can run on a thread of
//! its own: `RankJob::read` copies the caller's arrays, `RankJob::run` ranks, and `Running`
//! runs a job on a new thread. Nothing here calls into the engine.

use std::sync::Mutex;
use std::thread::{self, JoinHandle};

use search::deal::{self, Deal};
use search::decision::Decision;
use search::infer::{self, Inference, PastPlay};
use search::rank::{self, Halving, Ranking};

/// Rankings still running when the object that began them was freed. They are joined when
/// the library is unloaded, so no thread runs the library's code after that.
static ABANDONED: Mutex<Vec<JoinHandle<Option<Ranking>>>> = Mutex::new(Vec::new());

/// A decision, its deal and the plays so far, with how to deal its worlds.
pub struct Inputs {
    pub decision: Decision,
    pub deal: Deal,
    pub history: Vec<PastPlay>,
    pub inference: Inference,
}

impl Inputs {
    /// Reads the input of `rank_inferred` and `deals`: `deal_and_history` holds the deal and
    /// then the plays so far. Returns the name of the first part it cannot read.
    pub fn read(
        rules: &[i64],
        weights: &[f64],
        position: &[i64],
        deal_and_history: &[i64],
        inference: &[f64],
    ) -> Result<Self, &'static str> {
        let decision = Decision::decode(rules, weights, position).ok_or("the decision")?;
        let (deal, history) = deal_and_history
            .split_at_checked(deal::ENCODED_LENGTH)
            .unwrap_or_default();
        let deal = Deal::decode(deal, decision.seat, decision.landlord).ok_or("the deal")?;
        let history = infer::decode_history(history).ok_or("the history")?;
        let inference = Inference::decode(inference).ok_or("the inference settings")?;
        Ok(Self {
            decision,
            deal,
            history,
            inference,
        })
    }
}

/// One ranking on inferred deals, ready to run.
pub struct RankJob {
    pub inputs: Inputs,
    pub halving: Halving,
}

impl RankJob {
    /// Reads the input of `rank_inferred`, as `Inputs::read` does, and the budget. Returns
    /// the name of the first part it cannot read.
    pub fn read(
        rules: &[i64],
        weights: &[f64],
        position: &[i64],
        deal_and_history: &[i64],
        halving: &[i64],
        inference: &[f64],
    ) -> Result<Self, &'static str> {
        let inputs = Inputs::read(rules, weights, position, deal_and_history, inference)?;
        let halving = decode_halving(halving).ok_or("the budget")?;
        Ok(Self { inputs, halving })
    }

    /// Ranks the decision; `None` when its unseen cards cannot be dealt.
    pub fn run(&self) -> Option<Ranking> {
        let inputs = &self.inputs;
        rank::rank_inferred(
            &inputs.decision,
            &inputs.deal,
            &inputs.history,
            &inputs.inference,
            &self.halving,
        )
    }
}

/// A job running on a thread of its own, which owns the job.
pub struct Running(JoinHandle<Option<Ranking>>);

impl Running {
    /// Starts `job` on a new thread; an error when the thread cannot be made.
    pub fn start(job: RankJob) -> std::io::Result<Self> {
        thread::Builder::new()
            .name("search ranking".to_string())
            .spawn(move || job.run())
            .map(Self)
    }

    /// True once the job has finished.
    pub fn is_finished(&self) -> bool {
        self.0.is_finished()
    }

    /// Waits for the job and returns its ranking; `None` when it could not deal or panicked.
    pub fn take(self) -> Option<Ranking> {
        self.0.join().ok().flatten()
    }

    /// Lets the job finish on its own and drops its ranking; it is joined by
    /// `join_abandoned` at the latest.
    pub fn abandon(self) {
        let mut abandoned = ABANDONED
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());
        // A finished job is joined, not dropped: its thread may still be leaving the library.
        let (finished, running): (Vec<_>, Vec<_>) = std::mem::take(&mut *abandoned)
            .into_iter()
            .partition(|handle| handle.is_finished());
        for handle in finished {
            let _ = handle.join();
        }
        *abandoned = running;
        abandoned.push(self.0);
    }
}

/// Waits for every abandoned job.
pub fn join_abandoned() {
    let handles = std::mem::take(
        &mut *ABANDONED
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner()),
    );
    for handle in handles {
        // A job that panicked has nothing left to drop.
        let _ = handle.join();
    }
}

/// Reads the budget, the first round's deals and the plays to keep, each at least 1, and the
/// protected play's index or -1.
pub fn decode_halving(values: &[i64]) -> Option<Halving> {
    let [budget, first, keep, protect] = values else {
        return None;
    };
    let read = |value: &i64| usize::try_from(*value).ok().filter(|&value| value > 0);
    Some(Halving {
        budget: read(budget)?,
        first: read(first)?,
        keep: read(keep)?,
        protect: usize::try_from(*protect).ok(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use search::fixtures;
    use search::midround;

    // The abandoned list is shared by every test that touches it.
    static ABANDONED_LOCK: Mutex<()> = Mutex::new(());

    fn rules() -> Vec<i64> {
        let mut rules = vec![1];
        rules.extend([3, 2, 2, 0, 1, 1, 0, 1, 1, 1, 1, 0, 0, 0]);
        rules.push(0);
        rules
    }

    fn weights() -> Vec<f64> {
        vec![0.0; search::weights::ENCODED_LENGTH]
    }

    // A position of one seat table that announces `candidates` plays and holds none.
    fn position(candidates: i64) -> Vec<i64> {
        let mut position = vec![0, 0, -1, 0, 0, 1, 0];
        position.extend([0; search::decision::PATTERN_LENGTH]);
        position.push(candidates);
        position.push(0);
        position.extend(0..search::ranks::COUNT as i64);
        position.extend([0; search::ranks::COUNT]);
        position
    }

    fn read(rules: &[i64], position: &[i64]) -> Result<RankJob, &'static str> {
        RankJob::read(rules, &weights(), position, &[], &[400, 4, 2, 0], &[0.0; 4])
    }

    const HALVING: Halving = Halving {
        budget: 400,
        first: 4,
        keep: 2,
        protect: Some(0),
    };
    const INFERRED: Inference = Inference {
        oversample: 4,
        doubt: 0.1,
        partial: 0.1,
        pool: 150,
    };

    // Jobs part way through recorded rounds, ranked on inferred deals.
    fn jobs() -> Vec<RankJob> {
        let folder = fixtures::folder();
        let files = fixtures::decision_files(&folder);
        assert!(
            !files.is_empty(),
            "no fixtures in {}: run tools/search_fixtures.gd first",
            folder.display()
        );
        let mut found = Vec::new();
        for file in files.iter().take(3) {
            let decisions =
                fixtures::read_decisions(file).unwrap_or_else(|fault| panic!("{fault}"));
            for (index, recorded) in decisions.iter().take(8).enumerate() {
                let roll = &recorded.rolls[0];
                if let Some(midround) = midround::after(recorded, roll, 6, index as i64) {
                    found.push(RankJob {
                        inputs: Inputs {
                            decision: midround.decision,
                            deal: midround.deal,
                            history: midround.history,
                            inference: INFERRED,
                        },
                        halving: HALVING,
                    });
                }
            }
        }
        assert!(!found.is_empty(), "no decision part way through a round");
        found
    }

    #[test]
    fn a_job_on_its_own_thread_ranks_as_the_direct_call_does() {
        for job in jobs() {
            let direct = job.run();
            assert!(direct.is_some());
            let running = Running::start(job).expect("a thread");
            assert_eq!(running.take(), direct);
        }
    }

    #[test]
    fn an_abandoned_job_finishes_and_is_joined() {
        let _lock = ABANDONED_LOCK
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());
        for job in jobs().into_iter().take(4) {
            Running::start(job).expect("a thread").abandon();
        }
        join_abandoned();
        assert!(ABANDONED.lock().expect("the lock").is_empty());
    }

    #[test]
    fn the_decision_is_read_before_the_deal() {
        assert_eq!(read(&rules(), &position(0)).err(), Some("the deal"));
    }

    #[test]
    fn a_rule_count_without_entries_is_refused() {
        assert_eq!(read(&[1 << 56], &position(0)).err(), Some("the decision"));
    }

    #[test]
    fn a_candidate_count_without_entries_is_refused() {
        for count in [1 << 56, i64::MAX] {
            assert_eq!(read(&rules(), &position(count)).err(), Some("the decision"));
        }
    }

    #[test]
    fn an_abandoned_job_that_finished_is_joined_by_the_next_abandon() {
        let _lock = ABANDONED_LOCK
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());
        join_abandoned();
        let first = Running(thread::spawn(|| None));
        while !first.is_finished() {
            thread::yield_now();
        }
        first.abandon();
        let (release, held) = std::sync::mpsc::channel::<()>();
        let second = Running(thread::spawn(move || {
            let _ = held.recv();
            None
        }));
        second.abandon();
        assert_eq!(ABANDONED.lock().expect("the lock").len(), 1);
        release.send(()).expect("the job waits");
        join_abandoned();
        assert!(ABANDONED.lock().expect("the lock").is_empty());
    }
}
