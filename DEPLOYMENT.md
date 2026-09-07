# Deployment checklist

Ordered steps for shipping the registry to a new chain.

- [ ] Pick the admin account; it should be a multisig, not a hot key.
- [ ] Compile with `./script/compile.sh` and record the solc version.
- [ ] Run `python3 script/check_abi.py build/CounterRegistry.abi.json`.
- [ ] Deploy with `CounterRegistry(adminAddress)`; the constructor also
      registers the admin as the first writer.
- [ ] Register operational writers with `setWriter(address, true)`.
- [ ] Bump a throwaway key once and read it back with `get`.
- [ ] Confirm `keyCount` moved from 0 to 1 after that first bump.
- [ ] Publish the ABI and the deployment block to indexers.

## Rollback

There is no upgrade path. To retire a deployment, call
`setWriter(operator, false)` for every writer and hand `admin` to a burn
address; readers can keep calling `get` on the frozen counters.
