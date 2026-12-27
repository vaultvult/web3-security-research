# NUVA nvYLDS Bridge — Self-Initiated Review (2026-12-28)

Targets (Ethereum mainnet, verified source):
- Depositor: 0xCB74517bfDe9Af6692C5C7D4A125b20bA7FA14D5
- Withdrawal: 0xBB2f90A20AbC107161c0C66e2f7015bdb1D2c2f9
- CustomToken (nvYLDS): 0x5965f8e28eC14B58E49569f382A50F4f0B238327

Outcome: 0 Critical / 0 High / 0 Medium / 0 Low; 2 Informational notes. All permissionless behaviour verified via 6 passing Foundry tests (AML signature binding, replay guard, expiry, destination allowlist, burn role gate).

Artifacts:
- AUDIT_REPORT.md
- test/YldsDepositorWithdrawal.t.sol
