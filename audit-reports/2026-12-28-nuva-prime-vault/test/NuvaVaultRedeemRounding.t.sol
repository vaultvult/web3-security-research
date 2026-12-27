// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import "forge-std/Test.sol";
import {NuvaVault} from "../src/prime/NuvaVault.sol";
import {MockAsset} from "../src/MockAsset.sol";

/// @dev Minimal UUPS/ERC1967-compatible proxy for testing.
///      Delegates all calls to `implementation`; constructor delegatecalls `initData`.
contract MinimalProxy {
    address public implementation;

    constructor(address _impl, bytes memory _data) {
        implementation = _impl;
        (bool ok, ) = _impl.delegatecall(_data);
        require(ok, "init failed");
    }

    fallback() external payable {
        address impl = implementation;
        assembly {
            calldatacopy(0, 0, calldatasize())
            let result := delegatecall(gas(), impl, 0, calldatasize(), 0, 0)
            returndatacopy(0, 0, returndatasize())
            switch result
            case 0 { revert(0, returndatasize()) }
            default { return(0, returndatasize()) }
        }
    }
}

contract NuvaVaultRedeemRoundingTest is Test {
    NuvaVault vault;
    MockAsset asset;

    address owner = address(this);
    address user  = address(0xBEEF);

    uint256 constant SHARE_UNIT = 1e12; // 10 ** decimalsOffset(12)

    function setUp() public {
        asset = new MockAsset();
        asset.init("Mock USDC", "mUSDC", 6);

        NuvaVault impl = new NuvaVault();

        bytes memory initData = abi.encodeWithSelector(
            NuvaVault.initialize.selector,
            address(asset),
            "Nuva PRIME",
            "nvPRIME",
            owner,
            address(0)
        );

        MinimalProxy proxy = new MinimalProxy(address(impl), initData);
        vault = NuvaVault(payable(address(proxy)));

        asset.mint(user, 100e6); // 100 USDC
        vm.prank(user);
        asset.approve(address(vault), 100e6);
    }

    function test_L01_RedeemDustBurnsSharesForZeroAssets() public {
        // Deposit 1 USDC -> 1e18 shares
        vm.prank(user);
        vault.deposit(1e6, user);

        uint256 shareBal = vault.balanceOf(user);
        assertEq(shareBal, 1e6 * SHARE_UNIT);

        uint256 dustShares = SHARE_UNIT - 1; // 999_999_999_999

        // previewRedeem floors to 0
        assertEq(vault.previewRedeem(dustShares), 0);

        uint256 assetsBefore = asset.balanceOf(user);

        vm.prank(user);
        uint256 assetsOut = vault.redeem(dustShares, user, user);

        // User received 0 assets
        assertEq(assetsOut, 0);
        assertEq(asset.balanceOf(user) - assetsBefore, 0);

        // Shares were burned
        assertEq(vault.balanceOf(user), shareBal - dustShares);
    }
}
