// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

contract Counter {
    uint256 public number = 10;

    function increaseBy(uint256 newNumber) public {
        number += newNumber;
    }

    function decrement() public {
        number--;
    }
}
