// 可复现随机数（PCG32 + SplitMix 种子扩展）—— 概率/统计模拟的底座。

///|
/// PCG32：32 位状态 + 64 位增量（PCG-XSH-RR 变体），周期 2^64。
/// 纯 MoonBit 实现（不依赖 core/random，便于跨后端确定性复现）。
#derive(Debug, Eq)
pub struct Pcg32 {
  mut state : UInt64
  inc : UInt64
}

///|
/// 用「种子 + 序列」构造：先用 SplitMix64 混种子，再设状态。
pub fn Pcg32::new(seed : UInt64, seq : UInt64) -> Pcg32 {
  let inc = (seq << 1) | 1UL
  let mut s = seed
  // splitmix64 一步混种子
  s = s + 0x9e3779b97f4a7c15UL
  let mut z = s
  z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9UL
  z = (z ^ (z >> 27)) * 0x94d049bb133111ebUL
  z = z ^ (z >> 31)
  { state: z + inc, inc, }
}

///|
/// 下一个 32 位无符号整数（PCG32 标准算法）。
pub fn Pcg32::next_u32(self : Pcg32) -> UInt32 {
  let old = self.state
  self.state = old * 6364136223846793005UL + self.inc
  let xorshifted : UInt32 = ((old >> 18) ^ old).to_uint()
  let rot : Int32 = ((old >> 59).to_uint() % 32U).reinterpret_as_int()
  let r = (xorshifted >> rot) | (xorshifted << ((32 - rot) & 31))
  r
}

///|
/// [0,1) 均匀分布（53 位精度）。
pub fn Pcg32::next_f64(self : Pcg32) -> Double {
  // 53 位拼法：取 a 的高 27 位（a>>5）与 b 的高 26 位（b>>6）
  //   x = (a>>5)*2^26 + (b>>6)   ∈ [0, 2^53) → x / 2^53 ∈ [0,1)
  let a = (self.next_u32() >> 5).to_double()
  let b = (self.next_u32() >> 6).to_double()
  (a * 67108864.0 + b) / 9007199254740992.0
}

///|
/// [lo, hi) 均匀整数。
pub fn Pcg32::next_int(self : Pcg32, lo : Int32, hi : Int32) -> Int32 {
  if hi <= lo {
    return lo
  }
  let span : UInt32 = (hi - lo).reinterpret_as_uint()
  lo + (self.next_u32() % span).reinterpret_as_int()
}
