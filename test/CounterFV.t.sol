// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {Test} from "forge-std/Test.sol";
import {CounterFV} from "../src/CounterFV.sol";

contract CounterFVTest is Test {
    CounterFV public counterFV;

    function setUp() public {
        counterFV = new CounterFV();
    }

    // function test_increment() public {
    //     uint256 x = 2 ** 255 - 1;
    //     counterFV.increment(x);

    //     assertEq(counterFV.number(), 1);
    // }

    /// forge-config: default.invariant.runs = 10000
    function invariant_numberNot1() public {
        assertNotEq(counterFV.number(), 1);
    }
}
