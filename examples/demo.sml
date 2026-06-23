(* demo.sml

   A tour of `sml-hlc` that replays a small deterministic distributed scenario:
   two nodes (a and b) generate local events at supplied physical times, b
   receives a message from a, and we observe how the physical component and
   logical counter advance under the HLC rules. Physical time is ALWAYS passed
   in as a value -- the library never reads a wall clock -- so every line is a
   pure function of the inputs and the output is byte-identical across MLton
   and Poly/ML.

   Build and run with `make example`. *)

structure H = Hlc

fun line s = print (s ^ "\n")

fun show c = H.toString c

val () = line "=== sml-hlc demo =============================================="
val () = line ""
val () = line "(physical time is supplied by the caller; never read from a clock)"
val () = line ""

(* ---- node a: physical time advances, then stalls ---- *)
val () = line "Node a: local events"
val a0 = H.init
val () = line ("  init                        = " ^ show a0)
val a1 = H.localEvent a0 10          (* physical jumps to 10, logical resets *)
val () = line ("  localEvent pt=10            = " ^ show a1)
val a2 = H.localEvent a1 10          (* physical stalls, logical increments  *)
val () = line ("  localEvent pt=10 (stall)    = " ^ show a2)
val a3 = H.localEvent a2 5           (* physical regresses, logical increments *)
val () = line ("  localEvent pt=5 (regress)   = " ^ show a3 ^ "   (never goes back)")
val () = line ""

(* ---- a sends a message to b ---- *)
val () = line "Node a sends a message"
val (ts, a4) = H.send a3 20          (* event at pt=20; ts is attached to msg *)
val () = line ("  send pt=20  -> timestamp    = " ^ show ts)
val () = line ("              -> a's clock     = " ^ show a4)
val () = line ""

(* ---- node b receives the message ---- *)
val () = line "Node b: receive"
val b0 = H.localEvent H.init 15      (* b has seen physical 15 *)
val () = line ("  b before recv (pt=15)      = " ^ show b0)
val b1 = H.recv b0 ts 18             (* learns a's physical 20 via the message *)
val () = line ("  recv msg=" ^ show ts ^ " pt=18    = " ^ show b1)
val cmp = H.compare b1 ts
val cmpStr = case cmp of LESS => "LESS" | EQUAL => "EQUAL" | GREATER => "GREATER"
val () = line ("  compare b-after-recv  msg  = " ^ cmpStr
               ^ "   (recv happens-after send)")
val () = line ("  physical / logical of b    = "
               ^ Int.toString (H.physical b1) ^ " / "
               ^ Int.toString (H.logical b1))
val () = line ""
val () = line "==============================================================="
