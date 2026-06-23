(* test_compare.sml -- the total order on (physical, logical).

   `compare a b` is lexicographic: compare the physical components first, and
   break ties on the logical counter. It is a TOTAL order (every pair of
   distinct clocks is ordered), unlike the partial order of vector clocks. We
   verify reflexivity, the physical-then-logical priority, and antisymmetry
   (compare a b and compare b a are duals). *)

structure CompareTests =
struct
  open Support
  structure H = Hlc

  fun run () =
    let
      val () = Harness.section "compare: reflexive / Equal"
      val () = checkOrder "init = init" (EQUAL, H.compare H.init H.init)
      val c = H.localEvent (H.localEvent H.init 10) 10   (* 10:1 *)
      val c' = H.localEvent (H.localEvent H.init 10) 10  (* 10:1, built again *)
      val () = checkOrder "identical clocks are EQUAL" (EQUAL, H.compare c c')

      val () = Harness.section "compare: physical component has priority"
      val lo = localEvents H.init [10, 10, 10, 10]   (* 10:3 (big logical) *)
      val hi = H.localEvent H.init 20                (* 20:0 (small logical) *)
      (* Despite lo's larger logical counter, hi wins on physical. *)
      val () = checkOrder "10:3 LESS 20:0 (physical priority)"
                 (LESS, H.compare lo hi)
      val () = checkOrder "20:0 GREATER 10:3 (physical priority)"
                 (GREATER, H.compare hi lo)

      val () = Harness.section "compare: logical breaks ties"
      val t0 = H.localEvent H.init 30                (* 30:0 *)
      val t1 = H.localEvent t0 30                    (* 30:1 *)
      val () = checkOrder "30:0 LESS 30:1" (LESS, H.compare t0 t1)
      val () = checkOrder "30:1 GREATER 30:0" (GREATER, H.compare t1 t0)

      val () = Harness.section "compare: antisymmetry (duals)"
      val a = localEvents H.init [5, 5, 12]          (* 12:0 *)
      val b = localEvents H.init [3, 7, 7]           (* 7:1  *)
      val () = checkOrder "compare a b = GREATER" (GREATER, H.compare a b)
      val () = checkOrder "compare b a = LESS (dual)" (LESS, H.compare b a)
      val () = checkOrder "compare a a = EQUAL" (EQUAL, H.compare a a)
    in
      ()
    end
end
