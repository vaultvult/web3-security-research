# Security Audit Report — SolarVault (Practice)

| Field | Value |
|---|---|
| Protocol / Target | SolarVault (DePIN RWA yield vault starter) |
| Repository | github.com/vaultvult/web3-security-research |
| Commit / Tag Audited | 1de1c96 |
| Auditor | vaultvult (Emmanuel Williams) |
| Date | 2026-12-27 |
| Classification | Self-initiated practice audit (educational) |

---

## 1. Executive Summary

SolarVault is a minimal DePIN/RWA yield vault starter used to practice audit workflows. It implements deposit and withdraw with 1:1 share minting and proportional withdrawal. The contract is intentionally simple and contains accounting and input-handling weaknesses relevant to production RWA vaults.

### Summary of Findings

| Severity | Count |
|---|---|
| Critical | 0 |
| High | 0 |
| Medium | 1 |
| Low | 1 |
| Informational | 1 |

### Scope

In scope:
- `src/SolarVault.sol`

Out of scope:
- External dependencies, off-chain infrastructure

---

## 2. Methodology

- Manual review against SWC Registry and DePIN/RWA checklist
- Foundry unit tests + PoC reproduction
- Static reasoning over share accounting invariants

---

## 3. Findings

### [M-01] Withdraw rounding can trap dust and skew accounting

| Field | Value |
|---|---|
| Severity | Medium |
| Category | Accounting / Rounding |
| Location | `src/SolarVault.sol:withdraw` |
| Status | Open |

**Summary**
`withdraw` computes `assets = (shareAmount * totalAssets) / totalShares` with integer division. When `totalAssets < totalShares` or share amounts are small, rounding down can mint 0 assets for burned shares, trapping value and enabling griefing.

**Vulnerability Detail**
Integer division truncates toward zero. If share price is fractional, a user burning 1 share may receive 0 assets while their shares are destroyed.

**Impact**
Loss of user funds to rounding; repeated small withdrawals can lock dust permanently.

**Proof of Concept**
See `test_M01_WithdrawRounding` in `test/SolarVault.t.sol`.

**Recommendation**
Use ERC-4626-style virtual shares/assets offset or round in favor of the vault, and require `assets > 0`.

---

### [L-01] Missing zero-share / zero-amount guards on withdraw

| Field | Value |
|---|---|
| Severity | Low |
| Category | Input Validation |
| Location | `src/SolarVault.sol:withdraw` |
| Status | Open |

**Summary**
`withdraw(0)` is allowed and mutates state unnecessarily. More importantly, there is no explicit guard for `totalShares == 0` if the function is later refactored.

**Impact**
Minor gas waste and fragile invariants.

**Recommendation**
Add `require(shareAmount > 0, "zero shares")` and assert `totalShares > 0`.

---

### [I-01] 1:1 share minting ignores donated assets (inflation vector in production)

| Field | Value |
|---|---|
| Severity | Informational |
| Category | Economic / ERC-4626 |
| Location | `src/SolarVault.sol:deposit` |
| Status | Open |

**Summary**
`deposit` mints `amount` shares regardless of existing `totalAssets / totalShares`. In a production vault that accepts direct token donations, this enables first-depositor inflation attacks.

**Recommendation**
Adopt ERC-4626 with virtual offset, or track assets via internal accounting only.

---

## 4. DePIN / RWA Attack Surface Reviewed

- Device or oracle operator authentication: N/A in stub
- Reward accounting and double-claim: reviewed, no reward loop yet
- Asset freeze / pause bypass: N/A
- Off-chain data freshness: N/A
- Tokenization invariants: partial (shares only)
- Access control: no roles in stub
- Upgradeability: none

---

## 5. Disclaimer

Self-initiated educational review. Not a guarantee of security.

---

## 6. Contact

- GitHub: github.com/vaultvult
- X: @tradarsoy
