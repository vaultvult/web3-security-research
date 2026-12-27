# Security Audit Report — NUVA DedicatedVaultRouter & RedemptionProxy

| Field | Value |
|---|---|
| **Protocol / Target** | NUVA Finance — `DedicatedVaultRouter` + `RedemptionProxy` |
| **Proxy** | `0x50AE1e4A612A4623b747aEeFb30aFBA82804e12c` |
| **Implementations** | Router `0x027207e16e2bb920dc89aa9fef7826e23091588a` · Proxy `0x4f8f50EF2706e62c3B52aAA2D7174Ca5b06Ba157` |
| **Source** | Mainnet verified source (Etherscan) |
| **Auditor** | vaultvult (Emmanuel Williams) |
| **Date** | 2026-12-28 |
| **Classification** | Self-initiated post-audit verification (RWA multi-hop redemption flow) |

---

## 1. Executive Summary

`DedicatedVaultRouter` coordinates multi-hop deposits (`USDC -> YieldVault -> StakingVault -> NuvaVault`) and asynchronous redemptions via disposable `RedemptionProxy` clones. A keeper accepts or rejects pending requests; users can reclaim shares after deadline or self-rescue funds after 7 days.

This review verified whether the fixes from the prior Sherlock / Halborn engagements landed on the deployed implementation (`0x0272...`). **All previously flagged redemption issues are mitigated in the current bytecode.** No unprivileged theft, freezing, or insolvency path was identified. Findings are informational only.

### Summary of Findings

| Severity | Count |
|---|---|
| Critical | 0 |
| High | 0 |
| Medium | 0 |
| Low | 0 |
| Informational | 3 |

---

## 2. Scope

In scope:
- `DedicatedVaultRouter.sol` @ `0x027207e16e2bb920dc89aa9fef7826e23091588a` (behind proxy `0x50AE...`)
- `RedemptionProxy.sol` @ `0x4f8f50EF2706e62c3B52aAA2D7174Ca5b06Ba157`

Out of scope:
- NuvaVault, Depositor, Withdrawal, CustomToken (reviewed separately)
- Off-chain keeper / AML ops, admin keys, proxy upgrade execution

---

## 3. Verified Mitigations (Prior Issues Confirmed Fixed)

1. **Multi-hop slippage on async redeem**
   `RedemptionProxy.triggerRedeem(_amountNuvaShares, _minAssetsOut)` checks `amountAssetShares < _minAssetsOut` and reverts with `SlippageExceeded`. The user-supplied `minAssetsOut` is stored in `UserFunds` and passed by `_doAcceptRedeemRequest`.

2. **Orphaned sweep mapping (Sherlock H-1)**
   `sweepRedemptions` deletes `redemptionProxyToUser[proxy]` **only** when `IERC20(asset).balanceOf(proxyAddress) == 0`. Partial sweeps leave the mapping intact so keepers can sweep the remainder later. If a sweep call fails, the `try/catch` emits `SweepFailed` and continues the batch without corrupting state.

3. **Stuck redemption recovery**
   - `reclaimExpiredShares(proxy)` lets the user pull back `amountNuvaShares` after `userFunds.deadline` (20h default, 24h max).
   - `RedemptionProxy.cancelRedemption()` (user, after 7 days) cancels pending `assetVault` redemption and returns `assetVault` shares.
   - `RedemptionProxy.rescueSweep()` (user, after 7 days) transfers any remaining USDC to the user and sets `userSwept = true` to prevent double-dipping.

4. **Implementation epoch freeze**
   `setRedemptionProxyImplementation` bumps `redemptionImplementationEpoch`. Pending `UserFunds` stamped with an older epoch revert with `RedemptionFrozen()` in `_doAcceptRedeemRequest`, preventing new implementation logic from being applied retroactively.

5. **Clone integrity**
   `_doRequestRedeemUnchecked` validates the freshly cloned proxy's `codehash` against the exact EIP-1167 bytecode for `redemptionProxyImplementation`, and staticcalls `creationTime()` to confirm the interface responds.

6. **Double-spend / double-sweep protection**
   `RedemptionProxy.sweep` returns `0` if `userSwept` or `redemptionCancelled`. `cancelRedemption` sets `redemptionCancelled = true` before external calls (CEI) and reverts if already cancelled. `rescueSweep` requires `amountToSweep > 0` and `creationTime + 7 days`.

7. **Reentrancy**
   All state-mutating router entry points (`deposit*`, `requestRedeem*`, `acceptRedeemRequests`, `rejectRedeemRequests`, `reclaimExpiredShares`, `sweepRedemptions`) carry `nonReentrant`. External self-calls for batch isolation are guarded by `if (msg.sender != address(this)) revert Unauthorized()`.

8. **Access control**
   Keeper-only functions use `onlyRole(KEEPER_ROLE)`. Pause/unpause split between `PAUSER_ROLE` and `RESUMER_ROLE`. `_authorizeUpgrade` is `onlyOwner`. `renounceOwnership` and `renounceRole` are disabled.

---

## 4. Informational Notes

### [I-01] Permit helpers swallow permit failures

`depositWithPermit`, `depositWithPermitUnchecked`, `requestRedeemWithPermit`, `requestRedeemWithPermitUnchecked` wrap `IERC20Permit.permit(...)` in `try/catch {}`. Invalid or expired permits are silently ignored and the call proceeds on existing allowance. Griefable (a front-runner can consume a valid permit nonce, causing the victim's tx to fail in `transferFrom`), but no direct fund loss.

**Recommendation:** emit an event on permit failure or revert explicitly in the non-`Unchecked` variants.

### [I-02] Default 20h deadline vs 24h max

`requestRedeem` and `requestRedeemWithPermit` default `_deadline = block.timestamp + 20 hours`, while `MAX_DEADLINE = 24 hours`. The 4-hour buffer is deliberate, but users using `requestRedeemUnchecked` must remember that `_deadline` must be `> block.timestamp` and `<= block.timestamp + 24h`. No bug — just a UX note worth documenting for integrators.

### [I-03] Storage gap size comment (38 vs 37)

The contract comment notes the current `uint256[38] __gap` is one slot larger than the "correct" 37 to preserve compatibility with an earlier deployment. This is documented by the team; only relevant for future upgrades. Verify storage layout with `openzeppelin-upgrades` before any upgrade touching state variables.

---

## 5. Trust Assumptions

- `KEEPER_ROLE` is trusted to accept/reject and sweep in a timely manner; if offline, users recover via `reclaimExpiredShares` after deadline.
- Owner (Timelock `0xDEa75A312b2F99b5A7558c4636897b39C195E241`, `minDelay = 172800` = 2 days) is trusted for upgrades and config.
- `assetVault` (`0x6aD038cA6C04e885630851278ca0a856Ad9a66Cc` — Hastra wYLDS vault) and `stakingVault` / `nuvaVault` are trusted upstream components; their own behaviour is out of scope here.
- Off-chain AML flow was removed from on-chain enforcement; no signature gate exists on `DedicatedVaultRouter` anymore.

---

## 6. Disclaimer

Self-initiated educational/portfolio review. Not a guarantee of security. Protocol teams should engage a professional audit firm before changes.

---

## 7. Contact

- GitHub: github.com/vaultvult
- X: @tradarsoy
