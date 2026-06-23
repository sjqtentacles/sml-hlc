(* test_monotonicity.sml -- the clock never goes backwards, and physical time
   is bounded by the largest value ever supplied.

   These are the safety properties of an HLC. Because `l` only ever moves to a
   max and `c` only resets when `l` strictly advances, every event produces a
   clock that is strictly GREATER than its predecessor under `compare` -- even
   when the supplied physical time stalls, regresses, or oscillates. And the
   physical component is bounded above by the largest physical time the node
   has ever observed (its own supplied times here). *)

structure MonotonicityTests =
struct
  open Support
  structure H = Hlc

  (* Largest physical time in a list, or 0 if empty (matches init's physical). *)
  fun maxSupplied pts = List.foldl Int.max 0 pts

  (* Fold a list of supplied times, asserting strict monotonic advance at every
     step and that physical never exceeds the running max-supplied. Returns the
     number of assertions made (2 per step). *)
  fun walk (label, pts) =
    let
      fun go (_, _, []) = ()
        | go (prev, seen, pt :: rest) =
            let
              val next = H.localEvent prev pt
              val seen' = Int.max (seen, pt)
              val () = Harness.checkBool
                         (label ^ ": strictly advances at pt=" ^ Int.toString pt)
                         (true, H.compare next prev = GREATER)
              val () = Harness.checkBool
                         (label ^ ": physical <= max supplied at pt=" ^ Int.toString pt)
                         (true, H.physical next <= seen')
            in
              go (next, seen', rest)
            end
    in
      go (H.init, 0, pts)
    end

  fun run () =
    let
      val () = Harness.section "monotonicity: advancing physical time"
      val () = walk ("rising", [1, 2, 3, 10, 100])

      val () = Harness.section "monotonicity: stalled physical time"
      (* Same pt repeatedly: only the logical counter advances, but each event
         is still strictly greater than the last. *)
      val () = walk ("stalled", [50, 50, 50, 50])

      val () = Harness.section "monotonicity: regressing physical time"
      (* pt jumps backwards; the clock must never regress. *)
      val () = walk ("regressing", [100, 40, 41, 5, 6, 100])

      val () = Harness.section "monotonicity: oscillating physical time"
      val () = walk ("oscillating", [10, 5, 11, 4, 12, 3])

      val () = Harness.section "bounded drift: explicit bound check"
      val pts = [3, 1, 4, 1, 5, 9, 2, 6]
      val final = localEvents H.init pts
      val () = Harness.checkInt "physical equals max supplied"
                 (maxSupplied pts, H.physical final)
      val () = Harness.checkBool "physical <= max supplied"
                 (true, H.physical final <= maxSupplied pts)

      val () = Harness.section "bounded drift: recv respects the message bound"
      (* recv can raise physical to the message's physical, but never above the
         max of (local, message, pt). *)
      val localC = H.localEvent H.init 10
      val msgC   = H.localEvent H.init 70
      val recvd  = H.recv localC msgC 30
      val bound  = maxSupplied [10, 70, 30]
      val () = Harness.checkInt "recv physical = max(l,lm,pt) = 70"
                 (bound, H.physical recvd)
      val () = Harness.checkBool "recv physical <= max observed"
                 (true, H.physical recvd <= bound)
      (* The recv result still strictly dominates the prior local clock. *)
      val () = Harness.checkBool "recv strictly after prior local clock"
                 (true, H.compare recvd localC = GREATER)
    in
      ()
    end
end
