// Copyright (C) 2026 Toit contributors.
// Use of this source code is governed by a Zero-Clause BSD license that can
// be found in the tests/LICENSE file.

foo x: return x

class A:
  constructor:
    foo 1
  catch:
    foo 2

  constructor.named:
    foo 1
  finally:
    foo 2

no-return x -> int:
  return x
catch e:
  foo e

all x:
  return x
catch:
  return 1
catch e:
  return 2

main:
  // The colon belongs to the 'if'.
  if foo 1 catch: false:
    foo 2
  foo 1 catch e: unresolved
