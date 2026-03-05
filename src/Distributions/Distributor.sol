// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

import { IDistributor } from "../Interfaces/IDistributor.sol";
import { MerkleProof } from "@openzeppelin/utils/cryptography/MerkleProof.sol";
import { Ownable2Step } from "@openzeppelin/access/Ownable2Step.sol";
/* solhint-disable no-unused-import */
// solhint being dumb about this one; it's clearly used
// in the constructor

import { Ownable } from "@openzeppelin/access/Ownable.sol";
/* solhint-enable no-unused-import */
import { SafeTransferLib } from "@solady/utils/SafeTransferLib.sol";
import { SafeCastLib } from "@solady/utils/SafeCastLib.sol";
import { Registry } from "../Factory/Registry.sol";
import { BurnEscrow } from "../TokenToken/BurnEscrow.sol";

contract Distributor is IDistributor, Ownable2Step {
    using SafeCastLib for uint256;

    /* --------------------------------- Errors --------------------------------- */

    error InvalidEpochPublished(uint256 epoch);
    error InvalidMerkleProof();
    error InvalidMerkleRoot();
    error InvalidStakingPool(address pool);

    /* --------------------------------- Events --------------------------------- */

    event LogTokensBurned(address indexed account, uint256 amount);
    event LogExcessiveClaim(address account, uint256 slashAmount);
    event LogMerklePublished(bytes32 indexed root, uint256 indexed epoch);
    event LogRankTokensClaimed(address indexed account, uint256 amount);
    event LogStakedTokensClaimed(address indexed account, uint256 amount);
    event LogStakedTokensSlashed(address indexed account, uint256 amount);

    /* ------------------------------- Constants -------------------------------- */

    address public immutable tokenToken;
    address public immutable burnAddress;
    Registry public immutable registry;
    bytes1 internal constant LEAF_PREFIX = 0xff;

    /* --------------------------------- Storage -------------------------------- */

    mapping(address treasury => uint256 claimedRankToken) public claimedRankTokens;
    mapping(address treasury => uint256 claimedStakeToken) public claimedStakeTokens;
    bytes32[] public merkleRoots;

    constructor(
        address _tokenToken,
        address _burnAddress,
        Registry _registry,
        address _initialOwner
    )
        Ownable(_initialOwner)
    {
        tokenToken = _tokenToken;
        burnAddress = _burnAddress;
        registry = _registry;
    }

    /* ----------------------------- Owner Functions ---------------------------- */

    function publishMerkleRoot(bytes32 _root, uint256 _epoch, uint256 _toBurn) external onlyOwner {
        // Ensure that the epoch is not already published
        if (merkleRoots.length != _epoch) revert InvalidEpochPublished(_epoch);
        // Ensure that the root is not 0x0 (sanity)
        if (_root == bytes32(0)) revert InvalidMerkleRoot();

        // Burn the tokens if needed
        if (_toBurn > 0) {
            // Ensure that the contract has enough tokens to burn; send to burnAddress
            SafeTransferLib.safeTransfer(tokenToken, burnAddress, _toBurn);
            // Emit logging
            emit LogTokensBurned(burnAddress, _toBurn);
        }

        // Push the root to the array
        merkleRoots.push(_root);

        // Attempt the burn
        BurnEscrow(burnAddress).burn();

        // Emit logging
        emit LogMerklePublished(_root, _epoch);
    }

    /* ----------------------------- Public Functions --------------------------- */

    function pullRankRewards(
        address _account,
        uint256 _rankAmount,
        uint256 _stakeAmount,
        uint256 _epoch,
        bytes32[] calldata _merkleProof
    )
        external
        returns (uint256)
    {
        // if an older epoch's proof is submitted, we may have already claimed more token
        // than the proof can validate. In this case we noop, rather than letting the
        // uint subtraction underflow.
        if (claimedRankTokens[_account] > _rankAmount) {
            emit LogExcessiveClaim(_account, _rankAmount);
            return 0;
        }

        // Calculate the amount to claim
        uint256 _claimed = _rankAmount - claimedRankTokens[_account];

        // Claim the tokens
        bool canClaim = claimTokens(claimedRankTokens, _account, _claimed, _rankAmount);
        if (!canClaim) return 0; // noop, nothing claimed

        // Validate the merkle proof
        validateMerkleProof(_account, _rankAmount, _stakeAmount, _epoch, _merkleProof);

        // Transfer the tokens
        SafeTransferLib.safeTransfer(tokenToken, _account, _claimed);

        // Emit logging
        emit LogRankTokensClaimed(_account, _claimed);

        // Return the amount claimed
        return _claimed;
    }

    function pullStakingRewards(
        address _account,
        uint256 _rankAmount,
        uint256 _stakeAmount,
        uint256 _epoch,
        bytes32[] calldata _merkleProof
    )
        external
        returns (uint256)
    {
        // confirm caller is a contract for _account
        confirmOnRegistry(_account);

        // if an older epoch's proof is submitted, we may have already claimed more token
        // than the proof can validate. In this case we noop, rather than letting the
        // uint subtraction underflow.
        if (claimedStakeTokens[_account] > _stakeAmount) {
            emit LogExcessiveClaim(_account, _stakeAmount);
            return 0;
        }

        // Calculate the amount to claim
        uint256 _claimed = _stakeAmount - claimedStakeTokens[_account];

        // Claim the tokens
        bool canClaim = claimTokens(claimedStakeTokens, _account, _claimed, _stakeAmount);
        if (!canClaim) return 0; // noop, nothing claimed

        // Validate the merkle proof
        validateMerkleProof(_account, _rankAmount, _stakeAmount, _epoch, _merkleProof);

        // Transfer the tokens
        SafeTransferLib.safeTransfer(tokenToken, msg.sender, _claimed);

        // Emit logging
        emit LogStakedTokensClaimed(_account, _claimed);

        // Return the amount claimed
        return _claimed;
    }

    function slashUnclaimedRewards(
        address _account,
        uint256 _rankAmount,
        uint256 _stakeAmount,
        uint256 _slashAmount,
        uint256 _epoch,
        bytes32[] calldata _merkleProof
    )
        external
    {
        // confirm caller is a contract for _account
        confirmOnRegistry(_account);

        // Claim the tokens
        bool canClaim = claimTokens(claimedStakeTokens, _account, _slashAmount, _stakeAmount);
        if (!canClaim) revert("Distributor: Excessive claim"); // this one needs a revert

        // Validate the merkle proof
        validateMerkleProof(_account, _rankAmount, _stakeAmount, _epoch, _merkleProof);

        // Transfer the tokens
        SafeTransferLib.safeTransfer(tokenToken, msg.sender, _slashAmount);

        // Emit logging
        emit LogStakedTokensSlashed(_account, _slashAmount);
    }

    function getClaimedRewards(address _account) external view returns (uint256 rankAmount, uint256 stakeAmount) {
        rankAmount = claimedRankTokens[_account];
        stakeAmount = claimedStakeTokens[_account];
        return (rankAmount, stakeAmount);
    }

    /* ----------------------------- Internal Functions -------------------------- */

    /// @dev Claims tokens for a given account; checks that _amountToClaim is less
    /// than or equal to the total amount minus the amount already claimed.
    function claimTokens(
        mapping(address => uint256) storage _tokenMapping,
        address _account,
        uint256 _amountToClaim,
        uint256 _totalAmount
    )
        internal
        returns (bool)
    {
        // Ensure that the amount to claim is less than the total amount
        if (_amountToClaim > (_totalAmount - _tokenMapping[_account])) {
            emit LogExcessiveClaim(_account, _amountToClaim);
            return false;
        }

        // Update the claimed tokens
        _tokenMapping[_account] = _tokenMapping[_account] + _amountToClaim;

        return true;
    }

    function confirmOnRegistry(address _account) internal view {
        // Look up the treasury address in the staking pool registry
        address _project = registry.treasuryLookup(msg.sender);

        // confirm msg.sender is a contract for _account
        if (_project != _account) revert InvalidStakingPool(msg.sender);
    }

    function validateMerkleProof(
        address _account,
        uint256 _rankAmount,
        uint256 _stakeAmount,
        uint256 _epoch,
        bytes32[] calldata _merkleProof
    )
        internal
        view
    {
        // Ensure there's a prior merkle root to validate against
        if (merkleRoots.length < _epoch + 1) revert InvalidMerkleRoot();
        // Retrive the merkle root to validate against
        bytes32 merkleRoot = merkleRoots[_epoch];

        // Generate the packed leaf node
        bytes32 node = keccak256(abi.encode(keccak256(abi.encode(LEAF_PREFIX, _account, _rankAmount, _stakeAmount))));
        // Verify the merkle proof
        if (!MerkleProof.verify(_merkleProof, merkleRoot, node)) revert InvalidMerkleProof();
    }
}
