# Storage notes

## Layout

`CounterRegistry` keeps four storage regions, in declaration order:

1. `admin` — a single address slot, written only by `transferAdmin`.
2. `isWriter` — `mapping(address => bool)`, one slot per writer.
3. `_entries` — `mapping(bytes32 => Entry)`, where `Entry` packs
   `uint64 value` and `uint64 updatedAt` into a single slot.
4. `_seen` — `mapping(bytes32 => bool)`, set once when a key is first bumped.

`keyCount` is appended after the mappings, so its slot index is stable only
for a given compiler version and declaration order.

## Invariants

- A key present in `_seen` has `_entries[key].value >= 1`.
- `_entries[key].value` never decreases and never exceeds `MAX_VALUE`.
- `keyCount` equals the number of keys with `_seen[key] == true`.
- `updatedAt` is the block timestamp of the last successful bump; it is
  non-decreasing per key but not globally monotonic across keys.

## Why uint64

Counters model retry budgets and deployment ordinals, so 2^64 bumps is far
beyond any realistic budget. Packing the value with the timestamp keeps the
per-key cost at one slot.

## Test notes

`script/check_abi.py` guards the published surface. Run it after every
contract edit: a renamed getter is a breaking change for indexers.
