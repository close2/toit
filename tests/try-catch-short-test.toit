// Copyright (C) 2026 Toit contributors.
// Use of this source code is governed by a Zero-Clause BSD license that can
// be found in the tests/LICENSE file.

import expect show *

/**
Tests `catch` clauses of methods, and `catch` as fallback of an expression.
*/

log := []

parse text/string -> int?:
  return int.parse text
catch e if e is string:
  log.add text
  return null
catch e/int trace:
  return e

one-line x: return x.no-such-method
catch: return "caught"

with-finally x -> int:
  if x < 0: throw "NEGATIVE"
  return x
catch e:
  return -1
finally:
  log.add "finally $x"

only-finally x:
  if x: throw "X"
finally:
  log.add "only-finally"

class A:
  field := 0
  // Methods with the name `catch` still work.
  foo x -> string:
    field = 1
    throw x
  catch e/string:
    return "$e $field"

  bar -> int:
    [1, 2].do: if it == 2: return it
    throw "UNREACHABLE"
  catch:
    return 0

class B:
  catch [block]:
    return block.call
  catch --named:
    return named

test-methods:
  log.clear
  expect-equals 5 (parse "5")
  expect-null (parse "x")
  expect-equals ["x"] log
  expect-equals "caught" (one-line 3)
  log.clear
  expect-equals 3 (with-finally 3)
  expect-equals -1 (with-finally -3)
  only-finally false
  expect-throw "X": only-finally true
  expect-equals ["finally 3", "finally -3", "only-finally", "only-finally"] log
  a := A
  expect-equals "E 1" (a.foo "E")
  expect-throw 5: a.foo 5
  expect-equals 2 a.bar
  expect-equals 7 ((B).catch: 7)
  expect-equals 8 ((B).catch --named=8)

default-of text -> int: return int.parse text catch: 0

next list/List:
  sum := 0
  list.do: | text |
    value := int.parse text catch: continue.do
    sum += value
  return sum

leave text:
  value := int.parse text catch e: return "left $(e is string)"
  return value

test-expressions:
  expect-equals 12 (default-of "12")
  expect-equals 0 (default-of "x")
  x := int.parse "3" catch: 4
  expect-equals 3 x
  x = int.parse "y" catch: 4
  expect-equals 4 x
  // It has the lowest precedence.
  x = 1 + (int.parse "y") catch: 4
  expect-equals 4 x
  x = 1 + (int.parse "y" catch: 4)
  expect-equals 5 x
  b := false or (int.parse "x") == 1 catch: 7
  expect-equals 7 b
  // Type and condition.
  x = throw 5 catch e/int: e + 1
  expect-equals 6 x
  x = throw "a" catch e if e == "a": 9
  expect-equals 9 x
  expect-throw "b":
    x = throw "b" catch e if e == "a": 9
  // Several lines.
  x = int.parse "z" catch e/string:
    log.add e
    10
  expect-equals 10 x
  expect-equals 11 (next ["5", "x", "6"])
  expect-equals 3 (leave "3")
  expect-equals "left true" (leave "x")
  list := [int.parse "x" catch: 1, int.parse "2" catch: 1]
  expect-equals [1, 2] list
  // As a statement.
  log.clear
  only-finally true catch e: log.add e
  expect-equals ["only-finally", "X"] log
  // As before: the function `catch`.
  y := catch: throw "z"
  expect-equals "z" y
  z := [1].any: (int.parse "k" catch: it) == 1
  expect z

main:
  test-methods
  test-expressions
