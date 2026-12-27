# Security Audit Report - [Protocol Name]

| Field | Value |
|---|---|
| Protocol / Target | [Protocol Name] |
| Repository | [GitHub URL] |
| Commit / Tag Audited | [commit hash] |
| Auditor | vaultvult (Emmanuel Williams) |
| Date | YYYY-MM-DD |
| Classification | Self-initiated public audit / Contest submission |

---

## 1. Executive Summary

Write 2 to 4 sentences: what the protocol does, what was audited, overall posture, and the top finding.

### Summary of Findings

| Severity | Count |
|---|---|
| Critical | 0 |
| High | 0 |
| Medium | 0 |
| Low | 0 |
| Informational | 0 |

### Scope

In scope:
- src/Contract.sol

Out of scope:
- External dependencies, off-chain infrastructure, frontend

---

## 2. Methodology

- Manual line-by-line review against SWC Registry and DePIN/RWA checklist
- Static analysis with Slither and Aderyn
- Fuzz testing with Foundry
- PoC reproduction for High and Critical findings

---

## 3. Findings

### [H-01] Finding Title

| Field | Value |
|---|---|
| Severity | High |
| Category | Reentrancy / Access Control / Oracle / Accounting |
| Location | src/Contract.sol:L10-L20 |
| Status | Open |

**Summary**
Plain-language explanation of the bug.

**Vulnerability Detail**
Root cause, state variables, preconditions.

**Impact**
What the attacker can do; quantify if possible.

**Proof of Concept**

function test_H01_PoC() public {
    // setup -> attack -> assert
}

**Recommendation**
Specific fix, ideally a diff.

---

## 4. DePIN / RWA Attack Surface Reviewed

- Device or oracle operator authentication
- Reward accounting and double-claim / rounding in yield vaults
- Asset freeze / pause bypass
- Off-chain data freshness and staleness
- Tokenization / fractionalization invariants
- Access control on admin / oracle / settler roles
- Upgradeability storage collisions

---

## 5. Disclaimer

Self-initiated educational and portfolio review. Not a guarantee of security.

---

## 6. Contact

- GitHub: github.com/vaultvult
- X: @tradarsoy
