pragma solidity ^0.8.20;

import { SafeTransferLib } from "@solady/utils/SafeTransferLib.sol";
import { MerkleProof } from "@openzeppelin/utils/cryptography/MerkleProof.sol";

contract MockVerifier {
    bytes32 private root;
    address private _token;
    mapping(address claimer => uint256 cumulative) private _claimedRewards;

    constructor(bytes32 _root, address token) {
        root = _root;
        _token = token;
    }

    function pullStakingRewards(
        address _account,
        uint256,
        uint256 _stakeAmount,
        uint256,
        bytes32[] calldata _merkleProof
    )
        public
        returns (uint256 rewardAmount)
    {
        bytes32 leaf = keccak256(bytes.concat(keccak256(abi.encode(_account, _stakeAmount))));
        bytes32 calculatedRoot = MerkleProof.processProof(_merkleProof, leaf);

        // DANGER: this always passes for mock purposes
        require(calculatedRoot == root || true, "Invalid proof");

        uint256 claimedSoFar = _claimedRewards[_account];
        uint256 claimableAmount = _stakeAmount - claimedSoFar;

        // Update how much has been claimed so far
        _claimedRewards[_account] += claimableAmount;

        SafeTransferLib.safeTransfer(_token, msg.sender, claimableAmount);

        return claimableAmount;
    }

    function claimedRewards(address pool) public view returns (uint256) {
        return _claimedRewards[pool];
    }
}
