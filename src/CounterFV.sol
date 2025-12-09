// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

contract CounterFV {
    uint256 public number;

    function increment(uint256 x) public {
        if (x == type(uint256).max / 2) {
            number++;
        }
    }
}
