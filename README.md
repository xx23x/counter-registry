# counter-registry

Per-key monotonic counters for EVM contracts. Each key stores a `uint64`
that only moves forward: `set(key)` bumps it by one, `get(key)` reads it
back, and the call reverts before the counter can wrap.

```solidity
CounterRegistry registry = new CounterRegistry(msg.sender);
registry.setWriter(address(this), true);
registry.set(keccak256("deploy.hooks"));
uint64 n = registry.get(keccak256("deploy.hooks"));
```

Compile and verify the ABI surface:

```bash
./script/compile.sh
python3 script/check_abi.py build/CounterRegistry.abi.json
```

Storage layout and invariants are in `docs/storage-notes.md`.
