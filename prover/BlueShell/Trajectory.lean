namespace BlueShell

theorem nonnegative_time (time : Nat) : 0 ≤ time := Nat.zero_le time

theorem bounded_step (x step bound : Nat) (h : step ≤ bound) : x + step ≤ x + bound := Nat.add_le_add_left h x

end BlueShell

