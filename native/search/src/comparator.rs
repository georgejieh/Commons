//! Whether one play beats another, as `PlayComparator` decides it.

use crate::pattern::{Kind, Pattern};
use crate::rules::RuleSet;

/// Number of cards of one wild rank in a pure-wild bomb.
const PURE_WILD_CARDS: i32 = 4;

/// Tiers of play, low to high.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
enum Tier {
    Plain,
    Bomb,
    Top,
    AboveTop,
}

/// Bomb kinds, low to high.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
enum BombKind {
    Soft,
    Natural,
    PureWild,
}

/// Returns true when `play` beats `current` under `rules`.
pub fn beats(play: &Pattern, current: &Pattern, rules: &RuleSet) -> bool {
    if play.kind == Kind::Pass {
        return false;
    }
    if current.kind == Kind::Pass {
        return true;
    }
    let play_tier = tier(play, rules);
    let current_tier = tier(current, rules);
    if play_tier != current_tier {
        return play_tier > current_tier;
    }
    if play_tier == Tier::Plain && play.shape() != current.shape() {
        return false;
    }
    if play.kind == Kind::Rocket {
        return false;
    }
    if play.kind == Kind::Bomb && play.card_count == current.card_count {
        let play_kind = bomb_kind(play);
        let current_kind = bomb_kind(current);
        if play_kind != current_kind {
            return play_kind > current_kind;
        }
    }
    play.key > current.key
}

fn bomb_kind(bomb: &Pattern) -> BombKind {
    if bomb.stand_ins() > 0 {
        return BombKind::Soft;
    }
    if bomb.card_count == PURE_WILD_CARDS && bomb.main_wild {
        return BombKind::PureWild;
    }
    BombKind::Natural
}

fn tier(pattern: &Pattern, rules: &RuleSet) -> Tier {
    if pattern.kind == Kind::Rocket {
        return if rules.rocket_above_wild_bomb {
            Tier::AboveTop
        } else {
            Tier::Top
        };
    }
    if pattern.kind != Kind::Bomb {
        return Tier::Plain;
    }
    if !rules.rocket_above_wild_bomb && bomb_kind(pattern) == BombKind::PureWild {
        return Tier::AboveTop;
    }
    Tier::Bomb
}
