# Security Audit Report — NUVA nvYLDS Bridge (Depositor + Withdrawal)

| Field | Value |
|---|---|
| **Protocol / Target** | NUVA Finance — `Depositor` + `Withdrawal` + `CustomToken` (nvYLDS) |
| **Depositor** | `0xCB74517bfDe9Af6692C5C7D4A125b20bA7FA14D5` |
| **Withdrawal** | `0xBB2f90A20AbC107161c0C66e2f7015bdb1D2c2f9` |
| **CustomToken** | `0x5965f8e28eC14B58E49569f382A50F4f0B238327` |
| **Source** | Mainnet verified source (Etherscan) |
| **Auditor** | vaultvult (Emmanuel Williams) |
| **Date** | 2026-12-28 |
| **Classification** | Self-initiated review of permissionless surface (Foundry test suite) |

---

## 1. Executive Summary

The nvYLDS bridge consists of a `Depositor` (USDC -> destination allowlist), a `Withdrawal` contract (nvYLDS shares -> locked in contract, later burned by `BURN_ROLE`), and a `CustomToken` (ERC20 + Permit + AccessControl) with mint and burn.

The permissionless surface is gated by EIP-712 AML signatures that bind `(sender, amount, destination/deadline)`. Used signatures are recorded to prevent replay; expired deadlines revert; destination allowlist blocks arbitrary recipients on deposit; and `burn` is restricted to `BURN_ROLE`.

**No unprivileged theft, bypass, or freezing path was found.** The 6 Foundry tests in this report reproduce the permissionless flows and confirm the guards behave as documented.

### Summary of Findings

| Severity | Count |
|---|---|
| Critical | 0 |
| High | 0 |
| Medium | 0 |
| Low | 0 |
| Informational | 2 |

---

## 2. Scope

In scope:
- `Depositor.sol` @ `0xCB74517bfDe9Af6692C5C7D4A125b20bA7FA14D5`
- `Withdrawal.sol` @ `0xBB2f90A20AbC107161c0C66e2f7015bdb1D2c2f9`
- `CustomToken.sol` @ `0x5965f8e28eC14B58E49569f382A50F4f0B238327`

Out of scope:
- NuvaVault nvPRIME, DedicatedVaultRouter, RedemptionProxy (reviewed separately)
- Off-chain AML signer operations, admin keys

---

## 3. Verified Permissionless Behaviour (Reproduced in Foundry)

The test suite `test/YldsDepositorWithdrawal.t.sol` runs 6 tests against the extracted verified sources:

### Depositor
1. **`test_Depositor_DepositWithValidAmlSignature`** — a user with a valid EIP-712 signature from `amlSigner` over `(user, amount, destination, deadline)` and a whitelisted destination can deposit. USDC is forwarded to the destination address via `safeTransferFrom`.
2. **`test_Depositor_RejectsReplayedAmlSignature`** — reusing the same signature reverts (`AmlSignatureAlreadyUsed`). `usedSignatures[messageHash]` is set before external calls.
3. **`test_Depositor_RejectsExpiredAmlSignature`** — a signature with `deadline < block.timestamp` reverts (`AmlSignatureExpired`).
4. **`test_Depositor_RejectsInvalidDestination`** — a destination not in `destinationAddresses` reverts with `InvalidAddress("destination")`.

### Withdrawal
5. **`test_Withdrawal_WithdrawWithValidAmlSignature`** — user with nvYLDS shares and a valid AML signature over `(user, amount, deadline)` can lock shares into the Withdrawal contract via `safeTransferFrom`.
6. **`test_Withdrawal_BurnRequiresRole`** — calling `burn(amount, mintTransactionHash)` from an address without `BURN_ROLE` reverts.

### Summary of the guards confirmed
- EIP-712 domain separator binds `(name, version, chainId, verifyingContract)` and per-contract name (`"Depositor"` vs `"Withdrawal"`) -> cross-contract signature replay is not possible.
- Message hash binds `msg.sender`, `amount`, `deadline` (and destination for Depositor) -> per-user, per-amount, per-deadline binding.
- `usedSignatures[messageHash]` flips to true only after ECDSA recover succeeds and matches `amlSigner` -> no pre-marking DoS.
- Destination allowlist checked in `_doDeposit` before `safeTransferFrom`.
- `withdraw` and `withdrawWithPermit` call `permit` *after* AML verification; invalid permit reverts (unlike the deprecated helpers on NuvaVault, here `permit` is not wrapped in `try/catch`).
- `burn` is `onlyRole(BURN_ROLE)`, amount > 0, non-empty `mintTransactionHash`, balance check before burn -> no arbitrary burn.

---

## 4. Informational Notes

### [I-01] `Depositor.deposit` does not check `_amount == 0` before AML verification

`deposit()` computes `_getMessageHash` and calls `_verifyAML` before `_doDeposit`. `_doDeposit` then checks `if (_amount == 0) revert InvalidAmount()`. A zero-amount call with an otherwise valid AML signature consumes the signature and reverts in `_doDeposit`. Not exploitable (the signer has to sign a zero-amount message), but the `_amount == 0` check would be cleaner up front to avoid wasting signatures. `Withdrawal.withdraw` already checks `_amount == 0` up front.

### [I-02] `Withdrawal` holds shares until `BURN_ROLE` acts — no user reclaim

Once a user calls `withdraw`, shares are transferred into the Withdrawal contract and remain there until an address with `BURN_ROLE` calls `burn(amount, mintTransactionHash)`. If that role is never exercised (operational failure), the shares remain in the contract and the user has no direct reclaim. `cancel` is not implemented on Withdrawal (in contrast to NuvaVault's `requestRedeem` / `cancelRedeem`). This is an operational trust assumption on `BURN_ROLE`.

**Recommendation:** document `BURN_ROLE` SLAs, or add a user-callable `reclaim` that lets the user pull their locked shares back after a timeout if `burn` was not executed.

---

## 5. Trust Assumptions

- `amlSigner` is an off-chain trusted signer; a compromised or coerced signer could approve arbitrary `(sender, amount, destination, deadline)` tuples.
- `DESTINATION_MANAGER_ROLE` is trusted to maintain the allowlist (currently a single address in the reviewed source).
- `BURN_ROLE` is trusted to call `burn` after user withdrawals; without it, locked shares remain in `Withdrawal`.
- `MINTER_ROLE` on `CustomToken` is trusted to mint new nvYLDS supply.

---

## 6. Reproduction

1. Pull verified sources for the three addresses from Etherscan (multi-file JSON).
2. Create a Foundry project with the extracted `@openzeppelin` tree (both `contracts/` and `contracts-upgradeable/`).
3. Copy `CustomToken.sol`, `Depositor.sol`, `Withdrawal.sol` into `src/ylds/`.
4. Copy `test/YldsDepositorWithdrawal.t.sol` into `test/`.
5. Run `forge test -vvv`.

Expected output:

    Ran 6 tests for test/YldsDepositorWithdrawal.t.sol:YldsDepositorWithdrawalTest
    [PASS] test_Depositor_DepositWithValidAmlSignature()
    [PASS] test_Depositor_RejectsExpiredAmlSignature()
    [PASS] test_Depositor_RejectsInvalidDestination()
    [PASS] test_Depositor_RejectsReplayedAmlSignature()
    [PASS] test_Withdrawal_BurnRequiresRole()
    [PASS] test_Withdrawal_WithdrawWithValidAmlSignature()
    Suite result: ok. 6 passed; 0 failed; 0 skipped

---

## 7. Disclaimer

Self-initiated educational/portfolio review. Not a guarantee of security. Protocol teams should engage a professional audit firm.

---

## 8. Contact

- GitHub: github.com/vaultvult
- X: @tradarsoy
