// SPDX-License-Identifier: MIT
pragma solidity >=0.8.19;

import { Script } from "forge-std/Script.sol";
import { ISafe } from "../src/Interfaces/ISafe.sol";
import { Enum } from "../src/Interfaces/Enum.sol";
import { Strings } from "@openzeppelin/utils/Strings.sol";
import { IStaking } from "../src/Interfaces/IStaking.sol";
import { StakedToken } from "../src/Staking/StakedToken.sol";
import { Token } from "../src/TokenToken/Token.sol";
import { Registry } from "../src/Factory/Registry.sol";
import { Staking } from "../src/Staking/Staking.sol";

abstract contract BaseScript is Script {
    /// @dev Included to enable compilation of the script without a $MNEMONIC environment variable.
    string internal constant TEST_MNEMONIC = "test test test test test test test test test test test junk";

    /// @dev Needed for the deterministic deployments.
    bytes32 internal constant ZERO_SALT = bytes32(0);

    /// @dev The address of the contract deployer.
    address internal deployer;

    /// @dev Used to derive the deployer's address.
    string internal mnemonic;

    /// @dev Used to toggle between mnemonic and ledger handling.
    bool internal ledger;

    constructor() {
        mnemonic = vm.envOr("MNEMONIC", TEST_MNEMONIC);
        (deployer,) = deriveRememberKey({ mnemonic: mnemonic, index: 0 });

        ledger = vm.envOr("CALL_WITH_LEDGER", false);
    }

    modifier broadcaster() {
        if (ledger) {
            deployer = msg.sender;
        }

        vm.startBroadcast(deployer);
        _;
        vm.stopBroadcast();
    }

    function _signForSafe(
        ISafe treasury,
        address to,
        uint256 signerKey,
        bytes memory data
    )
        internal
        view
        returns (bytes memory)
    {
        uint256 nonce = treasury.nonce();
        bytes32 hashToSign =
            treasury.getTransactionHash(to, 0, data, Enum.Operation.Call, 0, 0, 0, address(0), address(0), nonce);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerKey, hashToSign);
        return abi.encodePacked(r, s, v);
    }

    function _executeFromSafe(ISafe treasury, address to, bytes memory data, bytes memory signature) internal {
        treasury.execTransaction(to, 0, data, Enum.Operation.Call, 0, 0, 0, address(0), address(0), signature);
    }

    function _dump(
        address project1Staking,
        address project2Staking,
        address project1Treasury,
        address project2Treasury,
        address aliceSafe,
        address bobSafe,
        address charlieSafe,
        string memory dumpName
    )
        internal
    {
        string memory fullDump = "dump";

        // Alice dump.
        {
            string memory dumpAliceProject1 = _getAccountDump(project1Staking, aliceSafe);
            string memory dumpAliceProject2 = _getAccountDump(project2Staking, aliceSafe);
            string memory aliceDump = string.concat(fullDump, ".alice");
            vm.serializeString(aliceDump, "project_1", dumpAliceProject1);
            aliceDump = vm.serializeString(aliceDump, "project_2", dumpAliceProject2);
            vm.serializeString(fullDump, "alice", aliceDump);
        }

        // Bob dump.
        {
            string memory dumpBobProject1 = _getAccountDump(project1Staking, bobSafe);
            string memory dumpBobProject2 = _getAccountDump(project2Staking, bobSafe);
            string memory bobDump = string.concat(fullDump, ".bob");
            vm.serializeString(bobDump, "project_1", dumpBobProject1);
            bobDump = vm.serializeString(bobDump, "project_2", dumpBobProject2);
            vm.serializeString(fullDump, "bob", bobDump);
        }

        // Charlie dump.
        {
            string memory dumpCharlieProject1 = _getAccountDump(project1Staking, charlieSafe);
            string memory dumpCharlieProject2 = _getAccountDump(project2Staking, charlieSafe);
            string memory charlieDump = string.concat(fullDump, ".charlie");
            vm.serializeString(charlieDump, "project_1", dumpCharlieProject1);
            charlieDump = vm.serializeString(charlieDump, "project_2", dumpCharlieProject2);
            vm.serializeString(fullDump, "charlie", charlieDump);
        }

        // project1Treasury dump.
        {
            string memory dumpProject1TreasuryProject1 = _getAccountDump(project1Staking, project1Treasury);
            string memory dumpProject1TreasuryProject2 = _getAccountDump(project2Staking, project1Treasury);
            string memory project1TreasuryDump = string.concat(fullDump, ".project1Treasury");
            vm.serializeString(project1TreasuryDump, "project_1", dumpProject1TreasuryProject1);
            project1TreasuryDump = vm.serializeString(project1TreasuryDump, "project_2", dumpProject1TreasuryProject2);
            vm.serializeString(fullDump, "project1Treasury", project1TreasuryDump);
        }

        // project2Treasury dump.
        {
            string memory dumpProject2TreasuryProject1 = _getAccountDump(project1Staking, project2Treasury);
            string memory dumpProject2TreasuryProject2 = _getAccountDump(project2Staking, project2Treasury);
            string memory project2TreasuryDump = string.concat(fullDump, ".project2Treasury");
            vm.serializeString(project2TreasuryDump, "project_1", dumpProject2TreasuryProject1);
            project2TreasuryDump = vm.serializeString(project2TreasuryDump, "project_2", dumpProject2TreasuryProject2);
            vm.serializeString(fullDump, "project2Treasury", project2TreasuryDump);
        }

        // project1global dump.
        {
            string memory dumpGlobalValuesProject1 = _getGlobalDump(project1Staking);
            string memory dumpGlobalValuesProject2 = _getGlobalDump(project2Staking);
            string memory globalValuesDump = string.concat(fullDump, ".globalValues");
            vm.serializeString(globalValuesDump, "project_1", dumpGlobalValuesProject1);
            globalValuesDump = vm.serializeString(globalValuesDump, "project_2", dumpGlobalValuesProject2);
            fullDump = vm.serializeString(fullDump, "globalValues", globalValuesDump);
        }

        vm.writeJson(fullDump, dumpName);
    }

    function _getAccountDump(address staking, address account) internal returns (string memory dump) {
        dump = string.concat(
            "dump",
            ".",
            Strings.toHexString(uint256(uint160(staking)), 20),
            ".",
            Strings.toHexString(uint256(uint160(account)), 20)
        );
        IStaking.AccountValues memory accountValues = IStaking(staking).getAccountValues(account);
        vm.serializeUint(dump, "balanceOf", accountValues.balanceOf);
        vm.serializeUint(dump, "balanceOfToAssets", accountValues.balanceOfToAssets);
        vm.serializeUint(dump, "unqueuedBalanceOf", accountValues.unqueuedBalanceOf);
        vm.serializeUint(dump, "unqueuedBalanceOfToAssets", accountValues.unqueuedBalanceOfToAssets);
        vm.serializeUint(dump, "queuedBalanceOf", accountValues.queuedBalanceOf);
        vm.serializeUint(dump, "queuedBalanceOfToAssets", accountValues.queuedBalanceOfToAssets);
        dump = vm.serializeUint(dump, "claimableRewards", accountValues.claimableRewards);
    }

    function _getGlobalDump(address staking) internal returns (string memory dump) {
        dump = string.concat("dump", Strings.toHexString(uint256(uint160(staking)), 20));
        IStaking.GlobalValues memory globalValues = IStaking(staking).getGlobalValues();
        vm.serializeUint(dump, "totalDeposited", globalValues.totalDeposited);
        vm.serializeUint(dump, "totalSupply", globalValues.totalSupply);
        vm.serializeUint(dump, "totalAssets", globalValues.totalAssets);
        vm.serializeUint(dump, "totalClaimedRewards", globalValues.totalClaimedRewards);
        vm.serializeUint(dump, "totalPulledRewards", globalValues.totalPulledRewards);
        vm.serializeUint(dump, "totalSlashed", globalValues.totalSlashed);
        vm.serializeUint(dump, "totalQueuedShares", globalValues.totalQueuedShares);
        vm.serializeUint(dump, "totalQueuedSharesToAssets", globalValues.totalQueuedSharesToAssets);
        vm.serializeUint(dump, "totalUnquedShares", globalValues.totalUnquedShares);
        vm.serializeUint(dump, "totalUnquedSharesToAssets", globalValues.totalUnquedSharesToAssets);
        dump = vm.serializeUint(dump, "accRewardsPerShare", globalValues.accRewardsPerShare);
    }

    function _stakeDeposit(address token, uint256 amount, ISafe treasury, address staking, uint256 signerKey) internal {
        Token(token).transfer(address(treasury), amount);

        // Approve from multisig.
        bytes memory approvePayload = abi.encodeWithSelector(Token(token).approve.selector, staking, amount);
        bytes memory approveSignature = _signForSafe(treasury, token, signerKey, approvePayload);
        _executeFromSafe(treasury, token, approvePayload, approveSignature);

        // Deposit from multisig.
        bytes memory depositPayload = abi.encodeWithSelector(Staking.deposit.selector, amount, treasury);
        bytes memory depositSignature = _signForSafe(treasury, staking, signerKey, depositPayload);
        _executeFromSafe(treasury, staking, depositPayload, depositSignature);
    }

    function _queueWithdraw(
        StakedToken stToken,
        uint256 amount,
        ISafe treasury,
        address staking,
        uint256 signerKey
    )
        internal
    {
        // Approve from multisig.
        bytes memory approvePayload = abi.encodeWithSelector(stToken.approve.selector, staking, amount);
        bytes memory approveSignature = _signForSafe(treasury, address(stToken), signerKey, approvePayload);
        _executeFromSafe(treasury, address(stToken), approvePayload, approveSignature);

        // Queue withdraw from multisig.
        bytes memory queuePayload = abi.encodeWithSelector(Staking.queueWithdraw.selector, amount, treasury);
        bytes memory queueSignature = _signForSafe(treasury, staking, signerKey, queuePayload);
        _executeFromSafe(treasury, staking, queuePayload, queueSignature);
    }

    function _withdraw(uint256 amount, ISafe treasury, address staking, uint256 signerKey) internal {
        // Withdraw from multisig.
        bytes memory withdrawPayload =
            abi.encodeWithSelector(Staking(staking).withdraw.selector, amount, address(treasury), address(treasury));
        bytes memory withdrawSignature = _signForSafe(treasury, staking, signerKey, withdrawPayload);
        _executeFromSafe(treasury, staking, withdrawPayload, withdrawSignature);
    }

    function _claimRewards(ISafe treasury, address staking, uint256 signerKey) internal {
        bytes memory claimPayload = abi.encodeWithSelector(Staking(staking).claimRewards.selector);
        bytes memory claimSignature = _signForSafe(treasury, staking, signerKey, claimPayload);
        _executeFromSafe(treasury, staking, claimPayload, claimSignature);
    }

    function _getProof(
        address registry_,
        string memory proofJson,
        address account
    )
        internal
        view
        returns (bytes32[] memory, uint256, uint256)
    {
        bytes32[] memory _proof = new bytes32[](2);
        uint256 rankAmount;
        uint256 stakeAmount;

        address treasury = Registry(registry_).treasuryLookup(account);
        for (uint256 i = 0; i < 4; i++) {
            address proofAddress =
                abi.decode(vm.parseJson(proofJson, string.concat(".[", Strings.toString(i), "].address")), (address));
            if (proofAddress == treasury) {
                _proof[0] = abi.decode(
                    vm.parseJson(proofJson, string.concat(".[", Strings.toString(i), "].proof[0]")), (bytes32)
                );
                _proof[1] = abi.decode(
                    vm.parseJson(proofJson, string.concat(".[", Strings.toString(i), "].proof[1]")), (bytes32)
                );
                rankAmount = abi.decode(
                    vm.parseJson(proofJson, string.concat(".[", Strings.toString(i), "].rewards")), (uint256)
                );
                stakeAmount =
                    abi.decode(vm.parseJson(proofJson, string.concat(".[", Strings.toString(i), "].stake")), (uint256));
                break;
            }
        }

        return (_proof, rankAmount, stakeAmount);
    }
}
