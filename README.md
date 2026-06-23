# sml-hlc

[![CI](https://github.com/sjqtentacles/sml-hlc/actions/workflows/ci.yml/badge.svg)](https://github.com/sjqtentacles/sml-hlc/actions/workflows/ci.yml)

Hybrid Logical Clocks (HLC) for distributed systems, in pure Standard ML.
An HLC timestamp pairs a **physical** component with a **logical** counter,
following Kulkarni, Demirbas, Madappa, Avva & Leone, *"Logical Physical
Clocks"* (OPODIS 2014). The physical component tracks the largest physical
time the node has ever observed (its own or learned from a message), and the
logical counter disambiguates events sharing a physical component — so the
pair `(physical, logical)` is a **total order** consistent with causality.
Complements [`sml-vectorclock`](https://github.com/sjqtentacles/sml-vectorclock)
and [`sml-crdt`](https://github.com/sjqtentacles/sml-crdt).

**Physical time is an input, not read from a clock.** The library *never*
reads a wall clock: the current physical time is always supplied by the caller
as an `int` argument to `localEvent`, `send`, and `recv`. The library only
ever maxes the supplied value into the clock. This keeps the structure
**pure** and **deterministic** — no FFI, no IO, no wall-clock, no randomness,
no threads, and no external dependencies — so it behaves byte-identically
under both [MLton](http://mlton.org/) and [Poly/ML](https://www.polyml.org/).

## Status

- 107 assertions, green on MLton and Poly/ML.
- Basis-library only; no vendored dependencies (Layout A, standalone).
- Pure: no FFI, IO, clock, randomness, or threads. Physical time is always a
  caller-supplied argument, so every output is deterministic.

## Install

With [`smlpkg`](https://github.com/diku-dk/smlpkg):

```
smlpkg add github.com/sjqtentacles/sml-hlc
smlpkg sync
```

Include the MLB from your own:

```
local
  $(SML_LIB)/basis/basis.mlb
  lib/github.com/sjqtentacles/sml-hlc/... (via smlpkg)
in
  ...
end
```

This brings the opaque `structure Hlc` into scope.

## Quick start

```sml
val c0 = Hlc.init                          (* 0:0 *)

(* A local event at supplied physical time 10 (you provide the time). *)
val c1 = Hlc.localEvent c0 10              (* 10:0  physical jumps, logical resets *)
val c2 = Hlc.localEvent c1 10              (* 10:1  physical stalls, logical bumps  *)
val c3 = Hlc.localEvent c2 5               (* 10:2  physical never regresses        *)

(* Sending a message: attach the timestamp, keep the new local clock. *)
val (ts, c4) = Hlc.send c3 20              (* ts = 20:0 = c4 *)

(* Receiving a message carrying clock `ts` at supplied local physical time 18. *)
val b0 = Hlc.localEvent Hlc.init 15        (* 15:0 *)
val b1 = Hlc.recv b0 ts 18                 (* 20:1  learns sender's physical 20 *)

val ord = Hlc.compare b1 ts                (* GREATER: recv happens-after send  *)
val () = print (Hlc.toString b1)           (* "20:1" *)
```

## API (`signature HLC`)

```sml
type t   (* an HLC timestamp: physical component + logical counter *)

val init       : t                         (* the initial clock, 0:0            *)
val localEvent : t -> int -> t             (* local event at supplied phys time *)
val send       : t -> int -> t * t         (* (timestamp to attach, new clock)  *)
val recv       : t -> t -> int -> t         (* recv(local, msg, supplied time)   *)
val compare    : t -> t -> order           (* total order on (physical,logical) *)
val physical   : t -> int                  (* physical component                *)
val logical    : t -> int                  (* logical counter                   *)
val toString   : t -> string               (* "physical:logical", ASCII '-'     *)
```

### Update rules (Kulkarni et al.)

With supplied physical time `pt`:

- **`localEvent` / `send`** (a local event):
  - `l' = max(l, pt)`
  - `c' = if l' = l then c + 1 else 0`
- **`recv`** with message clock `(lm, cm)` and local physical time `pt`:
  - `l' = max(l, lm, pt)`
  - `c' = if l' = l = lm  then max(c, cm) + 1`
  - &nbsp;&nbsp;&nbsp;&nbsp;`else if l' = l   then c + 1`
  - &nbsp;&nbsp;&nbsp;&nbsp;`else if l' = lm  then cm + 1`
  - &nbsp;&nbsp;&nbsp;&nbsp;`else 0`

### Properties

- **Monotonic**: `l` only ever moves to a max and `c` only resets when `l`
  strictly advances, so every event yields a clock strictly **greater** than
  its predecessor under `compare` — even if the supplied physical time stalls,
  regresses, or oscillates. The clock never goes backwards.
- **Logical-counter advance on stall**: when the supplied physical time does
  not advance, the physical component holds and the logical counter increments.
- **Receive dominance**: `recv c msg pt` produces a clock that is `>=` **both**
  `c` and `msg` under `compare`.
- **Bounded drift**: `physical c` never exceeds the largest physical time ever
  supplied to the node.
- **Total order**: `compare` is lexicographic on `(physical, logical)` — the
  physical component first, then the logical counter — so any two distinct
  clocks are ordered (unlike the partial order of vector clocks).
- **Deterministic `toString`**: a pure function of the components, identical
  across construction paths and compilers; negatives render with an ASCII `-`.

## Build & test

```
make test        # MLton
make test-poly   # Poly/ML
make all-tests   # both
make example     # build + run examples/demo.sml
make clean
```

Both compilers run the same strict-TDD suite (107 assertions, written before
the implementation). It pins: the local-event/send rule (physical advance
resets the logical counter, stall/regress increments it); the four branches of
the receive rule and the guarantee that a receive dominates both the local and
message clocks; the total order of `compare` (physical priority, logical
tie-break, antisymmetry); monotonicity under rising, stalled, regressing, and
oscillating physical time, plus the bounded-drift bound; and a deterministic,
ASCII, path-independent `toString`.

## Example

`make example` replays a small deterministic scenario — local events with a
stalling and regressing physical time, a send, and a receive — with output
that is byte-identical under MLton and Poly/ML:

```
=== sml-hlc demo ==============================================

(physical time is supplied by the caller; never read from a clock)

Node a: local events
  init                        = 0:0
  localEvent pt=10            = 10:0
  localEvent pt=10 (stall)    = 10:1
  localEvent pt=5 (regress)   = 10:2   (never goes back)

Node a sends a message
  send pt=20  -> timestamp    = 20:0
              -> a's clock     = 20:0

Node b: receive
  b before recv (pt=15)      = 15:0
  recv msg=20:0 pt=18    = 20:1
  compare b-after-recv  msg  = GREATER   (recv happens-after send)
  physical / logical of b    = 20 / 1

===============================================================
```

## Portability

- Counters are Basis `int`. Under MLton the default `Int` is 31/32-bit, so keep
  supplied physical times within `Int` range — a millisecond epoch fits
  comfortably (and you can always rebase your time source). Document the bound
  if you push larger values.
- `toString` renders negatives with an ASCII `-` (not SML's `~`), so output is
  byte-identical across compilers.

### Poly/ML note

CI builds Poly/ML 5.9.1 from source rather than using the Ubuntu package
(Poly/ML 5.7.1), whose X86 code generator crashes (`asGenReg raised while
compiling`) on some code. See `.github/workflows/ci.yml`.

## License

MIT — see [LICENSE](LICENSE).
