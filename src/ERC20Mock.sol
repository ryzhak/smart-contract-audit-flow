// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {Ownable} from "openzeppelin-contracts/contracts/access/Ownable.sol";
import {ERC20} from "openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";

/**
 * @notice ERC20 mock contract where `mint()` can be called only by contract owner
 */
contract ERC20Mock is ERC20, Ownable {
    /**
     * @notice Constructor
     */
    constructor() ERC20("STK", "STK") Ownable(msg.sender) {}

    /**
     * @notice Mints `value` amount of tokens to the `to` address
     * @param to Account where to mint tokens
     * @param value Amount of tokens minted
     */
    function mint(address to, uint256 value) external onlyOwner() {
        _mint(to, value);
    }
}
