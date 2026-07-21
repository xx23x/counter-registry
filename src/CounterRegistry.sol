// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Counter Registry
/// @notice Stores one monotonically increasing counter per key.
contract CounterRegistry {
    mapping(bytes32 => uint64) private _counters;

    function set(bytes32 key) external returns (uint64) {
        _counters[key] += 1;
        return _counters[key];
    }

    function get(bytes32 key) external view returns (uint64) {
        return _counters[key];
    }
}
