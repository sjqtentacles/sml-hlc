(* hlc.sml

   Implementation of `HLC`. A clock is a record-free pair `(l, c)` of the
   physical component and logical counter, both Basis `int`. Everything is a
   pure function of the clock value and a caller-supplied physical time: the
   library NEVER reads a wall clock, so results are deterministic and identical
   under MLton and Poly/ML.

   The update functions are direct transcriptions of the Kulkarni et al. rules
   (see hlc.sig). `compare` is the lexicographic order on `(l, c)`. `toString`
   uses `Int.fmt StringCvt.DEC` indirectly via a small helper that renders
   negatives with an ASCII '-' rather than SML's default '~'. *)

structure Hlc :> HLC =
struct
  (* Invariant: l >= 0 is the largest physical time observed; c >= 0 is the
     logical counter, reset to 0 whenever l strictly advances. *)
  type t = { l : int, c : int }

  val init : t = { l = 0, c = 0 }

  fun physical ({ l, ... } : t) = l
  fun logical  ({ c, ... } : t) = c

  (* Local event / send: l' = max(l, pt); c' = if l'=l then c+1 else 0. *)
  fun localEvent ({ l, c } : t) pt =
    let
      val l' = Int.max (l, pt)
    in
      if l' = l then { l = l', c = c + 1 } else { l = l', c = 0 }
    end

  fun send (clock : t) pt =
    let val clock' = localEvent clock pt
    in (clock', clock') end

  (* Receive: l' = max(l, lm, pt);
       c' = if l'=l=lm then max(c,cm)+1
            else if l'=l  then c+1
            else if l'=lm then cm+1
            else 0. *)
  fun recv ({ l, c } : t) ({ l = lm, c = cm } : t) pt =
    let
      val l' = Int.max (l, Int.max (lm, pt))
      val c' =
        if l' = l andalso l' = lm then Int.max (c, cm) + 1
        else if l' = l  then c + 1
        else if l' = lm then cm + 1
        else 0
    in
      { l = l', c = c' }
    end

  (* Lexicographic total order: physical first, then logical. *)
  fun compare ({ l = la, c = ca } : t) ({ l = lb, c = cb } : t) =
    case Int.compare (la, lb) of
        EQUAL => Int.compare (ca, cb)
      | other => other

  (* Render an int with an ASCII '-' for negatives (SML's `Int.toString` emits
     '~'); the rest of the digits are ASCII already. *)
  fun intStr n =
    if n < 0 then "-" ^ Int.toString (~n) else Int.toString n

  fun toString ({ l, c } : t) = intStr l ^ ":" ^ intStr c
end
