// Copyright (C) 2026 Toit contributors.
// Use of this source code is governed by a Zero-Clause BSD license that can
// be found in the tests/LICENSE file.

import expect show *
import monitor

class HttpError:
  status/int
  constructor .status:

class FatalError extends HttpError:
  constructor: super 500

main:
  test-match
  test-values
  test-uncaught
  test-control-flow
  test-definite-assignment
  test-finally
  test-nested
  test-unwinding-order
  test-traces
  test-deadline
  test-cancel
  test-names
  test-constructor
  test-lambdas

classify [block] -> string:
  try:
    block.call
  catch e/FatalError:
    return "fatal $e.status"
  catch e/HttpError if e.status == 404:
    return "not found"
  catch e/HttpError:
    return "http $e.status"
  catch e if e == "DEADLINE_EXCEEDED":
    return "timeout"
  catch e/string:
    return "string $e"
  catch:
    return "other"
  return "none"

test-match:
  expect-equals "none" (classify: null)
  expect-equals "fatal 500" (classify: throw FatalError)
  expect-equals "not found" (classify: throw (HttpError 404))
  expect-equals "http 503" (classify: throw (HttpError 503))
  expect-equals "timeout" (classify: throw "DEADLINE_EXCEEDED")
  expect-equals "string foo" (classify: throw "foo")
  expect-equals "other" (classify: throw 499)
  expect-equals "other" (classify: throw null)

// Both branches return. Nothing is needed after the statement.
parse x/string -> int?:
  try:
    return int.parse x
  catch e:
    return null

test-values:
  expect-equals 42 (parse "42")
  expect-equals null (parse "x")
  result := null
  try:
    result = 1
    throw "FOO"
    result = 2
  catch e:
    expect-equals "FOO" e
    e = "changed"
    expect-equals "changed" e
    result++
  expect-equals 2 result

failing-condition exception -> bool:
  throw "CONDITION"

test-uncaught:
  expect-throw "BAR":
    try:
      throw "BAR"
    catch e if e == "FOO":
      unreachable
  // An exception in the handler isn't caught by the same statement.
  expect-throw "SECOND":
    try:
      throw "FIRST"
    catch e if e == "FIRST":
      throw "SECOND"
    catch:
      unreachable
  // An exception in a condition replaces the original one.
  expect-throw "CONDITION":
    try:
      throw "FIRST"
    catch e if (failing-condition e):
      unreachable

loop-test -> List:
  log := []
  for i := 0; i < 10; i++:
    try:
      if i == 1: continue
      if i == 2: throw "continue"
      if i == 3: throw "log"
      if i == 5: throw "break"
      if i > 5: unreachable
      log.add i
    catch e if e == "continue":
      continue
    catch e if e == "break":
      break
    catch e:
      log.add e
    log.add -i
  while true:
    try:
      break
    catch e: unreachable
  return log

test-control-flow:
  expect-structural-equals [0, 0, "log", -3, 4, -4] loop-test
  // In a block.
  [1, 2].do:
    try:
      if it == 1: continue.do
      throw "x"
    catch e:
      expect-equals 2 it

test-definite-assignment:
  x/int := ?
  try:
    x = 1
  catch e:
    x = 2
  expect-equals 1 x
  y/int := ?
  try:
    y = int.parse "a"
  catch e:
    y = 2
  expect-equals 2 y

test-finally:
  log := []
  try:
    log.add 1
    throw "A"
  catch e:
    log.add e
  finally:
    log.add 2
  expect-structural-equals [1, "A", 2] log
  log.clear
  expect-throw "C":
    try:
      throw "B"
    catch e:
      log.add e
      throw "C"
    finally: | is-exception exception |
      log.add is-exception
      log.add exception.value
  expect-structural-equals ["B", true, "C"] log

test-nested:
  log := []
  try:
    try:
      throw "INNER"
    catch e if e == "OTHER":
      unreachable
    catch f/int:
      unreachable
    log.add "never"
  catch e:
    log.add e
    try:
      throw "AGAIN"
    catch f:
      log.add f
    log.add e
  expect-structural-equals ["INNER", "AGAIN", "INNER"] log

test-unwinding-order:
  log := []
  check := : | e | log.add "condition"; e == "X"
  try:
    try:
      throw "X"
    finally:
      log.add "finally"
  catch e if (check.call e):
    log.add "handler"
  // Without a surrounding 'try' the 'finally' blocks run first, as they are inside.
  expect-structural-equals ["finally", "condition", "handler"] log

test-traces:
  try:
    throw "WITH_TRACE"
  catch e trace:
    expect trace is ByteArray
  try:
    throw "WITH_TRACE"
  catch e/string trace if trace != null and e.size == 10:
    expect trace is ByteArray

test-deadline:
  // An expired deadline can't be ignored.
  expect-throw "DEADLINE_EXCEEDED":
    with-timeout --ms=10:
      try:
        sleep --ms=5_000
      catch e:
        unreachable
  try:
    with-timeout --ms=10: sleep --ms=5_000
  catch e if e == DEADLINE-EXCEEDED-ERROR:
    return
  unreachable

test-cancel:
  done := monitor.Latch
  started := monitor.Latch
  caught := false
  t := task::
    try:
      try:
        started.set null
        sleep --ms=10_000
      catch e:
        caught = true
    finally:
      critical-do: done.set null
  started.get
  t.cancel
  done.get
  expect-not caught

// 'catch' isn't reserved.
test-names:
  expect-equals "x" (catch: throw "x")
  e := catch: throw "y"
  expect-equals "y" e
  try:
    catch: throw "z"
  catch f:
    unreachable

class Config:
  value/int
  constructor text/string:
    try:
      value = int.parse text
    catch e:
      value = -1

  constructor.other text/string:
    value = parse_ text

  static parse_ text/string -> int:
    try: return int.parse text
    catch e: return -2

  add other/string -> int:
    try:
      return value + (int.parse other)
    catch e:
      return value

test-constructor:
  expect-equals 5 (Config "5").value
  expect-equals -1 (Config "x").value
  expect-equals -2 (Config.other "x").value
  expect-equals 7 ((Config "5").add "2")
  expect-equals 5 ((Config "5").add "z")

test-lambdas:
  lambdas := []
  [1, "2"].do: | x |
    try:
      throw x
    catch e/int:
      lambdas.add:: e + 1
    catch e/string trace if e.size == 1:
      lambdas.add:: "$e $(trace is ByteArray)"
  expect-equals 2 lambdas[0].call
  expect-equals "2 true" lambdas[1].call
