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
    require e.msg.sender != 0;
}

definition SECONDS_IN_YEAR() returns uint256 = 31536000;

//===========
// High
//===========

//----------------------------------------
// Methods are called by expected roles
//----------------------------------------
rule high_accessControl() {
    env e;
    method f;
    calldataarg args;

    f(e, args);

    assert
        (
            f.selector == sig:collectFees().selector ||
            f.selector == sig:rugPull().selector
        )
        =>
        e.msg.sender == owner(e);
}

//----------------------------------------
// Protocol solvency
//----------------------------------------
rule high_solvency() {
    env e;

    applySafeAssumptions(e);
    
    require token.balanceOf(e, currentContract) == totalDepositedAmount(e) + totalFees(e);

    method f;
    calldataarg args;
    
    if (f.selector == sig:deposit(uint256).selector) {
        uint256 amount;
        require token.balanceOf(e, currentContract) + amount <= max_uint256, "Prevent overflow";
        deposit(e, amount);
    } else {
        f(e, args);
    }

    assert token.balanceOf(e, currentContract) == totalDepositedAmount(e) + totalFees(e);
}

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
    uint256 totalDepositedAmountBefore = totalDepositedAmount(e);
    uint256 senderBalanceBefore = token.balanceOf(e, e.msg.sender);
    uint256 contractBalanceBefore = token.balanceOf(e, currentContract);

    deposit(e, amount); 

    uint256 userDepositedAmountAfter = userDepositedAmount(e, e.msg.sender);
    uint256 userUnlockTimestampAfter = userUnlockTimestamp(e, e.msg.sender);
    uint256 totalFeesAfter = totalFees(e);
    uint256 totalDepositedAmountAfter = totalDepositedAmount(e);
    uint256 senderBalanceAfter = token.balanceOf(e, e.msg.sender);
    uint256 contractBalanceAfter = token.balanceOf(e, currentContract);

    assert userDepositedAmountAfter == amount - fee;
    assert userUnlockTimestampAfter == require_uint256(e.block.timestamp + SECONDS_IN_YEAR());
    assert totalFeesAfter == require_uint256(totalFeesBefore + fee);
    assert totalDepositedAmountAfter == require_uint256(totalDepositedAmountBefore + amount - fee);
    assert senderBalanceAfter == senderBalanceBefore - amount;
    assert contractBalanceAfter == require_uint256(contractBalanceBefore + amount);
}

// `deposit()` reverts when expected
rule unit_deposit_revertConditions() {
    env e;

    applySafeAssumptions(e);

    uint256 amount;

    bool isEtherSent = e.msg.value > 0;
    bool hasUserAlreadyDeposited = userDepositedAmount(e, e.msg.sender) > 0;
    bool isAmountZero = amount == 0;
    bool hasContractEnoughAllowance = token.allowance(e, e.msg.sender, currentContract) >= amount;
    bool hasUserEnoughBalance = token.balanceOf(e, e.msg.sender) >= amount;
    bool isTotalFeesOverflow = totalFees(e) + getFee(e, amount) > max_uint256;
    bool isUnlockTimestampOverflow = e.block.timestamp + SECONDS_IN_YEAR() > max_uint256;
    bool isFeeTooBig = getFee(e, amount) > amount;
    bool isTotalDepositedAmountOverflow = totalDepositedAmount(e) + amount - getFee(e, amount) > max_uint256;

    bool isExpectedToRevert = 
        isEtherSent ||
        hasUserAlreadyDeposited ||
        isAmountZero ||
        !hasContractEnoughAllowance ||
        !hasUserEnoughBalance ||
        isTotalFeesOverflow ||
        isUnlockTimestampOverflow ||
        isFeeTooBig ||
        isTotalDepositedAmountOverflow;

    deposit@withrevert(e, amount);

    assert lastReverted <=> isExpectedToRevert;
}

// `deposit()` does not affect 3rd party entities
rule unit_deposit_doesNotAffect3rdPartyEntities() {
    env e;

    applySafeAssumptions(e);

    uint256 amount;
    address otherUser;

    require otherUser != currentContract && otherUser != token && otherUser != e.msg.sender;

    uint256 otherUserBalanceBefore = token.balanceOf(e, otherUser);

    deposit(e, amount); 

    uint256 otherUserBalanceAfter = token.balanceOf(e, otherUser);

    assert otherUserBalanceBefore == otherUserBalanceAfter;
}

// `withdraw()` updates storage as expected
rule unit_withdraw_integrity() {
    env e;

    applySafeAssumptions(e);

    uint256 userDepositedAmountBefore = userDepositedAmount(e, e.msg.sender);
    uint256 userUnlockTimestampBefore = userUnlockTimestamp(e, e.msg.sender);
    uint256 totalDepositedAmountBefore = totalDepositedAmount(e);
    uint256 senderBalanceBefore = token.balanceOf(e, e.msg.sender);
    uint256 contractBalanceBefore = token.balanceOf(e, currentContract);
    uint256 yield = getYield(e, userDepositedAmountBefore);

    withdraw(e);

    uint256 userDepositedAmountAfter = userDepositedAmount(e, e.msg.sender);
    uint256 userUnlockTimestampAfter = userUnlockTimestamp(e, e.msg.sender);
    uint256 totalDepositedAmountAfter = totalDepositedAmount(e);
    uint256 senderBalanceAfter = token.balanceOf(e, e.msg.sender);
    uint256 contractBalanceAfter = token.balanceOf(e, currentContract);

    assert userDepositedAmountAfter == 0;
    assert userUnlockTimestampAfter == 0;
    assert totalDepositedAmountAfter == totalDepositedAmountBefore - userDepositedAmountBefore;
    assert senderBalanceAfter == require_uint256(senderBalanceBefore + userDepositedAmountBefore + yield);
    assert contractBalanceAfter == contractBalanceBefore - userDepositedAmountBefore;
}

// `withdraw()` reverts when expected
rule unit_withdraw_revertConditions() {
    env e;

    applySafeAssumptions(e);

    bool isEtherSent = e.msg.value > 0;
    bool isDepositEmpty = userDepositedAmount(e, e.msg.sender) == 0;
    bool isTooEarlyToWithdraw = userUnlockTimestamp(e, e.msg.sender) > e.block.timestamp;
    bool hasContractEnoughBalance = userDepositedAmount(e, e.msg.sender) <= token.balanceOf(e, currentContract);
    bool isBankOwnerOfToken = currentContract == token.owner(e);
    bool isTotalSupplyOverflow = token.totalSupply(e) + getYield(e, userDepositedAmount(e, e.msg.sender)) > max_uint256;
    bool isTotalDepositedAmountUnderflow = userDepositedAmount(e, e.msg.sender) > totalDepositedAmount(e);

    bool isExpectedToRevert = 
        isEtherSent ||
        isDepositEmpty ||
        isTooEarlyToWithdraw ||
        !hasContractEnoughBalance ||
        !isBankOwnerOfToken ||
        isTotalSupplyOverflow ||
        isTotalDepositedAmountUnderflow;

    withdraw@withrevert(e);

    assert lastReverted <=> isExpectedToRevert;
}

// `withdraw()` does not affect 3rd party entities
rule unit_withdraw_doesNotAffect3rdPartyEntities() {
    env e;

    applySafeAssumptions(e);

    address otherUser;

    require otherUser != currentContract && otherUser != token && otherUser != e.msg.sender;

    uint256 otherUserBalanceBefore = token.balanceOf(e, otherUser);
    uint256 otherUserDepositedAmountBefore = userDepositedAmount(e, otherUser);

    withdraw(e);

    uint256 otherUserBalanceAfter = token.balanceOf(e, otherUser);
    uint256 otherUserDepositedAmountAfter = userDepositedAmount(e, otherUser);

    assert otherUserBalanceBefore == otherUserBalanceAfter;
    assert otherUserDepositedAmountBefore == otherUserDepositedAmountAfter;
}

// `withdrawEmergency()` updates storage as expected
rule unit_withdrawEmergency_integrity() {
    env e;

    applySafeAssumptions(e);

    uint256 userDepositedAmountBefore = userDepositedAmount(e, e.msg.sender);
    uint256 totalDepositedAmountBefore = totalDepositedAmount(e);
    uint256 senderBalanceBefore = token.balanceOf(e, e.msg.sender);
    uint256 contractBalanceBefore = token.balanceOf(e, currentContract);

    withdrawEmergency(e);

    uint256 userDepositedAmountAfter = userDepositedAmount(e, e.msg.sender);
    uint256 userUnlockTimestampAfter = userUnlockTimestamp(e, e.msg.sender);
    uint256 totalDepositedAmountAfter = totalDepositedAmount(e);
    uint256 senderBalanceAfter = token.balanceOf(e, e.msg.sender);
    uint256 contractBalanceAfter = token.balanceOf(e, currentContract);

    assert userDepositedAmountAfter == 0;
    assert userUnlockTimestampAfter == 0;
    assert totalDepositedAmountAfter == totalDepositedAmountBefore - userDepositedAmountBefore;
    assert senderBalanceAfter == require_uint256(senderBalanceBefore + userDepositedAmountBefore);
    assert contractBalanceAfter == contractBalanceBefore - userDepositedAmountBefore;
}

// `withdrawEmergency()` reverts when expected
rule unit_withdrawEmergency_revertConditions() {
    env e;

    applySafeAssumptions(e);

    bool isEtherSent = e.msg.value > 0;
    bool isDepositEmpty = userDepositedAmount(e, e.msg.sender) == 0;
    bool hasContractEnoughBalance = userDepositedAmount(e, e.msg.sender) <= token.balanceOf(e, currentContract);
    bool isTotalDepositedAmountUnderflow = userDepositedAmount(e, e.msg.sender) > totalDepositedAmount(e);

    bool isExpectedToRevert = 
        isEtherSent ||
        isDepositEmpty ||
        !hasContractEnoughBalance ||
        isTotalDepositedAmountUnderflow;

    withdrawEmergency@withrevert(e);

    assert lastReverted <=> isExpectedToRevert;
}

// `withdrawEmergency()` does not affect 3rd party entities
rule unit_withdrawEmergency_doesNotAffect3rdPartyEntities() {
    env e;

    applySafeAssumptions(e);

    address otherUser;

    require otherUser != currentContract && otherUser != token && otherUser != e.msg.sender;

    uint256 otherUserBalanceBefore = token.balanceOf(e, otherUser);
    uint256 otherUserDepositedAmountBefore = userDepositedAmount(e, otherUser);

    withdrawEmergency(e);

    uint256 otherUserBalanceAfter = token.balanceOf(e, otherUser);
    uint256 otherUserDepositedAmountAfter = userDepositedAmount(e, otherUser);

    assert otherUserBalanceBefore == otherUserBalanceAfter;
    assert otherUserDepositedAmountBefore == otherUserDepositedAmountAfter;
}

// `collectFees()` updates storage as expected
rule unit_collectFees_integrity() {
    env e;

    applySafeAssumptions(e);

    uint256 totalFeesBefore = totalFees(e);
    uint256 senderBalanceBefore = token.balanceOf(e, e.msg.sender);
    uint256 contractBalanceBefore = token.balanceOf(e, currentContract);

    collectFees(e);

    uint256 totalFeesAfter = totalFees(e);
    uint256 senderBalanceAfter = token.balanceOf(e, e.msg.sender);
    uint256 contractBalanceAfter = token.balanceOf(e, currentContract);

    assert totalFeesAfter == 0;
    assert senderBalanceAfter == require_uint256(senderBalanceBefore + totalFeesBefore);
    assert contractBalanceAfter == contractBalanceBefore - totalFeesBefore;
}

// `collectFees()` reverts when expected
rule unit_collectFees_revertConditions() {
    env e;

    applySafeAssumptions(e);

    bool isEtherSent = e.msg.value > 0;
    bool isTotalFeesEmpty = totalFees(e) == 0;
    bool hasContractEnoughBalance = totalFees(e) <= token.balanceOf(e, currentContract);
    bool isOwner = e.msg.sender == owner(e);

    bool isExpectedToRevert = 
        isEtherSent ||
        isTotalFeesEmpty ||
        !hasContractEnoughBalance ||
        !isOwner;

    collectFees@withrevert(e);

    assert lastReverted <=> isExpectedToRevert;
}

// `collectFees()` does not affect 3rd party entities
rule unit_collectFees_doesNotAffect3rdPartyEntities() {
    env e;

    applySafeAssumptions(e);

    address otherUser;

    require otherUser != currentContract && otherUser != token && otherUser != e.msg.sender;

    uint256 otherUserBalanceBefore = token.balanceOf(e, otherUser);
    uint256 otherUserDepositedAmountBefore = userDepositedAmount(e, otherUser);

    collectFees(e);

    uint256 otherUserBalanceAfter = token.balanceOf(e, otherUser);
    uint256 otherUserDepositedAmountAfter = userDepositedAmount(e, otherUser);

    assert otherUserBalanceBefore == otherUserBalanceAfter;
    assert otherUserDepositedAmountBefore == otherUserDepositedAmountAfter;
}

// `rugPull()` updates storage as expected
rule unit_rugPull_integrity() {
    env e;

    applySafeAssumptions(e);

    uint256 senderBalanceBefore = token.balanceOf(e, e.msg.sender);
    uint256 contractBalanceBefore = token.balanceOf(e, currentContract);

    rugPull(e);

    uint256 senderBalanceAfter = token.balanceOf(e, e.msg.sender);
    uint256 contractBalanceAfter = token.balanceOf(e, currentContract);

    assert senderBalanceAfter == require_uint256(senderBalanceBefore + contractBalanceBefore);
    assert contractBalanceAfter == 0;
}

// `rugPull()` reverts when expected
rule unit_rugPull_revertConditions() {
    env e;

    applySafeAssumptions(e);

    bool isEtherSent = e.msg.value > 0;
    bool isOwner = e.msg.sender == owner(e);

    bool isExpectedToRevert = 
        isEtherSent ||
        !isOwner;

    rugPull@withrevert(e);

    assert lastReverted <=> isExpectedToRevert;
}
