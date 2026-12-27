# Security Audit Report — Provenance Hastra ETH Vault

| Field | Value |
|---|---|
| **Protocol / Target** | Provenance `hastra-eth-vault` (wYLDS YieldVault, PRIME StakingVault, NAV engines) |
| **Repository** | https://github.com/provenance-io/hastra-eth-vault |
| **Commit / Tag Audited** | `83eaf1749ba858f6f1760eb41a7c2aca5fec2ddc` |
| **Auditor** | vaultvult (Emmanuel Williams) |
| **Date** | 2026-12-28 |
| **Classification** | Self-initiated public review (RWA/ERC-4626 vault) |

---

## 1. Executive Summary

`hastra-eth-vault` implements two ERC-4626-style vaults for tokenized real-world assets: a 1:1 USDC/wYLDS yield vault with two-step redemption, merkle rewards, and whitelist-gated USDC withdrawal, plus a staking vault that accepts wYLDS and mints PRIME using an oracle-fed NAV. The code is well-tested (487 Hardhat tests), follows CEI in critical paths, uses `nonReentrant`, and has explicit inflation-attack protection via internal accounting (`_totalManagedAssets`).

The review focused on DePIN/RWA-specific surfaces: two-step redemption, merkle rewards, freeze/whitelist controls, oracle NAV, and upgradeability. Three findings were confirmed with reproducible PoCs. No direct theft-of-funds vulnerability was identified; findings are primarily **centralization/liveness** and **defense-in-depth** gaps.

### Summary of Findings

| Severity | Count |
|---|---|
| Critical | 0 |
| High | 0 |
| Medium | 1 |
| Low | 2 |
| Informational | 1 |

### Scope

In scope (reviewed at commit `83eaf17`):
- `contracts/YieldVault.sol`
- `contracts/YieldVaultV2.sol`
- `contracts/StakingVault.sol`
- `contracts/chainlink/HastraNavEngine*.sol`

Out of scope:
- OpenZeppelin upgradeable base contracts, `MockUSDC`, deployment scripts
- Off-chain admin key management, `redeemVault` funding operations

---

## 2. Methodology

- Manual line-by-line review against SWC Registry and DePIN/RWA checklist
- Reproduced `npm test` baseline (487 passing)
- Wrote isolated PoC tests in `test/hastra_audit_poc/PoC.test.ts`
- Verified mitigations claimed in code comments and test names

**Tools:** Hardhat, TypeScript/ethers v6, OpenZeppelin upgrades plugin

---

## 3. Findings

### [M-01] Admin-gated `completeRedeem` creates liveness / censorship risk on USDC exits

| Field | Value |
|---|---|
| **Severity** | Medium |
| **Category** | Centralization / Liveness |
| **Location** | `contracts/YieldVault.sol:235` |
| **Status** | Open (design/trust assumption) |

**Summary**
`YieldVault` disables standard `withdraw`/`redeem` (both revert) and requires a two-step flow: user calls `requestRedeem(shares)`, then an account holding `REWARDS_ADMIN_ROLE` must call `completeRedeem(user)`. Users cannot force-convert wYLDS back to USDC without the admin.

**Vulnerability Detail**
- `requestRedeem` transfers shares into the vault and records a `PendingRedemption`.
- `completeRedeem` is `onlyRole(REWARDS_ADMIN_ROLE)` and explicitly checks `frozen[user]`.
- The only user-callable exit is `cancelRedeem()`, which returns shares (not USDC).
- If the admin key is lost, unavailable, or censoring, the user remains locked in wYLDS. V2 (`YieldVaultV2.sol`) splits the role into `REDEEM_OPERATOR_ROLE` but remains admin-gated.

**Impact**
Users cannot redeem to USDC without an active, cooperative `REWARDS_ADMIN`. This is a liveness/censorship risk, not direct fund loss (shares can be recovered via `cancelRedeem`).

**Proof of Concept**
`test/hastra_audit_poc/PoC.test.ts` — test `M-01`:
- User deposits 1000 USDC, calls `requestRedeem`.
- `completeRedeem` reverts for the user and for an arbitrary third party.
- `cancelRedeem` restores shares; USDC balance is unchanged.

**Recommendation**
- Document the admin-gated exit as an explicit trust assumption in the README and user-facing docs.
- In V2, consider a permissionless fallback path after a timeout (e.g., user can claim from `redeemVault` directly after N days if the operator fails to act), or move `redeemVault` funding into a public vault where users can self-complete.
- Ensure `REDEEM_OPERATOR_ROLE` is held by a multisig + timelock and has documented SLAs.

---

### [L-01] V1 `claimRewards` does not enforce `epoch.totalRewards`

| Field | Value |
|---|---|
| **Severity** | Low |
| **Category** | Accounting / Trust in merkle root |
| **Location** | `contracts/YieldVault.sol:297-320` |
| **Status** | Mitigated in V2 (`YieldVaultV2.sol` caps) |

**Summary**
`claimRewards` verifies a merkle proof for `(msg.sender, amount, epochIndex)` and mints `amount` wYLDS. It never checks `amount <= epoch.totalRewards` or tracks cumulative claims per epoch. Safety relies entirely on the `REWARDS_ADMIN` authoring a correct merkle root whose leaf amounts sum to at most `totalRewards`.

**Vulnerability Detail**
- `createRewardsEpoch` stores `totalRewards` but `claimRewards` never reads it.
- Per-user double-claim is prevented by `claimedRewards[keccak256(msg.sender, epochIndex)]`.
- A mis-authored root (e.g., wrong amounts, duplicated user leaves with different amounts) can result in over-minting beyond the intended epoch budget. V2 (`YieldVaultV2.sol`) adds `maxEpochCap` and cumulative per-epoch tracking.

**Impact**
Over-minting of wYLDS (dilution) if the admin publishes a bad merkle root. No external attacker can exploit without a valid leaf in the root.

**Proof of Concept**
`test/hastra_audit_poc/PoC.test.ts` — test `L-01`:
- Root encodes a single leaf for `(user, 200 USDC, epoch 0)`.
- Epoch created with `totalRewards = 100 USDC`.
- `claimRewards` succeeds and mints 200 wYLDS.

**Recommendation**
- Enforce `if (amount > epoch.totalRewards) revert` at minimum.
- Track `epochClaimed[epochIndex] += amount` and revert if it exceeds `epoch.totalRewards`.
- Or upgrade to `YieldVaultV2` and initialize `maxEpochCap` / `firstCappedEpoch` before creating any new epochs.

---

### [L-02] `depositWithPermit` swallows permit errors

| Field | Value |
|---|---|
| **Severity** | Low |
| **Category** | Input validation / UX / griefing |
| **Location** | `contracts/YieldVault.sol:171-183`, `contracts/StakingVault.sol:219-231` |
| **Status** | Open (intentional per code comment) |

**Summary**
`depositWithPermit` wraps `IERC20Permit(asset()).permit(...)` in `try/catch {}`. Any permit failure — expired deadline, invalid signature, already-consumed nonce — is silently ignored, and the function proceeds to `super.deposit`. If the user already has sufficient allowance, the deposit succeeds; if not, it reverts later inside `transferFrom` with a generic error.

**Vulnerability Detail**
- The catch-all masks the real cause (expired signature vs. consumed nonce vs. bad signature).
- An attacker who observes a valid permit signature in the mempool can submit it first via `permit` (or `depositWithPermit`) to consume the nonce. The victim's `depositWithPermit` then continues only if allowance is already set; otherwise it reverts inside `transferFrom`. No funds are stolen, but the victim's transaction fails unexpectedly.

**Impact**
Denial-of-service / griefing of a victim's deposit transaction; misleading revert reason. No direct fund loss.

**Proof of Concept**
`test/hastra_audit_poc/PoC.test.ts` — test `L-02`:
- User sets a normal allowance of 500 USDC.
- Calls `depositWithPermit` with an expired deadline (1) and zero signature.
- Call succeeds and mints 500 wYLDS — invalid permit silently ignored.

**Recommendation**
- Only swallow the specific "permit already used" case, or verify `IERC20(asset()).allowance(msg.sender, address(this)) >= assets` before/after the `try`.
- Emit an event when permit fails so off-chain monitoring can detect it.
- Alternatively, require `permit` success and document that users with existing allowances should call `deposit()` instead.

---

### [I-01] Whitelist mapping / array desync risk across upgrades

| Field | Value |
|---|---|
| **Severity** | Informational |
| **Category** | Upgradeability / State consistency |
| **Location** | `contracts/YieldVault.sol:377-406` |
| **Status** | Open (current code is consistent) |

**Summary**
Whitelist state is stored in both `mapping(address => bool) whitelistedAddresses` and `address[] _whitelistArray`. `addToWhitelist` and `removeFromWhitelist` keep both in sync in the current implementation. However, the test suite explicitly asserts a revert path `AddressNotFoundInWhitelistArray` on mapping/array desync, showing the team treats desync as a realistic state. A future upgrade that mutates one structure without the other (or reinitializes `_whitelistArray` while preserving the mapping) would break `removeFromWhitelist` and could leave `withdrawUSDC` authorization (`whitelistedAddresses[to]`) inconsistent with the enumerable list.

**Recommendation**
- Consider deriving `isWhitelisted` from the mapping only (already the case) and treat the array as a non-authoritative view.
- If a V2 adds/removes whitelist entries in `initializeV2`, reconcile both structures explicitly and add an invariant test.
- Add a Foundry invariant or Hardhat property test: `∀a: whitelistedAddresses[a] == exists in _whitelistArray`.

---

## 4. Verified Mitigations

- **`_update` freeze guard**: both `from` and `to` are checked; transfers to/from frozen accounts revert.
- **`completeRedeem` frozen payout guard**: explicit `if (frozen[user]) revert` before transferring USDC (since USDC is not a vault share, `_update` wouldn't cover it).
- **`distributeRewards` CEI**: state updated before external `mintRewards`, protected by `nonReentrant`.
- **Inflation-attack protection**: `StakingVault` tracks `_totalManagedAssets` internally; direct token donations do not move share price.
- **`requestRedeem` re-entry / double-request guard**: `pendingRedemptions[msg.sender].shares != 0` check and `nonReentrant`.
- **Reward distribution caps** (StakingVault): cooldown, per-call cap, lifetime cap, BPS cap.
- **Whitelist last-address guard**: `_whitelistArray.length <= 1` prevents removing the only whitelisted destination.

---

## 5. Trust Assumptions

- `REWARDS_ADMIN`, `REDEEM_OPERATOR` (V2), `WITHDRAWAL_ADMIN`, `WHITELIST_ADMIN`, `FREEZE_ADMIN`, `UPGRADER`, and `DEFAULT_ADMIN` keys are assumed honest and operational.
- `redeemVault` is assumed to be funded with sufficient USDC before `completeRedeem` calls.
- The NAV oracle (`HastraNavEngine*`) and its updater are assumed honest; `getVerifiedNav` reverts on zero/negative rates and enforces rate-delta and cooldown guards in V2.
- UUPS upgrades are assumed to be performed by a multisig/timelock (separate deployment concern).

---

## 6. Disclaimer

Self-initiated educational/portfolio review. Not a guarantee of security. Protocol teams should engage a professional audit firm before production changes.

---

## 7. Contact

- GitHub: github.com/vaultvult
- X: @tradarsoy
