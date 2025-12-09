// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {Test} from "forge-std/Test.sol";
import {Counter} from "../src/Counter.sol";

contract CounterTest is Test {
    Counter public counter;

    function setUp() public {
        counter = new Counter();
    }

    function test_increaseBy() public {
        counter.increaseBy(1);
        assertEq(counter.number(), 11);
    }

    function test_decrement() public {
        counter.decrement();
        assertEq(counter.number(), 9);
    }

    function testFuzz_increaseBy(uint256 x) public {
        uint256 numberBefore = counter.number();

        // prevent overflow
        x = bound(x, 0, type(uint256).max - numberBefore);

        counter.increaseBy(x);
        assertEq(counter.number(), x + numberBefore);
    }

    function invariant_numberNot5() public {
        assertNotEq(counter.number(), 5);
    }
}
