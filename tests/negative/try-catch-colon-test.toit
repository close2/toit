// Copyright (C) 2026 Toit contributors.
// Use of this source code is governed by a Zero-Clause BSD license that can
// be found in the tests/LICENSE file.

main:
  try:
    print "body"
  catch e
    print e

  try:
    print "body"
  catch e/string if e.size == 1
    print e
