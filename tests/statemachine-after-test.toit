// Copyright (C) 2026 Toit contributors.
// Use of this source code is governed by a Zero-Clause BSD license that can
// be found in the tests/LICENSE file.

import expect show *

/**
Tests `after` in the states of statemachines.

The machine can be busy. The tests thus only rely on the order of the timers, and on
  times that are too short, never on times that are too long.
*/

log/List := []

main:
  with-timeout --ms=30_000:
    test-after
    test-left-before
    test-runs-once
    test-outer-state
    test-time-is-computed-after-enter
    test-units
    test-become-in-enter
    test-failing-enter
    test-failing-time
    test-restart
    test-all-hooks
    test-calls-machine
    test-waits-for-event
    test-state-left-while-waiting
    test-slow-after
    test-many-timers
    test-await-in-after
    test-left-while-after-waits
    test-initial-failure
    test-no-timer-left
  expect log.is-empty

check-log expected/List:
  expect-equals expected log
  log.clear

wait-until [condition]:
  while not condition.call: sleep --ms=1

statemachine Light:
  name -> string: return "?"
  is-on -> bool: return false
  toggle -> none:

  initial state off:
    name: return "off"
    toggle: become on

  state on:
    name: return "on"
    is-on: return true
    toggle: become off
    after --ms=20:
      log.add "after"
      become off

test-after:
  machine := Light
  start := Time.monotonic-us
  machine.toggle
  expect machine.is-on
  machine.await: not machine.is-on
  expect Time.monotonic-us - start >= 20_000
  check-log ["after"]
  // The timer starts again when the state is entered again.
  start = Time.monotonic-us
  machine.toggle
  machine.await: not machine.is-on
  expect Time.monotonic-us - start >= 20_000
  check-log ["after"]

test-left-before:
  machine := Light
  machine.toggle
  machine.toggle
  expect-equals "off" machine.name
  // The timer of the state that was left must not change anything.
  sleep --ms=40
  expect-equals "off" machine.name
  machine.toggle
  expect machine.is-on
  sleep --ms=5
  // Only the new timer counts, and it isn't done yet.
  check-log []
  machine.await: not machine.is-on
  check-log ["after"]

statemachine Once:
  count := 0
  initial state waiting:
    after --ms=2: count++

test-runs-once:
  machine := Once
  machine.await: machine.count > 0
  sleep --ms=10
  expect-equals 1 machine.count

statemachine Outer:
  name -> string: return "done"
  toggle -> none:

  initial state connecting:
    enter: log.add "enter connecting"
    leave: log.add "leave connecting"
    after --ms=30: become failed

    initial state first:
      name: return "first"
      toggle: become second
      leave: log.add "leave first"

    state second:
      name: return "second"
      toggle: become first
      leave: log.add "leave second"
      // Later than the timer of the outer state.
      after --s=3600: throw "UNREACHABLE"

  state failed:
    name: return "failed"
    enter: log.add "enter failed"

test-outer-state:
  machine := Outer
  start := Time.monotonic-us
  // The changes between the inner states don't restart the timer of the outer state.
  while machine.name != "failed":
    machine.toggle
    sleep --ms=1
  expect Time.monotonic-us - start >= 30_000
  expect-equals "enter connecting" log.first
  last := log[log.size - 3..]
  expect (last[0] == "leave first" or last[0] == "leave second")
  expect-equals ["leave connecting", "enter failed"] last[1..]
  expect-equals 1 (log.filter: it == "enter connecting").size
  log.clear

statemachine Backoff:
  retries := 0
  times/List := []
  is-done -> bool: return false
  first-delay/int ::= ?

  initial state starting:
    enter: become waiting first-delay

  state waiting delay/int:
    started := 0
    enter:
      retries++
      started = Time.monotonic-us
    // Uses a field of the machine that `enter` has changed, a parameter of the state,
    //   and a method of the machine.
    after --ms=(scaled delay):
      times.add Time.monotonic-us - started
      if retries == 3: become done
      else: become waiting delay

  state done:
    is-done: return true

  scaled delay/int -> int:
    return delay * retries

  constructor .first-delay:

test-time-is-computed-after-enter:
  machine := Backoff 5
  machine.await: machine.is-done
  expect-equals 3 machine.times.size
  3.repeat: expect machine.times[it] >= 5_000 * (it + 1)

statemachine Units:
  name -> string: return "?"
  next -> none:

  initial state micro:
    name: return "micro"
    after --us=1500: become combined

  state combined:
    name: return "combined"
    started := Time.monotonic-us
    after --ms=3 --us=500 --s=0:
      log.add Time.monotonic-us - started
      become hours

  state hours:
    name: return "hours"
    after --h=2 --m=30: throw "UNREACHABLE"
    next: become minutes

  state minutes:
    name: return "minutes"
    after --m=1: throw "UNREACHABLE"
    next: become seconds

  state seconds:
    name: return "seconds"
    after --s=2: throw "UNREACHABLE"
    next: become negative

  state negative:
    name: return "negative"
    // Ends as soon as the event is done.
    after --ms=-5: become done

  state done:
    name: return "done"

test-units:
  machine := Units
  machine.await: machine.name == "hours"
  expect-equals 1 log.size
  expect log.first >= 3_500
  log.clear
  machine.next
  expect-equals "minutes" machine.name
  machine.next
  expect-equals "seconds" machine.name
  machine.next
  expect-equals "negative" machine.name
  machine.await: machine.name == "done"

statemachine Passing:
  name -> string: return "?"
  go -> none:

  initial state idle:
    name: return "idle"
    go: become passed

  state passed:
    // The state is left immediately, so its timer never starts.
    enter: become target
    leave: log.add "leave passed"
    after --us=0: throw "UNREACHABLE"

  state target:
    name: return "target"

test-become-in-enter:
  machine := Passing
  machine.go
  expect-equals "target" machine.name
  check-log ["leave passed"]
  sleep --ms=5
  expect-equals "target" machine.name

statemachine FailingEnter:
  name -> string: return "?"
  go -> none:

  initial state idle:
    name: return "idle"
    go: become broken

  state broken:
    name: return "broken"
    enter: throw "enter failed"
    after --ms=2: become idle

test-failing-enter:
  machine := FailingEnter
  expect-throw "enter failed": machine.go
  // The machine is in the state, and thus its timer is active.
  expect-equals "broken" machine.name
  machine.await: machine.name == "idle"

statemachine FailingTime:
  name -> string: return "?"
  go -> none:
  delay := null

  initial state idle:
    name: return "idle"
    go: become broken

  state broken:
    name: return "broken"
    after --ms=delay: throw "UNREACHABLE"
    go: become idle

test-failing-time:
  machine := FailingTime
  // The time can't be computed.
  expect-throw "LOOKUP_FAILED": machine.go
  // The state has changed, but there is no timer.
  expect-equals "broken" machine.name
  machine.go
  expect-equals "idle" machine.name
  // The time isn't an integer.
  machine.delay = 0.5
  expect-throw "AS_CHECK_FAILED": machine.go
  machine.go
  expect-equals "idle" machine.name

statemachine Restart:
  count := 0
  kick -> none:

  initial state watching:
    kick: become watching
    after --ms=20: count++

test-restart:
  machine := Restart
  start := Time.monotonic-us
  // Entering the state again restarts the timer, as it is a new state.
  while Time.monotonic-us - start < 60_000:
    machine.kick
    sleep --ms=1
  expect-equals 0 machine.count
  machine.await: machine.count == 1

statemachine AllHooks:
  name -> string: return "?"
  go -> none:
  ticks := 0

  initial state idle:
    name: return "idle"
    go: become busy

  state busy:
    name: return "busy"
    enter: log.add "enter"
    leave: log.add "leave"
    run:
      try:
        while true:
          ticks++
          sleep --ms=1
      finally:
        log.add "run canceled"
    after --ms=10:
      log.add "after"
      become idle

test-all-hooks:
  machine := AllHooks
  machine.go
  machine.await: machine.name == "idle"
  check-log ["enter", "after", "run canceled", "leave"]
  expect machine.ticks > 0
  // Leaving the state stops the timer, also if the state has `leave`.
  machine.go
  machine.go
  check-log ["enter"]
  machine.await: machine.name == "idle"
  check-log ["after", "run canceled", "leave"]

statemachine Calls:
  count := 0
  name -> string: return "?"
  increment -> int: return ++count
  finish -> none:

  initial state counting:
    name: return "counting"
    local -> int: return increment + 10
    after --ms=1:
      // Calls of the machine are part of the event.
      expect-equals 11 local
      expect-equals 2 increment
      finish
      // The state only changes at the end of the event.
      expect-equals "counting" name
      count = 100
    finish: become finished

  state finished:
    name: return "finished"

test-calls-machine:
  machine := Calls
  machine.await: machine.name == "finished"
  expect-equals 100 machine.count

statemachine Slow:
  name -> string: return "?"
  work [block] -> none: block.call
  leave-state -> none:

  initial state waiting:
    name: return "waiting"
    after --ms=5:
      log.add "after"
      become done
    leave-state: become left

  state done:
    name: return "done"

  state left:
    name: return "left"

test-waits-for-event:
  machine := Slow
  machine.work:
    // The timer ends during this event, and has to wait.
    sleep --ms=20
    check-log []
  machine.await: machine.name == "done"
  check-log ["after"]

test-state-left-while-waiting:
  machine := Slow
  machine.work:
    sleep --ms=20
    // The code of `after` waits for this event, which leaves the state.
    machine.leave-state
  expect-equals "left" machine.name
  sleep --ms=5
  expect-equals "left" machine.name
  check-log []

statemachine SlowAfter:
  is-done -> bool: return false
  delay/int ::= ?
  other/SlowAfter? := null
  initial state waiting:
    after --ms=delay:
      log.add "start $delay"
      // Other timers don't have to wait for this code.
      if other: wait-until: other.is-done
      log.add "end $delay"
      become done
  state done:
    is-done: return true
  constructor .delay:

test-slow-after:
  first := SlowAfter 1
  second := SlowAfter 5
  first.other = second
  first.await: first.is-done
  check-log ["start 1", "start 5", "end 5", "end 1"]

statemachine Numbered:
  fired/List ::= ?
  id/int ::= ?
  deadline/int ::= ?
  name -> string: return "?"
  cancel -> none:

  initial state waiting:
    name: return "waiting"
    after --us=(deadline - Time.monotonic-us): become done
    cancel: become canceled

  state done:
    name: return "done"
    enter: fired.add id

  state canceled:
    name: return "canceled"

  constructor .id .deadline .fired:

test-many-timers:
  set-random-seed "statemachine-after"
  fired := []
  deadlines := []
  machines := []
  // Every machine has a different time, so that the order is known.
  start := Time.monotonic-us + 500_000
  200.repeat: deadlines.add start + it * 2_000
  200.repeat:
    other := random 200
    deadline := deadlines[it]
    deadlines[it] = deadlines[other]
    deadlines[other] = deadline
  200.repeat: machines.add (Numbered it deadlines[it] fired)
  80.repeat: machines[random 200].cancel
  expected := []
  // On a busy machine, a timer might have ended before it was canceled.
  200.repeat: if machines[it].name != "canceled": expected.add it
  expect expected.size >= 120
  expected.sort --in-place: | a b | deadlines[a].compare-to deadlines[b]
  with-timeout --ms=20_000: wait-until: fired.size == expected.size
  expect-equals expected fired
  sleep --ms=10
  expect-equals expected.size fired.size

statemachine Awaits:
  value := 0
  name -> string: return "?"
  initial state waiting:
    name: return "waiting"
    after --ms=1:
      // Other events are handled while the code waits.
      await: value == 1
      become done
  state done:
    name: return "done"

test-await-in-after:
  machine := Awaits
  sleep --ms=10
  expect-equals "waiting" machine.name
  machine.value = 1
  machine.await: machine.name == "done"

statemachine LeftWhileWaiting:
  value := 0
  name -> string: return "?"
  go -> none:
  initial state waiting:
    name: return "waiting"
    after --ms=1:
      try:
        log.add "waiting"
        await: value == 1
        log.add "unreachable"
      finally:
        log.add "cleanup"
    go: become done
  state done:
    name: return "done"

test-left-while-after-waits:
  machine := LeftWhileWaiting
  wait-until: log.size == 1
  // The state is left while the code of `after` waits. The code ends there.
  machine.go
  wait-until: log.size == 2
  check-log ["waiting", "cleanup"]
  machine.value = 1
  sleep --ms=5
  expect-equals "done" machine.name

statemachine FailingStart:
  initial state outer:
    leave: log.add "leave outer"
    after --ms=1: throw "UNREACHABLE"

    initial state inner:
      enter: throw "start failed"
      after --ms=1: throw "UNREACHABLE"

test-initial-failure:
  expect-throw "start failed": FailingStart
  check-log ["leave outer"]
  // The machine isn't usable, so its timers must be gone.
  sleep --ms=10

statemachine Forever:
  stop -> none:
  initial state waiting:
    after --h=1: throw "UNREACHABLE"
    stop: become stopped
  state stopped:

test-no-timer-left:
  machine := Forever
  // Without a timer, there is no task that keeps the program alive. Otherwise, this
  //   test wouldn't end.
  machine.stop
