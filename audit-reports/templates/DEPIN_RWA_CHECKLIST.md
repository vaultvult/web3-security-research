# DePIN / RWA Smart Contract Audit Checklist

## 1. Device and Operator Authentication
- [ ] Operator allowlist can be bypassed or self-enrolled
- [ ] Device signatures replayable (missing nonce, chainId, or deadline)
- [ ] Unauthorized device freeze or unfreeze
- [ ] EIP-712 domain separator missing or mutable

## 2. Data and Oracle Freshness
- [ ] Stale oracle data accepted for settlement
- [ ] Missing deviation bounds on reported yield or usage
- [ ] Single point of failure with no fallback oracle

## 3. Accounting and Yield Vaults
- [ ] Rounding errors in share calculation (first depositor / inflation attack)
- [ ] Double-claim of yield or rewards
- [ ] Fee-on-transfer token accounting mismatch
- [ ] Share price manipulation via direct donation

## 4. Tokenization
- [ ] Fractionalization allows unauthorized transfer
- [ ] Metadata or ownership mismatch with physical asset state
- [ ] Reentrancy in mint, burn, or claim flows

## 5. Access Control and Admin
- [ ] Missing onlyRole or two-step ownership transfer
- [ ] Centralization risk: admin can drain vault or freeze indefinitely
- [ ] Uninitialized implementation or proxy storage collision

## 6. Economic and DePIN-Specific
- [ ] Revenue split manipulation (e.g. 90/10 yield split)
- [ ] Sybil device registration
- [ ] Reward farming via fake device IDs
