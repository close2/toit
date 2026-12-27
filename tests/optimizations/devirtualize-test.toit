// Copyright (C) 2026 Toit contributors.
// Use of this source code is governed by a Zero-Clause BSD license that can
// be found in the tests/LICENSE file.

/**
Tests that virtual calls become static ones, if the propagated types show that
  there is only one target.
*/

import .utils
import ...tools.snapshot show *
import expect show *

SOURCE ::= """
  interface Shape:
    area -> int

  class Square implements Shape:
    side/int := ?
    constructor .side:
    area -> int:
      print "area"
      return side * side
    operator + other: return "plus"
    operator == other: return true

  // Never instantiated.
  class Circle implements Shape:
    area -> int: return 3

  class A:
    foo: print "A.foo"
    bar: print "A.bar"
  class B extends A:
    foo: print "B.foo"
  class C extends A:

  one-implementation shape/Shape: return shape.area
  untyped x: return x.area
  untyped-field x: return x.side
  user-operator x: return x + 1
  equals x: return x == 1
  nullable x: return x.area
  after-check x:
    if x: return x.area
    return null
  two-targets x: return x.foo
  same-target x: return x.bar
  missing x: return x.area
  number x: return x + 1

  main:
    one-implementation (Square 1)
    untyped (Square 1)
    untyped-field (Square 1)
    user-operator (Square 1)
    equals (Square 1)
    [Square 1, null].do: | x | catch: nullable x
    after-check (Square 1)
    after-check null
    two-targets B
    two-targets C
    same-target B
    same-target C
    catch: missing (Square 1)
    catch: missing "str"
    number 1
  """

IS-VIRTUAL ::= {
  "one-implementation": false,
  "untyped": false,
  "untyped-field": false,
  "user-operator": false,
  "equals": true,
  "nullable": true,
  "after-check": false,
  "two-targets": true,
  "same-target": false,
  "missing": true,
  "number": true,
}

main args:
  program := (compile args --optimization-level=2 SOURCE).decode
  methods := extract-methods program IS-VIRTUAL.keys
  IS-VIRTUAL.do: | name/string expected/bool |
    method/ToitMethod := methods[name]
    is-virtual := false
    method.do-bytecodes: | bytecode _ |
      if bytecode.name.starts-with "INVOKE_" and bytecode.name != "INVOKE_STATIC": is-virtual = true
    if is-virtual != expected: print "Unexpected result for $name"
    expect-equals expected is-virtual
