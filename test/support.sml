(* support.sml -- shared helpers for the sml-hlc tests.

   HLC timestamps are exact integer structures, so every assertion is exact
   equality -- no epsilon is needed (unlike the float-heavy sml-stats suite).
   These helpers render the library's `order` results and `(physical, logical)`
   shape so failures print a readable diff, and provide small predicates over
   `compare` for the dominance/monotonicity properties. *)

structure Support =
struct
  structure H = Hlc

  fun orderToString LESS    = "LESS"
    | orderToString EQUAL   = "EQUAL"
    | orderToString GREATER = "GREATER"

  (* Render a clock as "physical:logical" for diagnostics. *)
  fun showClock c =
    Int.toString (H.physical c) ^ ":" ^ Int.toString (H.logical c)

  fun checkOrder name (expected, actual) =
    Harness.check name (expected = actual)

  (* `a` is >= `b` under the total order. *)
  fun dominates (a, b) =
    case H.compare a b of
        LESS => false
      | _    => true

  (* Apply a list of supplied physical times as successive local events,
     returning the final clock. *)
  fun localEvents c pts =
    List.foldl (fn (pt, acc) => H.localEvent acc pt) c pts
end
