// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {Ownable} from "openzeppelin-contracts/contracts/access/Ownable.sol";
import {Test, console} from "forge-std/Test.sol";
import {Bank} from "../src/Bank.sol";
import {ERC20Mock} from "../src/ERC20Mock.sol";

contract BankTest is Test {
    Bank bank;
    ERC20Mock erc20Mock;

    address owner = makeAddr("owner");
    address user = makeAddr("user");

    function setUp() public {
        vm.startPrank(owner);

        erc20Mock = new ERC20Mock();

        bank = new Bank(
            address(erc20Mock),
            1000, // 10% APR
            100 // 1% deposit fee
        );

        erc20Mock.mint(user, 100e18);

        erc20Mock.transferOwnership(address(bank));

        vm.stopPrank();

        vm.prank(user);
        erc20Mock.approve(address(bank), type(uint256).max);
    }

    function test_deposit_shouldDepositTokens() public {
        uint256 amount = 100e18;

        uint256 userDepositedAmountBefore = bank.userDepositedAmount(user);
        uint256 userUnlockTimestampBefore = bank.userUnlockTimestamp(user);
        uint256 totalFeesBefore = bank.totalFees();
        uint256 totalDepositedAmountBefore = bank.totalDepositedAmount();
        uint256 userBalanceBefore = erc20Mock.balanceOf(user);

        vm.prank(user);
        bank.deposit(amount);

        uint256 userDepositedAmountAfter = bank.userDepositedAmount(user);
        uint256 userUnlockTimestampAfter = bank.userUnlockTimestamp(user);
        uint256 totalFeesAfter = bank.totalFees();
        uint256 totalDepositedAmountAfter = bank.totalDepositedAmount();
        uint256 userBalanceAfter = erc20Mock.balanceOf(user);

        assertEq(userDepositedAmountBefore + amount - totalFeesAfter, userDepositedAmountAfter);
        assertEq(userUnlockTimestampBefore + block.timestamp + 365 days, userUnlockTimestampAfter);
        assertEq(totalFeesBefore + 1e18, totalFeesAfter);
        assertEq(totalDepositedAmountBefore + amount - bank.getFee(amount), totalDepositedAmountAfter);
        assertEq(userBalanceBefore - amount, userBalanceAfter);
    }

    function test_deposit_shouldRevert_IfUserAlreadyDeposited() public {
        uint256 amount = 100e18;

        vm.prank(user);
        bank.deposit(amount);

        vm.prank(user);
        vm.expectRevert(Bank.AlreadyDeposited.selector);
        bank.deposit(amount);
    }

    function test_deposit_shouldRevert_IfDepositAmountIsZero() public {
        uint256 amount = 0;

        vm.prank(user);
        vm.expectRevert(Bank.ZeroAmount.selector);
        bank.deposit(amount);
    }

    function test_withdraw_shouldWithdrawTokens() public {
        uint256 amount = 100e18;

        vm.prank(user);
        bank.deposit(amount);

        uint256 blockTimestampBefore = block.timestamp;

        // 1 year passed
        skip(365 days);

        uint256 userDepositedAmountBefore = bank.userDepositedAmount(user);
        uint256 userUnlockTimestampBefore = bank.userUnlockTimestamp(user);
        uint256 totalDepositedAmountBefore = bank.totalDepositedAmount();
        uint256 userBalanceBefore = erc20Mock.balanceOf(user);
        uint256 bankBalanceBefore = erc20Mock.balanceOf(address(bank));

        assertEq(userDepositedAmountBefore, 99e18);
        assertEq(userUnlockTimestampBefore, blockTimestampBefore + 365 days);
        assertEq(totalDepositedAmountBefore, 99e18);
        assertEq(userBalanceBefore, 0);
        assertEq(bankBalanceBefore, 100e18);

        vm.prank(user);
        bank.withdraw();

        uint256 userDepositedAmountAfter = bank.userDepositedAmount(user);
        uint256 userUnlockTimestampAfter = bank.userUnlockTimestamp(user);
        uint256 totalDepositedAmountAfter = bank.totalDepositedAmount();
        uint256 userBalanceAfter = erc20Mock.balanceOf(user);
        uint256 bankBalanceAfter = erc20Mock.balanceOf(address(bank));

        assertEq(userDepositedAmountAfter, 0);
        assertEq(userUnlockTimestampAfter, 0);
        assertEq(totalDepositedAmountAfter, 0);
        assertEq(userBalanceAfter, 108.9e18);
        assertEq(bankBalanceAfter, 1e18);
    }

    function test_withdraw_shouldRevert_IfWithdrawAmountIsZero() public {
        vm.prank(user);
        vm.expectRevert(Bank.EmptyBalance.selector);
        bank.withdraw();
    }

    function test_withdraw_shouldRevert_IfTooSoonToWithdraw() public {
        uint256 amount = 100e18;

        vm.prank(user);
        bank.deposit(amount);

        vm.prank(user);
        vm.expectRevert(Bank.Locked.selector);
        bank.withdraw();
    }

    function test_withdrawEmergency_shouldEmergencyWithdrawTokens() public {
        uint256 amount = 100e18;

        vm.prank(user);
        bank.deposit(amount);

        vm.prank(user);
        bank.withdrawEmergency();

        uint256 userDepositedAmountAfter = bank.userDepositedAmount(user);
        uint256 userUnlockTimestampAfter = bank.userUnlockTimestamp(user);
        uint256 totalDepositedAmountAfter = bank.totalDepositedAmount();
        uint256 userBalanceAfter = erc20Mock.balanceOf(user);
        uint256 bankBalanceAfter = erc20Mock.balanceOf(address(bank));

        assertEq(userDepositedAmountAfter, 0);
        assertEq(userUnlockTimestampAfter, 0);
        assertEq(totalDepositedAmountAfter, 0);
        assertEq(userBalanceAfter, 99e18);
        assertEq(bankBalanceAfter, 1e18);
    }

    function test_withdrawEmergency_shouldRevert_IfWithdrawAmountIsZero() public {
        vm.prank(user);
        vm.expectRevert(Bank.EmptyBalance.selector);
        bank.withdrawEmergency();
    }

    function test_collectFees_shouldCollectFees() public {
        uint256 amount = 100e18;

        vm.prank(user);
        bank.deposit(amount);

        uint256 ownerBalanceBefore = erc20Mock.balanceOf(owner);
        uint256 bankBalanceBefore = erc20Mock.balanceOf(address(bank));

        assertEq(ownerBalanceBefore, 0);
        assertEq(bankBalanceBefore, amount);

        vm.prank(owner);
        bank.collectFees();

        uint256 ownerBalanceAfter = erc20Mock.balanceOf(owner);
        uint256 bankBalanceAfter = erc20Mock.balanceOf(address(bank));

        assertEq(ownerBalanceAfter, 1e18);
        assertEq(bankBalanceAfter, amount - 1e18);
    }

    function test_collectFees_shouldRevert_IfCalledNotByOwner() public {
        vm.prank(user);
        vm.expectRevert(
            abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, user)
        );
        bank.collectFees();
    }

    function test_collectFees_shouldRevert_IfFeesAmountIsZero() public {
        vm.prank(owner);
        vm.expectRevert(Bank.EmptyBalance.selector);
        bank.collectFees();
    }

    function test_rugPull_shouldRugPull() public {
        uint256 amount = 100e18;

        vm.prank(user);
        bank.deposit(amount);

        uint256 ownerBalanceBefore = erc20Mock.balanceOf(owner);
        uint256 bankBalanceBefore = erc20Mock.balanceOf(address(bank));

        assertEq(ownerBalanceBefore, 0);
        assertEq(bankBalanceBefore, amount);

        vm.prank(owner);
        bank.rugPull();

        uint256 ownerBalanceAfter = erc20Mock.balanceOf(owner);
        uint256 bankBalanceAfter = erc20Mock.balanceOf(address(bank));

        assertEq(ownerBalanceAfter, amount);
        assertEq(bankBalanceAfter, 0);
    }

    function test_rugPull_shouldRevert_IfCalledNotByOwner() public {
        vm.prank(user);
        vm.expectRevert(
            abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, user)
        );
        bank.rugPull();
    }
}
