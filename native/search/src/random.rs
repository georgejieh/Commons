//! The engine's random number generator (PCG32, as `RandomNumberGenerator` seeds it) and its
//! float comparison, so rolls a bot makes inside a rollout come out the same.

/// The stream increment the engine seeds every generator with.
const DEFAULT_INC: u64 = 1_442_695_040_888_963_407;
const MULTIPLIER: u64 = 6_364_136_223_846_793_005;
/// Tolerance of the engine's `is_equal_approx`.
const CMP_EPSILON: f64 = 0.00001;

/// A PCG32 generator in the state `RandomNumberGenerator.seed = seed` leaves it.
pub struct Pcg32 {
    state: u64,
    inc: u64,
}

impl Pcg32 {
    /// Returns the generator seeded with `seed`.
    pub fn seeded(seed: u64) -> Self {
        let mut generator = Self {
            state: 0,
            inc: (DEFAULT_INC << 1) | 1,
        };
        generator.next_u32();
        generator.state = generator.state.wrapping_add(seed);
        generator.next_u32();
        generator
    }

    /// Returns the next 32 random bits.
    pub fn next_u32(&mut self) -> u32 {
        let old = self.state;
        self.state = old.wrapping_mul(MULTIPLIER).wrapping_add(self.inc);
        let shifted = (((old >> 18) ^ old) >> 27) as u32;
        let rotation = (old >> 59) as u32;
        shifted.rotate_right(rotation)
    }

    /// Returns an integer from `low` to `high` inclusive, as `randi_range` draws it.
    pub fn next_int(&mut self, low: i32, high: i32) -> i32 {
        if low == high {
            return low;
        }
        let bound = low.abs_diff(high).wrapping_add(1);
        low.min(high).wrapping_add(self.bounded(bound) as i32)
    }

    // Draws below `bound` without bias, by dropping the draws under the remainder of 2^32
    // over `bound`, as PCG's bounded draw does.
    fn bounded(&mut self, bound: u32) -> u32 {
        if bound == 0 {
            return self.next_u32();
        }
        let threshold = bound.wrapping_neg() % bound;
        loop {
            let drawn = self.next_u32();
            if drawn >= threshold {
                return drawn % bound;
            }
        }
    }

    /// Returns a float from 0 to 1 as `randf` makes it: a 32-bit float, widened.
    pub fn next_float(&mut self) -> f64 {
        let exponent_source = self.next_u32();
        if exponent_source == 0 {
            return 0.0;
        }
        let significand = self.next_u32() | 0x8000_0001;
        // The scale is a power of two from 2^-32 to 2^-63, so the product is exact, as ldexpf.
        let exponent = 127 - 32 - exponent_source.leading_zeros();
        let scale = f32::from_bits(exponent << 23);
        f64::from(significand as f32 * scale)
    }
}

/// Returns true when `left` and `right` are equal within the engine's tolerance.
pub fn is_equal_approx(left: f64, right: f64) -> bool {
    if left == right {
        return true;
    }
    let tolerance = (CMP_EPSILON * left.abs()).max(CMP_EPSILON);
    (left - right).abs() < tolerance
}
