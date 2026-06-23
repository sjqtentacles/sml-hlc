(* test_local_event.sml -- the HLC local-event / send rule.

   On a local event with supplied physical time `pt`:
     l' = max(l, pt)
     c' = if l' = l then c + 1 else 0

   So when physical time advances, the physical component jumps to it and the
   logical counter resets to 0; when physical time does NOT advance (stalls or
   regresses), the physical component holds and the logical counter increments.
   `send` is the same event, additionally yielding the timestamp to attach. *)

structure LocalEventTests =
struct
  open Support
  structure H = Hlc

  fun run () =
    let
      val () = Harness.section "init"
      val () = Harness.checkInt "init physical = 0" (0, H.physical H.init)
      val () = Harness.checkInt "init logical = 0"  (0, H.logical H.init)

      val () = Harness.section "localEvent: physical advances -> counter resets"
      val c1 = H.localEvent H.init 10
      val () = Harness.checkInt "physical jumps to 10" (10, H.physical c1)
      val () = Harness.checkInt "logical resets to 0"  (0,  H.logical c1)
      val c2 = H.localEvent c1 20
      val () = Harness.checkInt "physical jumps to 20" (20, H.physical c2)
      val () = Harness.checkInt "logical stays 0"      (0,  H.logical c2)

      val () = Harness.section "localEvent: physical stalls -> counter increments"
      (* Same physical time as last observed: l' = l, so c increments. *)
      val s1 = H.localEvent c2 20
      val () = Harness.checkInt "physical holds at 20"  (20, H.physical s1)
      val () = Harness.checkInt "logical increments 0->1" (1, H.logical s1)
      val s2 = H.localEvent s1 20
      val () = Harness.checkInt "physical still 20"      (20, H.physical s2)
      val () = Harness.checkInt "logical increments 1->2" (2, H.logical s2)

      val () = Harness.section "localEvent: physical regresses -> counter increments"
      (* Supplied pt is BEHIND the clock; physical must not regress, logical
         counter increments instead. *)
      val r1 = H.localEvent s2 5
      val () = Harness.checkInt "physical does not regress (stays 20)" (20, H.physical r1)
      val () = Harness.checkInt "logical increments 2->3" (3, H.logical r1)

      val () = Harness.section "localEvent: advance after stall resets counter"
      val a1 = H.localEvent r1 100
      val () = Harness.checkInt "physical jumps to 100" (100, H.physical a1)
      val () = Harness.checkInt "logical resets to 0"   (0,   H.logical a1)

      val () = Harness.section "send: timestamp equals new local clock"
      val (ts, c') = H.send H.init 42
      val () = Harness.checkInt "sent timestamp physical = 42" (42, H.physical ts)
      val () = Harness.checkInt "sent timestamp logical = 0"   (0,  H.logical ts)
      val () = checkOrder "sent timestamp = new local clock" (EQUAL, H.compare ts c')
      (* send is exactly localEvent on the physical-time argument. *)
      val () = checkOrder "send agrees with localEvent"
                 (EQUAL, H.compare c' (H.localEvent H.init 42))
    in
      ()
    end
end
