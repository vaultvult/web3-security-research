# NUVA nvPRIME Vault — Self-Initiated Audit (2026-12-28)

Target: NUVA nvPRIME vault proxy 0xC360e625F19A7ea47e47810B13E386221d5187D1
Implementation: 0x7abb7b7ca500bceb4f1936820bf34d7481b9a652 (verified on Etherscan)

Artifacts:
- AUDIT_REPORT.md
- test/NuvaVaultRedeemRounding.t.sol (Foundry PoC)

Reproduce: pull verified source from Etherscan, set up Foundry with extracted `@openzeppelin/contracts-upgradeable`, copy NuvaVault.sol into src/prime/ and the test into test/, then run `forge test -vvv`.
