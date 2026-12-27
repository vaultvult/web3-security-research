// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import "forge-std/Test.sol";
import {Depositor} from "../src/ylds/Depositor.sol";
import {Withdrawal} from "../src/ylds/Withdrawal.sol";
import {CustomToken} from "../src/ylds/CustomToken.sol";
import {MockAsset} from "../src/MockAsset.sol";

contract YldsDepositorWithdrawalTest is Test {
    Depositor depositor;
    Withdrawal withdrawal;
    CustomToken shareToken;
    MockAsset usdc;

    address admin = address(0xA11CE);
    address amlSigner;
    uint256 amlSignerPk;
    address manager = address(0xB0B);
    address destination = address(0xD357);
    address user = address(0xBEEF);

    bytes32 constant DEPOSIT_TYPEHASH = keccak256(
        "Deposit(address sender,uint256 amount,address destinationAddress,uint256 deadline)"
    );
    bytes32 constant WITHDRAW_TYPEHASH = keccak256(
        "Withdraw(address sender,uint256 amount,uint256 deadline)"
    );

    function setUp() public {
        (amlSigner, amlSignerPk) = makeAddrAndKey("amlSigner");

        usdc = new MockAsset();
        usdc.init("Mock USDC", "mUSDC", 6);
        usdc.mint(user, 1000e6);

        // CustomToken constructor(admin, decimals): admin gets MINTER_ADMIN_ROLE
        shareToken = new CustomToken("Nuva YLDS", "nvYLDS", admin, 18);

        depositor = new Depositor();
        depositor.initialize(
            address(usdc),
            address(shareToken),
            amlSigner,
            manager
        );

        withdrawal = new Withdrawal();
        withdrawal.initialize(
            address(shareToken),
            address(usdc),
            amlSigner,
            admin
        );

        // manager has DESTINATION_MANAGER_ADMIN_ROLE from initialize; grant role to itself for adding
        vm.startPrank(manager);
        depositor.grantRole(depositor.DESTINATION_MANAGER_ROLE(), manager);
        depositor.addDestinationAddress(destination);
        vm.stopPrank();

        // give admin MINTER_ROLE on shareToken for withdrawal test
        vm.startPrank(admin);
        shareToken.grantRole(shareToken.MINTER_ROLE(), admin);
        vm.stopPrank();
    }

    // ---------- helpers ----------

    function _depositHash(
        address sender,
        uint256 amount,
        address dest,
        uint256 deadline
    ) internal pure returns (bytes32) {
        return keccak256(abi.encode(DEPOSIT_TYPEHASH, sender, amount, dest, deadline));
    }

    function _withdrawHash(
        address sender,
        uint256 amount,
        uint256 deadline
    ) internal pure returns (bytes32) {
        return keccak256(abi.encode(WITHDRAW_TYPEHASH, sender, amount, deadline));
    }

    function _sign(
        bytes32 messageHash,
        address verifyingContract,
        string memory contractName
    ) internal view returns (bytes memory) {
        bytes32 domainSeparator = keccak256(
            abi.encode(
                keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"),
                keccak256(bytes(contractName)),
                keccak256("1"),
                block.chainid,
                verifyingContract
            )
        );
        bytes32 digest = keccak256(
            abi.encodePacked("\x19\x01", domainSeparator, messageHash)
        );
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(amlSignerPk, digest);
        return abi.encodePacked(r, s, v);
    }

    // ---------- Depositor ----------

    function test_Depositor_DepositWithValidAmlSignature() public {
        uint256 amount = 100e6;
        uint256 deadline = block.timestamp + 1 hours;

        bytes32 h = _depositHash(user, amount, destination, deadline);
        bytes memory sig = _sign(h, address(depositor), "Depositor");

        vm.startPrank(user);
        usdc.approve(address(depositor), amount);
        depositor.deposit(amount, destination, sig, deadline);
        vm.stopPrank();

        assertEq(usdc.balanceOf(destination), amount);
    }

    function test_Depositor_RejectsReplayedAmlSignature() public {
        uint256 amount = 100e6;
        uint256 deadline = block.timestamp + 1 hours;

        bytes32 h = _depositHash(user, amount, destination, deadline);
        bytes memory sig = _sign(h, address(depositor), "Depositor");

        vm.startPrank(user);
        usdc.approve(address(depositor), amount);
        depositor.deposit(amount, destination, sig, deadline);

        usdc.approve(address(depositor), amount);
        vm.expectRevert();
        depositor.deposit(amount, destination, sig, deadline);
        vm.stopPrank();
    }

    function test_Depositor_RejectsExpiredAmlSignature() public {
        uint256 amount = 100e6;
        uint256 deadline = block.timestamp - 1;

        bytes32 h = _depositHash(user, amount, destination, deadline);
        bytes memory sig = _sign(h, address(depositor), "Depositor");

        vm.startPrank(user);
        usdc.approve(address(depositor), amount);
        vm.expectRevert();
        depositor.deposit(amount, destination, sig, deadline);
        vm.stopPrank();
    }

    function test_Depositor_RejectsInvalidDestination() public {
        uint256 amount = 100e6;
        uint256 deadline = block.timestamp + 1 hours;
        address badDest = address(0x9999);

        bytes32 h = _depositHash(user, amount, badDest, deadline);
        bytes memory sig = _sign(h, address(depositor), "Depositor");

        vm.startPrank(user);
        usdc.approve(address(depositor), amount);
        vm.expectRevert();
        depositor.deposit(amount, badDest, sig, deadline);
        vm.stopPrank();
    }

    // ---------- Withdrawal ----------

    function test_Withdrawal_WithdrawWithValidAmlSignature() public {
        uint256 amount = 100e6;

        vm.prank(admin);
        shareToken.mint(user, amount);

        uint256 deadline = block.timestamp + 1 hours;

        bytes32 h = _withdrawHash(user, amount, deadline);
        bytes memory sig = _sign(h, address(withdrawal), "Withdrawal");

        vm.startPrank(user);
        shareToken.approve(address(withdrawal), amount);
        withdrawal.withdraw(amount, sig, deadline);
        vm.stopPrank();

        assertEq(shareToken.balanceOf(address(withdrawal)), amount);
    }

    function test_Withdrawal_BurnRequiresRole() public {
        vm.expectRevert();
        vm.prank(user);
        withdrawal.burn(1, "txhash");
    }
}
