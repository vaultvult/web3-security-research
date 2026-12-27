# Security Audit Report — NUVA nvPRIME Vault

| Field | Value |
|---|---|
| **Protocol / Target** | NUVA Finance — nvPRIME ERC-4626 vault (proxy 0xC360...87D1) |
| **Source** | Mainnet verified source (Etherscan) |
| **Implementation** | 0x7abb7b7ca500bceb4f1936820bf34d7481b9a652 |
| **Auditor** | vaultvult (Emmanuel Williams) |
| **Date** | 2026-12-28 |
| **Classification** | Self-initiated public review (RWA/ERC-4626 vault) |

---

## 1. Executive Summary

NuvaVault is a UUPS-upgradeable ERC-4626 vault with a pinned 1:1 share price (`sharesPerAsset = 10 ** decimalsOffset = 10^12` raw share units per raw asset unit). It uses OpenZeppelin ERC4626Upgradeable, ERC20PermitUpgradeable, Ownable2StepUpgradeable, AccessControlEnumerableUpgradeable, and a 48-slot storage gap. The previous AML signature flow is deprecated and ignored on-chain.

The review focused on the permissionless surface (deposit, mint, withdraw, redeem, permit helpers) and upgrade/ownership controls. One low-severity rounding issue was confirmed with a Foundry PoC. No unprivileged theft or insolvency bug was found.

### Summary of Findings

| Severity | Count |
|---|---|
| Critical | 0 |
| High | 0 |
| Medium | 0 |
| Low | 1 |
| Informational | 3 |

---

## 2. Scope

In scope:
- NuvaVault.sol at implementation 0x7abb7b7ca500bceb4f1936820bf34d7481b9a652

Out of scope:
- NUVA Depositor, Withdrawal, CustomToken (reviewed separately)
- Admin/owner keys, off-chain AML signer, proxy admin operations

---

## 3. Findings

### [L-01] Sub-offset share redemptions silently burn shares for 0 assets

| Field | Value |
|---|---|
| **Severity** | Low |
| **Category** | Rounding / Dust loss |
| **Location** | NuvaVault.sol — _convertToAssets + OZ ERC4626Upgradeable.redeem |
| **Status** | Open |

**Summary**
Because decimalsOffset = 12, 1 asset unit = 10^12 raw share units. `_convertToAssets(shares, Floor)` computes `floor(shares / 10^12)`. Any `redeem(shares)` where `shares < 10^12` yields `assets = 0`; OZ's `redeem` does not revert on `assets == 0`, so the vault burns the caller's shares and transfers nothing.

**Vulnerability Detail**

    function _convertToAssets(uint256 shares, Math.Rounding rounding)
        internal pure override returns (uint256) {
        return Math.mulDiv(shares, 1, sharesPerAsset(), rounding);
    }

OZ redeem:

    uint256 assets = previewRedeem(shares); // floor(shares / 1e12)
    _withdraw(_msgSender(), receiver, owner, assets, shares);

`_withdraw` burns `shares` and transfers `assets = 0`. No guard.

**Impact**
Any caller redeeming sub-10^12 share units loses those shares and receives 0 assets. Not attacker-profitable; classified Low.

**Proof of Concept**
`test/NuvaVaultRedeemRounding.t.sol`:
- Deploy NuvaVault behind a minimal ERC-1967-style proxy, initialize with a 6-decimal mock asset.
- Deposit 1 USDC -> receives 1e18 shares.
- `redeem(999_999_999_999)` -> returns 0 assets, burns shares.
- Test passes: `test_L01_RedeemDustBurnsSharesForZeroAssets`.

**Recommendation**
- Add a guard in an overridden `redeem`: `require(assets > 0 || shares == 0, "zero assets out");`
- Or enforce a minimum redeem amount equal to sharesPerAsset().
- Or document that any redeem below 10^12 share units is economically equivalent to a burn/donation.

---

### [I-01] depositWithPermit / redeemWithPermit swallow permit failures

depositWithPermit, depositWithPermitUnchecked, redeemWithPermit, redeemWithPermitUnchecked, withdrawWithPermit all wrap `IERC20Permit.permit(...)` in `try/catch {}`. Invalid or expired permits are silently ignored and the flow proceeds on existing allowance. Griefable (nonce consumption), misleading reverts. No fund loss.

**Recommendation:** revert on permit failure, or emit an event; separate "permit-optional" variants explicitly.

---

### [I-02] totalAssets() is pinned to totalSupply / 1e12 — not actual held balance

totalAssets() returns `_convertToAssets(totalSupply(), Floor)` (not balanceOf). This decouples totalAssets() from real holdings — insolvency will not surface via totalAssets(). The contract exposes heldAssets(), requiredAssets(), excessAssets() for monitoring. Design choice, but any off-chain or third-party integration reading totalAssets() will mis-report insolvency.

**Recommendation:** document that totalAssets() is the pinned backing and monitoring must use heldAssets() / requiredAssets().

---

### [I-03] _getDomainSeparator(), DEPOSIT_TYPEHASH, REDEEM_TYPEHASH are unused

The AML flow was removed; these are dead code and can be deleted in a future version. No security impact.

---

## 4. Verified Mitigations

- Inflation attack protection: `_decimalsOffset() = 12` plus pinned conversions — donations cannot move the share price.
- Upgrade authorization: `_authorizeUpgrade` is `onlyOwner`; `Ownable2StepUpgradeable` used; `renounceOwnership` disabled.
- Storage layout: `uint256[48] __gap` reserved; deprecated fields carry `@custom:oz-renamed-from` annotations.
- ERC-4626 rounding directions: previewMint rounds assets up, previewRedeem rounds assets down.
- maxDeposit cap prevents share-amount overflow.

---

## 5. Trust Assumptions

- Owner / UPGRADER is trusted (assumed OZ Timelock / multisig).
- AML flow is off-chain; no on-chain AML enforcement in NuvaVault.
- Proxy admin operations and implementation upgrades are out of scope.

---

## 6. Disclaimer

Self-initiated educational/portfolio review. Not a guarantee of security. Protocol teams should engage a professional audit firm.

---

## 7. Contact

- GitHub: github.com/vaultvult
- X: @tradarsoy
