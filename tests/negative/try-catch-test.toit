// Copyright (C) 2026 Toit contributors.
// Use of this source code is governed by a Zero-Clause BSD license that can
// be found in the tests/LICENSE file.

class A:
  foo: return 1

main:
  // Nothing follows the 'try'.
  try:
    print "body"
  print "after"

  // A clause that is never used.
  try:
    print "body"
  catch e:
    print e
  catch f/string:
    print f

  // The exception has the declared type.
  try:
    print "body"
  catch e/A:
    e.bar

  try:
    print "body"
  catch e/none:
    print e

  try:
    print "body"
  catch e/Unknown:
    print e

  // The names are only visible in their clause.
  try:
    print "body"
  catch e trace:
    print trace
  print e

  // The handler can run before the assignment.
  x/int := ?
  try:
    x = 1
  catch e:
    print x
  print x

  missing-return

missing-return -> int:
  try:
    return 1
  catch e/string:
    print e
