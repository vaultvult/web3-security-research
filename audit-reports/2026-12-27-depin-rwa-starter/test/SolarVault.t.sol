// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../src/SolarVault.sol";

contract SolarVaultTest is Test {
    SolarVault vault;

    function setUp() public {
        vault = new SolarVault();
    }

    function test_DepositAndWithdraw() public {
        vault.deposit(100);
        assertEq(vault.totalAssets(), 100);
        vault.withdraw(50);
        assertEq(vault.totalAssets(), 50);
    }
}
