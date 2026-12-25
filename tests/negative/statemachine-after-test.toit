// Copyright (C) 2026 Toit contributors.
// Use of this source code is governed by a Zero-Clause BSD license that can
// be found in the tests/LICENSE file.

statemachine Times:
  field := 0
  event -> none:

  initial state no-time:
    after: become no-time

  state positional:
    after ms: become no-time

  state unknown-unit:
    after --seconds=5: become no-time

  state no-value:
    after --ms: become no-time

  state typed:
    after --ms/int=5: become no-time

  state twice-the-unit:
    after --ms=5 --ms=6: become no-time

  state block:
    after [--ms]: become no-time

  state setter:
    after= value: become no-time

  state abstract-after:
    after --ms=5

  state returns:
    after --ms=5 -> int: return 5

  state two:
    after --ms=5: become no-time
    after --s=5: become no-time

  state field-called-after:
    after := 5

  state become-in-time:
    after --ms=(become no-time): event

  state waits-in-time:
    after --ms=(await: field == 1): event

  state unresolved:
    after --ms=unknown: event

  state wrong-type:
    after --ms="5": event

  state calls-after:
    event: after

statemachine Member:
  after --ms=5: return
  initial state only:

main:
  Times
  Member
