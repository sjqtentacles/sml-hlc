(* test_carry.sml -- a full logical counter carries into the physical component.

   The counter's ceiling is `maxLogical`, the same on every compiler, not the
   compiler's own largest `int`. Reaching it in `Hlc` takes 2^31 events, so the
   carry is tested on the same code with a ceiling of 3. *)

structure CarryTests =
struct
  structure H = HlcFn (val maxLogical = 3)

  fun checkClock name ((l, c), clock) =
    Harness.checkString name
      (Int.toString l ^ ":" ^ Int.toString c, H.toString clock)

  (* `n` further events at the clock's own physical time. *)
  fun stall (clock, 0) = clock
    | stall (clock, n) = stall (H.localEvent clock (H.physical clock), n - 1)

  fun at (l, c) = stall (H.localEvent H.init l, c)

  fun after name (later, earlier) =
    Harness.check name (H.compare later earlier = GREATER)

  fun run () =
    let
      val () = Harness.section "carry: the ceiling"
      val () = Harness.checkInt "Hlc.maxLogical" (2147483647, Hlc.maxLogical)

      val () = Harness.section "carry: local events"
      val full = at (10, 3)
      val () = checkClock "counter reaches the ceiling" ((10, 3), full)
      val () = checkClock "next stalled event carries" ((11, 0), H.localEvent full 10)
      val () = checkClock "next regressed event carries" ((11, 0), H.localEvent full 5)
      val () = after "carry is strictly later" (H.localEvent full 10, full)
      val () = checkClock "counting resumes after a carry"
                 ((11, 1), H.localEvent (H.localEvent full 10) 10)
      val () = checkClock "advancing time resets a full counter" ((12, 0), H.localEvent full 12)
      val () = checkClock "send carries too" ((11, 0), #1 (H.send full 10))

      val () = Harness.section "carry: receive"
      val r1 = H.recv (at (10, 1)) full 10
      val () = checkClock "same physical, message full" ((11, 0), r1)
      val () = after "later than the message" (r1, full)
      val () = checkClock "same physical, local full" ((11, 0), H.recv full (at (10, 1)) 10)
      val () = checkClock "local ahead and full" ((11, 0), H.recv full (at (9, 0)) 10)
      val () = checkClock "message ahead and full" ((11, 0), H.recv (at (9, 0)) full 10)
      val () = checkClock "one below the ceiling does not carry"
                 ((10, 3), H.recv (at (10, 2)) (at (10, 0)) 10)
      val () = checkClock "supplied time ahead of both" ((20, 0), H.recv full full 20)

      val () = Harness.section "carry: nothing left to carry into"
      val () =
        Harness.check "full counter at the largest int raises Overflow"
          (case Int.maxInt of
               NONE => true
             | SOME m =>
                 ((ignore (H.localEvent (at (m, 3)) 0); false)
                  handle Overflow => true))
    in
      ()
    end
end
