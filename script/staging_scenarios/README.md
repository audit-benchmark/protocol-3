# Dev Deploy

## Tasks

If using ledger device add `--ledger --hd-paths "m/44'/60'/0'/0/0"` prior to `--broadcast`

### create-accounts

```sh
forge script script/staging_scenarios/0_CreateAccounts.s.sol --broadcast --rpc-url ${BASE_SEPOLIA_RPC} --sender ${SENDER_ADDRESS}
```

### scenario-1

```sh
forge script script/staging_scenarios/1_Scenario1.s.sol --broadcast --rpc-url ${BASE_SEPOLIA_RPC} --sender ${SENDER_ADDRESS}
```

### scenario-2

```sh
forge script script/staging_scenarios/2_Scenario2.s.sol --broadcast --rpc-url ${BASE_SEPOLIA_RPC} --sender ${SENDER_ADDRESS}
```

### generate-proofs

```sh
pnpm ts-node script/staging_scenarios/4_GenerateProofs.ts
```

### publish-root

```sh
forge script script/staging_scenarios/5_PublishRoot.s.sol --broadcast --rpc-url ${BASE_SEPOLIA_RPC} --sender ${SENDER_ADDRESS}
```

### scenario-3

```sh
forge script script/staging_scenarios/6_Scenario3.s.sol --broadcast --rpc-url ${BASE_SEPOLIA_RPC} --sender ${SENDER_ADDRESS}
```
