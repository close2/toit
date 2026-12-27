// Copyright (C) 2026 Toit contributors.
// Use of this source code is governed by a Zero-Clause BSD license that can
// be found in the tests/LICENSE file.

import expect show *
import monitor

/**
Tests calls that the compiler can turn into static calls or field accesses, because of
  the types that can reach them. Also tests calls where that would be wrong.
*/

interface Shape:
  area -> int
  grow by/int -> none

class Square implements Shape:
  side/int := ?
  constructor .side:
  area -> int: return side * side
  grow by/int -> none: side += by

class Rectangle implements Shape:
  a/int := ?
  b/int
  constructor .a .b:
  area -> int: return a * b
  grow by/int -> none: a += by

area-of-one shape: return shape.area
area-of-two shape: return shape.area
area-of-null shape: return shape.area
area-of-other x: return x.area
area-if x:
  if x: return x.area
  return -1

test-targets:
  expect-equals 9 (area-of-one (Square 3))
  expect-equals 9 (area-of-two (Square 3))
  expect-equals 8 (area-of-two (Rectangle 2 4))
  expect-equals 9 (area-of-null (Square 3))
  expect-throw "LOOKUP_FAILED": area-of-null null
  expect-equals 9 (area-of-other (Square 3))
  expect-throw "LOOKUP_FAILED": area-of-other "str"
  expect-throw "LOOKUP_FAILED": area-of-other 5
  expect-equals 9 (area-if (Square 3))
  expect-equals -1 (area-if null)

class Base:
  foo -> string: return "Base.foo"
  bar -> string: return "Base.bar $foo"
class Sub extends Base:
  foo -> string: return "Sub.foo"
class SubSub extends Sub:
  bar -> string: return "SubSub.bar $super"

call-foo x: return x.foo
call-bar x: return x.bar

test-inheritance:
  expect-equals "Base.foo" (call-foo Base)
  expect-equals "Sub.foo" (call-foo Sub)
  expect-equals "Sub.foo" (call-foo SubSub)
  expect-equals "Base.bar Base.foo" (call-bar Base)
  expect-equals "Base.bar Sub.foo" (call-bar Sub)
  expect-equals "SubSub.bar Base.bar Sub.foo" (call-bar SubSub)

mixin Counter:
  count := 0
  increment -> int:
    count++
    return count
class WithMixin1 extends Object with Counter:
  field-before := "x"
class WithMixin2 extends Base with Counter:
  other := "y"

increment x: return x.increment
count x: return x.count
increment-one x: return x.increment

test-mixins:
  a := WithMixin1
  b := WithMixin2
  expect-equals 1 (increment a)
  expect-equals 2 (increment a)
  expect-equals 1 (increment b)
  expect-equals 2 (count a)
  expect-equals 1 (count b)
  expect-equals 3 (increment-one a)
  a.count = 10
  expect-equals 10 (count a)
  expect-equals "x" a.field-before
  expect-equals "y" b.other

log := null

class Vector:
  x/int
  constructor .x:
  operator + other/Vector: return Vector (x + other.x)
  operator - -> Vector: return Vector -x
  operator [] i/int: return x + i
  operator []= i/int value: log = "$i=$value"
  operator < other/Vector: return x < other.x
  operator == other: return other is Vector and x == other.x
  size: return 499

test-operators:
  plus := : | a b | a + b
  a/any := Vector 1
  b/any := Vector 2
  expect-equals 3 (a + b).x
  expect-equals -1 (-a).x
  expect-equals 6 a[5]
  a[1] = 2
  expect-equals "1=2" log
  expect a < b
  expect-not b < a
  expect a == (Vector 1)
  expect-not a == null
  expect-not null == a
  expect-equals 499 a.size
  // The arguments are checked in the operator.
  expect-throw "AS_CHECK_FAILED": a + 1
  expect-equals 3 (plus.call 1 2)
  expect-equals 3 (plus.call a b).x

class Typed:
  value/int := 0
  final-value/int ::= 1

set-value x value: x.value = value
set-final x value: x.final-value = value

// The checks of a setter are still done.
test-setters:
  typed := Typed
  set-value typed 5
  expect-equals 5 typed.value
  expect-throw "AS_CHECK_FAILED": set-value typed "str"
  expect-equals 5 typed.value
  expect-throw "FINAL_FIELD_ASSIGNMENT_FAILED": set-final typed 5

monitor Box:
  value_ := null
  is-set := false
  set value:
    value_ = value
    is-set = true
  get:
    await: is-set
    return value_

get-from box: return box.get

test-monitor:
  box := Box
  task:: box.set 499
  expect-equals 499 (get-from box)

class Blocks:
  each [block]:
    3.repeat: block.call it
  with-named --name/string --optional/int=5: return "$name $optional"

each-until x:
  x.each: if it == 1: return it
  return null

test-arguments:
  x/any := Blocks
  expect-equals 1 (each-until x)
  sum := 0
  x.each: sum += it
  expect-equals 3 sum
  expect-equals "a 5" (x.with-named --name="a")
  expect-equals "a 6" (x.with-named --name="a" --optional=6)
  expect-throw "LOOKUP_FAILED": x.with-named --other="a"

// The class is only allocated after the call was already used with others.
class Late:
  foo -> string: return "Late.foo"

late-target x: return x.foo

test-late:
  receivers := [:: Base, :: Sub, :: Late]
  expected := ["Base.foo", "Sub.foo", "Late.foo"]
  receivers.size.repeat: expect-equals expected[it] (late-target receivers[it].call)

test-lambda:
  x/any := Square 5
  f := :: x.area
  expect-equals 25 f.call
  x = Rectangle 1 2
  expect-equals 2 f.call
  x = null
  expect-throw "LOOKUP_FAILED": f.call

main:
  test-targets
  test-inheritance
  test-mixins
  test-operators
  test-setters
  test-monitor
  test-arguments
  test-late
  test-lambda
