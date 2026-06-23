(* test_recv.sml -- the HLC receive rule and its dominance property.

   On receiving a message carrying clock (lm, cm) at supplied local physical
   time `pt`, with local clock (l, c):
     l' = max(l, lm, pt)
     c' = if l' = l = lm then max(c, cm) + 1
          else if l' = l  then c + 1
          else if l' = lm then cm + 1
          else 0

   The headline property: the resulting clock dominates BOTH the local clock
   and the message clock under `compare` (it is >= both). We exercise each of
   the four branches plus the dominance guarantee. *)

structure RecvTests =
struct
  open Support
  structure H = Hlc

  fun run () =
    let
      val () = Harness.section "recv: pt dominates both (else branch)"
      (* Local {l=10}, message {lm=20}, pt=30 is the strict max: c' = 0. *)
      val local0 = H.localEvent H.init 10            (* 10:0 *)
      val msg0   = H.localEvent H.init 20            (* 20:0 *)
      val r0 = H.recv local0 msg0 30
      val () = Harness.checkInt "physical = max -> 30" (30, H.physical r0)
      val () = Harness.checkInt "logical resets to 0"  (0,  H.logical r0)

      val () = Harness.section "recv: message clock dominates (l' = lm)"
      (* Local {l=10}, message {lm=20,cm=4}, pt=5: l' = 20 = lm -> cm + 1. *)
      val local1 = H.localEvent H.init 10            (* 10:0 *)
      val msg1   = localEvents H.init [20, 20, 20, 20, 20]  (* 20:4 *)
      val () = Harness.checkInt "message clock is 20:4 (physical)" (20, H.physical msg1)
      val () = Harness.checkInt "message clock is 20:4 (logical)"  (4,  H.logical msg1)
      val r1 = H.recv local1 msg1 5
      val () = Harness.checkInt "physical = lm = 20" (20, H.physical r1)
      val () = Harness.checkInt "logical = cm + 1 = 5" (5, H.logical r1)

      val () = Harness.section "recv: local clock dominates (l' = l)"
      (* Local {l=20,c=4}, message {lm=10}, pt=5: l' = 20 = l -> c + 1. *)
      val local2 = localEvents H.init [20, 20, 20, 20, 20]  (* 20:4 *)
      val msg2   = H.localEvent H.init 10            (* 10:0 *)
      val r2 = H.recv local2 msg2 5
      val () = Harness.checkInt "physical = l = 20"  (20, H.physical r2)
      val () = Harness.checkInt "logical = c + 1 = 5" (5, H.logical r2)

      val () = Harness.section "recv: tie l' = l = lm (max of counters + 1)"
      (* Local {l=20,c=2}, message {lm=20,cm=5}, pt=20: max(2,5)+1 = 6. *)
      val local3 = localEvents H.init [20, 20, 20]   (* 20:2 *)
      val msg3   = localEvents H.init [20, 20, 20, 20, 20, 20]  (* 20:5 *)
      val () = Harness.checkInt "local3 logical = 2" (2, H.logical local3)
      val () = Harness.checkInt "msg3 logical = 5"   (5, H.logical msg3)
      val r3 = H.recv local3 msg3 20
      val () = Harness.checkInt "physical = 20"          (20, H.physical r3)
      val () = Harness.checkInt "logical = max(2,5)+1 = 6" (6, H.logical r3)

      val () = Harness.section "recv: result dominates both local and message"
      (* For every branch above, the result must be >= both inputs. *)
      val () = Harness.checkBool "r0 >= local0" (true, dominates (r0, local0))
      val () = Harness.checkBool "r0 >= msg0"   (true, dominates (r0, msg0))
      val () = Harness.checkBool "r1 >= local1" (true, dominates (r1, local1))
      val () = Harness.checkBool "r1 >= msg1"   (true, dominates (r1, msg1))
      val () = Harness.checkBool "r2 >= local2" (true, dominates (r2, local2))
      val () = Harness.checkBool "r2 >= msg2"   (true, dominates (r2, msg2))
      val () = Harness.checkBool "r3 >= local3" (true, dominates (r3, local3))
      val () = Harness.checkBool "r3 >= msg3"   (true, dominates (r3, msg3))

      val () = Harness.section "recv: a send/recv round-trip is causal"
      (* Sender does a send; receiver's post-recv clock must be > the sent
         timestamp (the receive event happens-after the send). *)
      val sender0 = H.localEvent H.init 50
      val (ts, _) = H.send sender0 60
      val receiver0 = H.localEvent H.init 55
      val recvd = H.recv receiver0 ts 58
      val () = checkOrder "recv clock After sent timestamp"
                 (GREATER, H.compare recvd ts)
      val () = Harness.checkBool "recv clock >= sent timestamp"
                 (true, dominates (recvd, ts))
    in
      ()
    end
end
