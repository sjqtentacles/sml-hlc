(* hlc.sig

   Hybrid Logical Clocks (HLC), after Kulkarni, Demirbas, Madappa, Avva &
   Leone, "Logical Physical Clocks" (OPODIS 2014). An HLC timestamp pairs a
   *physical* component `l` with a *logical* counter `c`. The physical
   component tracks the largest physical time the node has ever observed (its
   own or learned from a message), and the logical counter disambiguates
   events that share a physical component, so that the pair `(l, c)` is a total
   order consistent with causality.

   Purity: this library NEVER reads a wall clock. The current physical time is
   always supplied by the caller as an `int` argument to `localEvent`, `send`,
   and `recv`. That keeps the structure pure and deterministic -- no FFI, no
   IO, no clock, no randomness, no threads -- so it behaves byte-identically
   under MLton and Poly/ML. The caller is responsible for sourcing physical
   time; the library only ever maxes the supplied value into the clock, never
   reads it itself.

   Update rules (with supplied physical time `pt`):
     - localEvent / send (a local event):
         l' = max(l, pt)
         c' = if l' = l then c + 1 else 0
     - recv (message clock (lm, cm), local physical time pt):
         l' = max(l, lm, pt)
         c' = if l' = l andalso l' = lm then max(c, cm) + 1
              else if l' = l  then c + 1
              else if l' = lm then cm + 1
              else 0
     - if the counter would pass `maxLogical`, the result is (l' + 1, 0)
       instead, which is still greater than every input.

   Monotonicity: because `l` only ever moves to a max and `c` only resets when
   `l` strictly advances, the clock never goes backwards under `compare`, even
   if the supplied physical time stalls or regresses.

   Drift: `physical c` is the largest of 0, the physical times supplied and the
   physical components of the messages received (plus at most 1 for each time
   the counter filled up). This is NOT a bound on how far the clock runs ahead of
   local time: `recv` accepts any message, so one stamp from a node whose clock
   is far in the future moves this clock there, and it stays there until local
   time catches up. A caller that needs a bound must compare `physical msg` with
   its own time before calling `recv`.

   Portability: both components are Basis `int`, which is 32-bit under MLton by
   default: the largest physical time is then 2147483647. An epoch in seconds
   fits until January 2038, but one in MILLISECONDS DOES NOT FIT (2147483647 ms
   is under 25 days). Under MLton, supply seconds, or milliseconds since a
   recent start point, or compile with `-default-type int64`; Poly/ML's `int`
   holds a millisecond epoch. `toString` renders negatives with an ASCII '-'. *)

signature HLC =
sig
  (* An HLC timestamp: a physical component paired with a logical counter. *)
  type t

  (* The largest value of the logical counter, 2147483647 in `Hlc`: the same on
     every compiler. *)
  val maxLogical : int

  (* The initial clock: physical 0, logical 0. *)
  val init : t

  (* `localEvent c pt` advances the clock for a local event observed at
     supplied physical time `pt`, per the HLC local-event rule. This and
     the functions below raise `Overflow` in one case: the counter is full and
     the physical component is already the largest `int`. *)
  val localEvent : t -> int -> t

  (* `send c pt` is a local event that also produces a timestamp to attach to
     an outgoing message. The two components of the result are identical: the
     first is the timestamp to send, the second is the node's new local clock
     (after the send event). *)
  val send : t -> int -> t * t

  (* `recv c msg pt` updates the local clock `c` on receiving a message
     carrying clock `msg`, observed at supplied local physical time `pt`, per
     the HLC receive rule. The result dominates both `c` and `msg` under
     `compare`. *)
  val recv : t -> t -> int -> t

  (* Total order on `(physical, logical)`: compares the physical component
     first, then the logical counter. *)
  val compare : t -> t -> order

  (* The physical component of the clock. *)
  val physical : t -> int

  (* The logical counter of the clock. *)
  val logical : t -> int

  (* A deterministic textual rendering, e.g. "12345:3" for physical 12345,
     logical 3. Negatives use an ASCII '-'. *)
  val toString : t -> string
end
