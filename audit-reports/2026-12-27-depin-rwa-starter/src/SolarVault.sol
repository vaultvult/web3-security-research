// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice Starter reference contract for DePIN RWA yield vault audit practice.
contract SolarVault {
    mapping(address => uint256) public shares;
    uint256 public totalShares;
    uint256 public totalAssets;

    function deposit(uint256 amount) external {
        require(amount > 0, "zero");
        totalAssets += amount;
        shares[msg.sender] += amount;
        totalShares += amount;
    }

    function withdraw(uint256 shareAmount) external {
        require(shares[msg.sender] >= shareAmount, "insufficient");
        uint256 assets = (shareAmount * totalAssets) / totalShares;
        shares[msg.sender] -= shareAmount;
        totalShares -= shareAmount;
        totalAssets -= assets;
    }
}
