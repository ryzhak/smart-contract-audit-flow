// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {Ownable} from "openzeppelin-contracts/contracts/access/Ownable.sol";
import {Test, console} from "forge-std/Test.sol";
import {ERC20Mock} from "../src/ERC20Mock.sol";

contract ERC20MockTest is Test {
    ERC20Mock public erc20Mock;

    address owner = makeAddr("owner");
    address user = makeAddr("user");

    function setUp() public {
        vm.prank(owner);
        erc20Mock = new ERC20Mock();
    }

    function test_mint_shouldMintTokens() public {
        uint256 balanceBefore = erc20Mock.balanceOf(user);

        vm.prank(owner);
        erc20Mock.mint(user, 1);

        uint256 balanceAfter = erc20Mock.balanceOf(user);

        assertEq(balanceBefore + 1, balanceAfter);
    }

    function test_mint_shouldRevert_IfCalledNotByOwner() public {
        vm.prank(user);
        vm.expectRevert(
            abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, user)
        );
        erc20Mock.mint(user, 1);
    }
}
