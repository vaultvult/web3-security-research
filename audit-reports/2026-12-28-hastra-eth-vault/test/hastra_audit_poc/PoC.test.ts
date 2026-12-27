import { expect } from "chai";
import { ethers, upgrades } from "hardhat";
import { SignerWithAddress } from "@nomicfoundation/hardhat-ethers/signers";
import { YieldVault, StakingVault, MockUSDC } from "../../typechain-types";

/**
 * Audit PoC tests for hastra-eth-vault @ 83eaf17
 */
describe("Hastra Audit PoCs", function () {
    let yieldVault: YieldVault;
    let stakingVault: StakingVault;
    let usdc: MockUSDC;

    let owner: SignerWithAddress;
    let user: SignerWithAddress;
    let attacker: SignerWithAddress;
    let redeemVault: SignerWithAddress;
    let whitelistDest: SignerWithAddress;

    const USDC = (n: string) => ethers.parseUnits(n, 6);

    beforeEach(async function () {
        [owner, user, attacker, redeemVault, whitelistDest] = await ethers.getSigners();

        const MockUSDCFactory = await ethers.getContractFactory("MockUSDC");
        usdc = await MockUSDCFactory.deploy();
        await usdc.waitForDeployment();

        await usdc.mint(user.address, USDC("1000000"));
        await usdc.mint(attacker.address, USDC("1000000"));
        await usdc.mint(redeemVault.address, USDC("1000000"));

        // YieldVault: 6 args (asset, name, symbol, admin, redeemVault, initialWhitelist)
        const YieldVaultFactory = await ethers.getContractFactory("YieldVault");
        yieldVault = await upgrades.deployProxy(
            YieldVaultFactory,
            [
                await usdc.getAddress(),
                "Wrapped Yield Secured",
                "wYLDS",
                owner.address,
                redeemVault.address,
                whitelistDest.address,
            ],
            { kind: "uups" }
        ) as unknown as YieldVault;
        await yieldVault.waitForDeployment();

        const REWARDS_ADMIN_ROLE = await yieldVault.REWARDS_ADMIN_ROLE();
        const WITHDRAWAL_ADMIN_ROLE = await yieldVault.WITHDRAWAL_ADMIN_ROLE();
        const WHITELIST_ADMIN_ROLE = await yieldVault.WHITELIST_ADMIN_ROLE();

        await yieldVault.connect(owner).grantRole(REWARDS_ADMIN_ROLE, owner.address);
        await yieldVault.connect(owner).grantRole(WITHDRAWAL_ADMIN_ROLE, owner.address);
        await yieldVault.connect(owner).grantRole(WHITELIST_ADMIN_ROLE, owner.address);

        // StakingVault: 5 args (asset, name, symbol, admin, yieldVault)
        const StakingVaultFactory = await ethers.getContractFactory("StakingVault");
        stakingVault = await upgrades.deployProxy(
            StakingVaultFactory,
            [
                await yieldVault.getAddress(),
                "Prime Staked YLDS",
                "PRIME",
                owner.address,
                await yieldVault.getAddress(),
            ],
            { kind: "uups" }
        ) as unknown as StakingVault;
        await stakingVault.waitForDeployment();

        const YIELD_VAULT_REWARDS_ADMIN_ROLE = await yieldVault.REWARDS_ADMIN_ROLE();
        const STAKING_REWARDS_ADMIN_ROLE = await stakingVault.REWARDS_ADMIN_ROLE();

        await yieldVault.connect(owner).grantRole(YIELD_VAULT_REWARDS_ADMIN_ROLE, await stakingVault.getAddress());
        await stakingVault.connect(owner).grantRole(STAKING_REWARDS_ADMIN_ROLE, owner.address);
    });

    // ============================================================
    // M-01: Admin-gated completeRedeem -> liveness/censorship risk
    // ============================================================
    it("M-01: user cannot complete their own redemption; USDC exit depends on REWARDS_ADMIN", async function () {
        await usdc.connect(user).approve(await yieldVault.getAddress(), USDC("1000"));
        await yieldVault.connect(user).deposit(USDC("1000"), user.address);

        await yieldVault.connect(user).requestRedeem(USDC("1000"));
        const pending = await yieldVault.getPendingRedemption(user.address);
        expect(pending.shares).to.equal(USDC("1000"));

        // User cannot complete their own redemption
        await expect(
            yieldVault.connect(user).completeRedeem(user.address)
        ).to.be.reverted;

        // Third party cannot either
        await expect(
            yieldVault.connect(attacker).completeRedeem(user.address)
        ).to.be.reverted;

        // Only self-service exit is cancelRedeem (returns shares, not USDC)
        const usdcBefore = await usdc.balanceOf(user.address);
        await yieldVault.connect(user).cancelRedeem();
        const usdcAfter = await usdc.balanceOf(user.address);
        expect(usdcAfter).to.equal(usdcBefore);
        expect(await yieldVault.balanceOf(user.address)).to.equal(USDC("1000"));
    });

    // ============================================================
    // L-01: V1 claimRewards does not enforce epoch.totalRewards
    // ============================================================
    it("L-01: claimRewards mints leaf amount even if it exceeds epoch.totalRewards", async function () {
        const amount = USDC("200");
        const totalRewards = USDC("100");
        const epochIndex = 0;

        const abi = ethers.AbiCoder.defaultAbiCoder();
        const inner = ethers.keccak256(
            abi.encode(["address", "uint256", "uint256"], [user.address, amount, epochIndex])
        );
        const leaf = ethers.keccak256(inner);

        await yieldVault.connect(owner).createRewardsEpoch(epochIndex, leaf, totalRewards);

        await yieldVault.connect(user).claimRewards(epochIndex, amount, []);
        expect(await yieldVault.balanceOf(user.address)).to.equal(amount);
    });

    // ============================================================
    // L-02: depositWithPermit swallows permit errors
    // ============================================================
    it("L-02: depositWithPermit silently succeeds with an invalid permit when allowance exists", async function () {
        await usdc.connect(user).approve(await yieldVault.getAddress(), USDC("500"));
        const before = await yieldVault.balanceOf(user.address);

        // Expired deadline, v=0, r=0, s=0 — invalid permit signature
        await yieldVault.connect(user).depositWithPermit(
            USDC("500"),
            user.address,
            1,
            0,
            ethers.ZeroHash,
            ethers.ZeroHash
        );

        const after = await yieldVault.balanceOf(user.address);
        expect(after - before).to.equal(USDC("500"));
    });
});
