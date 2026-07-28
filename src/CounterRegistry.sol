// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title KeyCodec
/// @notice Helpers for turning human labels into registry keys.
/// @dev Keys are the keccak256 hash of a UTF-8 label; the zero key is reserved.
library KeyCodec {
    /// @notice Hashes a label into the 32-byte key used by the registry.
    /// @param label Arbitrary UTF-8 label, for example "deploy.hooks".
    /// @return key The hashed key.
    function encode(string memory label) internal pure returns (bytes32 key) {
        key = keccak256(bytes(label));
    }

    /// @notice Returns true when the key is the reserved zero key.
    /// @param key Candidate key.
    function isZero(bytes32 key) internal pure returns (bool) {
        return key == bytes32(0);
    }
}

/// @title Counter Registry
/// @notice Stores one monotonically increasing uint64 counter per key.
/// @dev Writers bump counters; reads are open to everyone. The contract is
/// deliberately small: no upgrade hooks, no external calls, no token logic.
contract CounterRegistry {
    using KeyCodec for bytes32;

    /// @notice Largest value a counter may reach before writes revert.
    uint64 public constant MAX_VALUE = type(uint64).max;

    /// @notice Counter payload; `value` and `updatedAt` share a single slot.
    struct Entry {
        uint64 value;
        uint64 updatedAt;
    }

    /// @notice Account allowed to manage writers and hand over admin rights.
    address public admin;

    /// @notice Writers may bump counters; readers need no permission at all.
    mapping(address => bool) public isWriter;

    /// @dev Stored counters keyed by the hashed label.
    mapping(bytes32 => Entry) private _entries;

    /// @dev Tracks whether a key was ever written, so zero and unseen differ.
    mapping(bytes32 => bool) private _seen;

    /// @notice Number of distinct keys that currently hold a counter.
    uint256 public keyCount;

    /// @notice Emitted on every successful bump.
    event CounterSet(bytes32 indexed key, uint64 value, address indexed writer);

    /// @notice Emitted when a writer permission changes.
    event WriterChanged(address indexed writer, bool allowed);

    /// @notice Emitted when admin rights move to a new account.
    event AdminChanged(address indexed previousAdmin, address indexed newAdmin);

    error NotAdmin(address caller);
    error NotWriter(address caller);
    error ZeroAddress();
    error ZeroKey();
    error CounterOverflow(bytes32 key, uint64 value);
    error BatchTooLarge(uint256 size);
    error EmptyBatch();

    modifier onlyAdmin() {
        if (msg.sender != admin) revert NotAdmin(msg.sender);
        _;
    }

    modifier onlyWriter() {
        if (!isWriter[msg.sender]) revert NotWriter(msg.sender);
        _;
    }

    /// @param initialAdmin Account that starts as admin and first writer.
    constructor(address initialAdmin) {
        if (initialAdmin == address(0)) revert ZeroAddress();
        admin = initialAdmin;
        isWriter[initialAdmin] = true;
        emit AdminChanged(address(0), initialAdmin);
        emit WriterChanged(initialAdmin, true);
    }

    /// @notice Grants or revokes writer permission.
    /// @param writer Account to update.
    /// @param allowed New permission value.
    function setWriter(address writer, bool allowed) external onlyAdmin {
        if (writer == address(0)) revert ZeroAddress();
        isWriter[writer] = allowed;
        emit WriterChanged(writer, allowed);
    }

    /// @notice Moves admin rights and registers the successor as a writer.
    /// @param newAdmin Account that becomes admin.
    function transferAdmin(address newAdmin) external onlyAdmin {
        if (newAdmin == address(0)) revert ZeroAddress();
        address previous = admin;
        admin = newAdmin;
        isWriter[newAdmin] = true;
        emit AdminChanged(previous, newAdmin);
        emit WriterChanged(newAdmin, true);
    }

    /// @notice Bumps the counter for `key` by exactly one.
    /// @param key Hashed key, must not be the zero key.
    /// @return value The counter value after the bump.
    function set(bytes32 key) external onlyWriter returns (uint64) {
        return _bump(key, msg.sender);
    }

    /// @notice Bumps the counter for the key derived from a label.
    /// @param label UTF-8 label, hashed with keccak256 before use.
    /// @return value The counter value after the bump.
    function setByLabel(string calldata label) external onlyWriter returns (uint64) {
        return _bump(KeyCodec.encode(label), msg.sender);
    }

    /// @notice Bumps several counters in one transaction.
    /// @param keys Hashed keys, between 1 and 64 entries.
    /// @return values Counter values after each bump, in input order.
    function setMany(bytes32[] calldata keys) external onlyWriter returns (uint64[] memory values) {
        uint256 size = keys.length;
        if (size == 0) revert EmptyBatch();
        if (size > 64) revert BatchTooLarge(size);
        values = new uint64[](size);
        for (uint256 i = 0; i < size; ++i) {
            values[i] = _bump(keys[i], msg.sender);
        }
    }

    /// @notice Reads the counter for a key; unseen keys read as zero.
    function get(bytes32 key) external view returns (uint64) {
        return _entries[key].value;
    }

    /// @notice Reads the counter for the key derived from a label.
    function getByLabel(string calldata label) external view returns (uint64) {
        return _entries[KeyCodec.encode(label)].value;
    }

    /// @notice Reads several counters in one call.
    /// @param keys Hashed keys to read.
    /// @return values Counter values in input order.
    function getMany(bytes32[] calldata keys) external view returns (uint64[] memory values) {
        uint256 size = keys.length;
        values = new uint64[](size);
        for (uint256 i = 0; i < size; ++i) {
            values[i] = _entries[keys[i]].value;
        }
    }

    /// @notice Returns the full entry for a key.
    /// @param key Hashed key to inspect.
    /// @return entry Counter value and last update timestamp.
    function entryOf(bytes32 key) external view returns (Entry memory entry) {
        entry = _entries[key];
    }

    /// @notice Returns true when the key was bumped at least once.
    function has(bytes32 key) external view returns (bool) {
        return _seen[key];
    }

    /// @notice Returns the value a bump would produce, without writing.
    /// @dev Reverts when the counter is already at `MAX_VALUE`.
    function nextValue(bytes32 key) external view returns (uint64) {
        Entry storage entry = _entries[key];
        if (entry.value == MAX_VALUE) revert CounterOverflow(key, entry.value);
        return entry.value + 1;
    }

    /// @dev Shared bump path: validates the key, guards overflow, records time.
    function _bump(bytes32 key, address writer) private returns (uint64 value) {
        if (key.isZero()) revert ZeroKey();
        Entry storage entry = _entries[key];
        if (entry.value == MAX_VALUE) revert CounterOverflow(key, entry.value);
        unchecked {
            value = entry.value + 1;
        }
        entry.value = value;
        entry.updatedAt = uint64(block.timestamp);
        if (!_seen[key]) {
            _seen[key] = true;
            keyCount += 1;
        }
        emit CounterSet(key, value, writer);
    }
}
