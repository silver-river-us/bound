#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

[[ $(python3 -B examples/checkout-python/src/checkout.py) == $'confirmed\nunavailable' ]]
[[ $(ruby examples/shipping-ruby/src/shipping.rb) == 'Shipping: 400 cents' ]]

for example in checkout-python shipping-ruby; do
  output="$work/$example"
  mkdir "$output"
  ./bound builder "examples/$example/src" "$output/observed.bo" > "$output/assignment.md"
  grep -Fq "$(realpath "examples/$example/src")" "$output/assignment.md"
  grep -Fq "$output/observed.bo" "$output/assignment.md"
  for spec in intended observed; do
    cp "examples/$example/$spec.bo" "$output/"
    ./bound check "$output/$spec.bo"
    ./bound docs "$output/$spec.bo"
    grep -Fq '## Context relationships' "$output/$spec.md"
    grep -Fq 'id="context-relationships"' "$output/$spec.html"
  done
done

# A valid divergence belongs in the comparison. A broken contract must fail compilation.
grep -Fq 'Receipts' "$work/shipping-ruby/observed.md"
if grep -Fq 'Receipts' "$work/shipping-ruby/intended.md"; then exit 1; fi
sed 's/via ReceiptWriter/via Missing/' "$work/shipping-ruby/observed.bo" > "$work/invalid.bo"
if ./bound check "$work/invalid.bo" > "$work/diagnostic" 2>&1; then
  echo 'Expected the compiler to reject an unexposed contract' >&2
  exit 1
fi
grep -Fq 'Receipts does not expose Missing' "$work/diagnostic"
