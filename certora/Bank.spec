using Bank as bank;
using ERC20Mock as token;

methods {
    // ERC20
    function _.transfer(address, uint256) external => DISPATCHER(true);
    function _.transferFrom(address, address, uint256) external => DISPATCHER(true);
}

function applySafeAssumptions(env e) {
    require e.msg.sender != currentContract;
    require e.msg.sender != token;
}

definition SECONDS_IN_YEAR() returns uint256 = 31536000;

//===========
// Unit
//===========

// `deposit()` updates storage as expected
rule unit_deposit_integrity() {
    env e;

    applySafeAssumptions(e);

    uint256 amount;
    uint256 fee = getFee(e, amount);

    uint256 userDepositedAmountBefore = userDepositedAmount(e, e.msg.sender);
    uint256 userUnlockTimestampBefore = userUnlockTimestamp(e, e.msg.sender);
    uint256 totalFeesBefore = totalFees(e);
    uint256 senderBalanceBefore = token.balanceOf(e, e.msg.sender);
    uint256 contractBalanceBefore = token.balanceOf(e, currentContract);

    deposit(e, amount); 

    uint256 userDepositedAmountAfter = userDepositedAmount(e, e.msg.sender);
    uint256 userUnlockTimestampAfter = userUnlockTimestamp(e, e.msg.sender);
    uint256 totalFeesAfter = totalFees(e);
    uint256 senderBalanceAfter = token.balanceOf(e, e.msg.sender);
    uint256 contractBalanceAfter = token.balanceOf(e, currentContract);

    assert userDepositedAmountAfter == amount - fee;
    assert userUnlockTimestampAfter == e.block.timestamp + SECONDS_IN_YEAR();
    assert totalFeesAfter == totalFeesBefore + fee;
    assert senderBalanceAfter == senderBalanceBefore - amount;
    assert contractBalanceAfter == contractBalanceBefore + amount;
}

