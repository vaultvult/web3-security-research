# Web3 Security Research Portfolio

> **Coins N Coinsequences (vaultvult)** — Web3 Security Researcher & Smart Contract Auditor  
> 🌐 **Entity Hub / Portfolio:** [vaultvult.github.io](https://vaultvult.github.io) · 🐦 [@tradarsoy](https://x.com/tradarsoy) · 🛡️ [GitHub](https://github.com/vaultvult)

Welcome to my security research portfolio. This repository contains Proof-of-Concept (PoC) exploits and write-ups for vulnerabilities I have discovered in both EVM (Solidity) and Solana (Rust) smart contracts.

## 📁 Repository Structure

### 1. `solana-rust-security`
- **Language:** Rust (Anchor Framework)
- **Vulnerabilities:** Integer Underflow (DoS) & Missing Access Control
- **Impact:** Medium / High
- **Summary:** Rust PoCs demonstrating a math underflow in `buy_exact_sol_in` and an identity spoofing flaw in the `create` instruction on a Solana launchpad contract.

*(For the Solidity/Foundry PoCs, please see my pinned repository: `tenor-labs-solidity`)*

## Audit Reports

See audit-reports/ for templates, the DePIN/RWA checklist, and Foundry audit workspaces.

## Writing

- [Auditing an RWA Vault: 3 Reproducible PoCs in Hardhat (Provenance hastra-eth-vault)](https://dev.to/tradarsoy/auditing-an-rwa-vault-3-reproducible-pocs-in-hardhat-provenance-hastra-eth-vault-4bhp)
- [Auditing NUVA's nvPRIME Vault: Dust Redemption Bug in a Pinned-Price ERC-4626 (Foundry PoC)](https://dev.to/tradarsoy/auditing-nuvas-nvprime-vault-dust-redemption-bug-in-a-pinned-price-erc-4626-foundry-poc-8ek)

- [NUVA DedicatedVaultRouter + RedemptionProxy — Post-Audit Verification](https://github.com/vaultvult/web3-security-research/tree/main/audit-reports/2026-12-28-nuva-router-proxy)

## Audit Reports Index

| Date | Target | Report | PoC |
|---|---|---|---|
| 2026-12-27 | SolarVault (practice) | [report](audit-reports/2026-12-27-depin-rwa-starter/AUDIT_REPORT.md) | [test](audit-reports/2026-12-27-depin-rwa-starter/test/SolarVault.t.sol) |
| 2026-12-28 | Provenance hastra-eth-vault | [report](audit-reports/2026-12-28-hastra-eth-vault/AUDIT_REPORT.md) | [test](audit-reports/2026-12-28-hastra-eth-vault/test/hastra_audit_poc/PoC.test.ts) |
| 2026-12-28 | NUVA nvPRIME vault | [report](audit-reports/2026-12-28-nuva-prime-vault/AUDIT_REPORT.md) | [test](audit-reports/2026-12-28-nuva-prime-vault/test/NuvaVaultRedeemRounding.t.sol) |
| 2026-12-28 | NUVA DedicatedVaultRouter + RedemptionProxy | [report](audit-reports/2026-12-28-nuva-router-proxy/AUDIT_REPORT.md) | read-only verification |
| 2026-12-28 | NUVA nvYLDS bridge (Depositor + Withdrawal) | [report](audit-reports/2026-12-28-nuva-ylds-bridge/AUDIT_REPORT.md) | [test](audit-reports/2026-12-28-nuva-ylds-bridge/test/YldsDepositorWithdrawal.t.sol) |
