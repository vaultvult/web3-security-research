# DePIN / RWA Audit Starter

Ready-to-run Foundry workspace for self-initiated DePIN/RWA audits.

Replace src/SolarVault.sol with the target contract, add PoC tests in test/, then run:

    forge test -vvv
    forge test --fuzz-runs 10000
