# Provenance Hastra ETH Vault — Self-Initiated Audit (2026-12-28)

Target: github.com/provenance-io/hastra-eth-vault @ 83eaf17

This folder contains only our audit artifacts:

- AUDIT_REPORT.md — findings (M-01, L-01, L-02, I-01), verified mitigations, trust assumptions
- test/hastra_audit_poc/PoC.test.ts — Hardhat PoCs

To reproduce:
1. git clone https://github.com/provenance-io/hastra-eth-vault.git
2. git checkout 83eaf1749ba858f6f1760eb41a7c2aca5fec2ddc
3. npm install && npx hardhat compile
4. Copy test/hastra_audit_poc/PoC.test.ts into the cloned repo's test/ folder
5. npx hardhat test test/hastra_audit_poc/PoC.test.ts
