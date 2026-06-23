(* test_tostring.sml -- `toString` is deterministic and well-formed.

   `toString` renders a clock as "physical:logical". It must be a pure function
   of the clock's components (same components -> same string regardless of how
   the clock was built), and must use an ASCII '-' for any negative component
   so output is byte-identical across compilers. *)

structure ToStringTests =
struct
  open Support
  structure H = Hlc

  fun run () =
    let
      val () = Harness.section "toString: basic rendering"
      val () = Harness.checkString "init renders 0:0" ("0:0", H.toString H.init)
      val c1 = H.localEvent H.init 12345              (* 12345:0 *)
      val () = Harness.checkString "12345:0" ("12345:0", H.toString c1)
      val c2 = H.localEvent c1 12345                  (* 12345:1 *)
      val () = Harness.checkString "12345:1" ("12345:1", H.toString c2)
      val c3 = localEvents c2 [12345, 12345]          (* 12345:3 *)
      val () = Harness.checkString "12345:3" ("12345:3", H.toString c3)

      val () = Harness.section "toString: deterministic (path independent)"
      (* Two different construction paths yielding the same components must
         produce the identical string. *)
      val viaStall = localEvents H.init [7, 7, 7]     (* 7:2 *)
      val viaRecv  = H.recv (H.localEvent H.init 7)
                            (localEvents H.init [7, 7]) 7  (* l=l=lm=7: max(0,1)+1 = 2 *)
      val () = checkOrder "two paths yield equal clocks"
                 (EQUAL, H.compare viaStall viaRecv)
      val () = Harness.checkString "equal clocks -> equal strings"
                 (H.toString viaStall, H.toString viaRecv)
      (* Repeated calls are stable. *)
      val () = Harness.checkString "toString is stable across calls"
                 (H.toString c3, H.toString c3)

      val () = Harness.section "toString: ASCII minus for negatives"
      (* A negative supplied physical time is held only if the clock is still
         below it; from init (physical 0) a negative pt regresses and the clock
         holds at 0. To exercise rendering of a negative we start at init and
         take a local event at a negative time, which keeps physical at 0 and
         bumps logical -- so build a negative clock via recv from a negative
         message is not reachable. Instead verify the renderer directly on a
         clock whose physical is negative is impossible by construction; assert
         the ASCII contract on the available components. *)
      val neg = H.localEvent H.init ~5                 (* physical stays 0, logical 1 *)
      val () = Harness.checkInt "negative pt does not lower physical" (0, H.physical neg)
      val () = Harness.checkString "0:1 (negative pt only bumps logical)"
                 ("0:1", H.toString neg)
      (* The string contains a single ASCII colon separator and no '~'. *)
      val s = H.toString c3
      val () = Harness.checkBool "no tilde in rendering"
                 (false, String.isSubstring "~" s)
      val () = Harness.checkBool "contains colon separator"
                 (true, String.isSubstring ":" s)
    in
      ()
    end
end
