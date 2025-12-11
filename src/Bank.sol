// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {Ownable} from "openzeppelin-contracts/contracts/access/Ownable.sol";
import {Math} from "openzeppelin-contracts/contracts/utils/math/Math.sol";
import {ERC20Mock} from "./ERC20Mock.sol";

/**
 * @notice Bank contract
 * 
 * Users are able to:
 * - `deposit()` ERC20 assets with a protocol fee
 * - `withddraw()` deposited assets with a yield
 * - `withdrawEmergency()` without a yield
 *
 * Owner is able to:
 * - `collectFees()`
 * - `rugPull()` all contract assets, placed as an example of broken solvency invariant
 *
 * User flow example:
 * 1. User deposits 100 ERC20 tokens with 10% APR and 1% protocol fee
 * 2. 99 ERC20 tokens goes to deposit, 1 ERC20 token goes to fees
 * 3. After a year, user withdraws deposited assets
 * 4. User gets 108.9 ERC20 tokens (10% APR)
 * 5. Owner calls `collectFees()` and gets 1 ERC20 fee token
 */
contract Bank is Ownable {
    using Math for uint256;

    // Deposited asset
    ERC20Mock public asset;
    // APR in BPS, 1 BPS == 0.01%
    uint256 public aprBps;
    // Deposit fee in BPS, 1 BPS == 0.01%
    uint256 public feeBps;
    // Total fees available for collection by the owner
    uint256 public totalFees;
    // Total amount of deposited assets
    uint256 public totalDepositedAmount;

    // Amount of tokens deposited by a particular user
    mapping(address user => uint256 depositedAmount) public userDepositedAmount;
    // Timestamp when user's deposit can be withdrawn, set to 0 of there's no active deposit
    mapping(address user => uint256 unlockTimestamp) public userUnlockTimestamp;

    // BPS precision
    uint constant PRECISION = 10_000;

    // Error
    error AlreadyDeposited();
    error EmptyBalance();
    error Locked();
    error ZeroAmount();

    /**
     * @notice Constructor
     * @param _asset Bank deposit asset
     * @param _aprBps APR in BPS
     * @param _feeBps Protocol fee in BPS
     */
    constructor(address _asset, uint256 _aprBps, uint256 _feeBps) Ownable(msg.sender) {
        asset = ERC20Mock(_asset);
        aprBps = _aprBps;
        feeBps = _feeBps;
    }

    //==========
    // Public
    //==========

    /**
     * @notice Deposits assets to the contract
     * @param amount Amount of assets to deposit
     */
    function deposit(uint256 amount) external {
        // validation
        if (userDepositedAmount[msg.sender] > 0) revert AlreadyDeposited();
        if (amount == 0) revert ZeroAmount();
        // effects
        uint256 fee = getFee(amount);
        userDepositedAmount[msg.sender] = amount - fee;
        userUnlockTimestamp[msg.sender] = block.timestamp + 365 days;
        totalFees += fee;
        totalDepositedAmount += userDepositedAmount[msg.sender];
        // interactions
        asset.transferFrom(msg.sender, address(this), amount);
    }

    /**
     * @notice Withdraws all assets with a yield after 365 days
     */
    function withdraw() external {
        // validation
        uint256 depositedAmount = userDepositedAmount[msg.sender];
        if (depositedAmount == 0) revert EmptyBalance();
        if (userUnlockTimestamp[msg.sender] > block.timestamp) revert Locked();
        // effects
        userDepositedAmount[msg.sender] = 0;
        userUnlockTimestamp[msg.sender] = 0;
        totalDepositedAmount -= depositedAmount;
        uint256 yield = getYield(depositedAmount);
        // interactions
        asset.mint(msg.sender, yield);
        asset.transfer(msg.sender, depositedAmount);
    }

    /**
     * @notice Withdraws all assets without a yield
     */
    function withdrawEmergency() external {
        // validation
        uint256 depositedAmount = userDepositedAmount[msg.sender];
        if (depositedAmount == 0) revert EmptyBalance();
        // effects
        userDepositedAmount[msg.sender] = 0;
        userUnlockTimestamp[msg.sender] = 0;
        totalDepositedAmount -= depositedAmount;
        // interactions
        asset.transfer(msg.sender, depositedAmount);
    }

    //=========
    // Owner
    //=========

    /**
     * @notice Collects all available fees
     */
    function collectFees() external onlyOwner() {
        // validation
        uint256 totalFeesCached = totalFees;
        if (totalFeesCached == 0) revert EmptyBalance();
        // effects
        totalFees = 0;
        // interactions
        asset.transfer(msg.sender, totalFeesCached);
    }

    /**
     * @notice Rug pulls the contract, transfers all assets to the owner
     * @dev Serves as an example of broken solvency invariant
     */
    function rugPull() external onlyOwner() {
        asset.transfer(msg.sender, asset.balanceOf(address(this)));
    }

    //===========
    // Helpers
    //===========

    /**
     * @notice Returns fee amount
     * @param amount Amount
     */
    function getFee(uint256 amount) public view returns (uint256) {
        return amount.mulDiv(feeBps, PRECISION);
    }

    /**
     * @notice Returns yield amount
     * @param amount Amount
     */
    function getYield(uint256 amount) public view returns (uint256) {
        return amount.mulDiv(aprBps, PRECISION);
    }
}
