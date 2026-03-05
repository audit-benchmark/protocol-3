// SPDX-License-Identifier: Apache-2.0
// Compatible with OpenZeppelin Contracts ^5.0.0
pragma solidity ^0.8.20;

import { ERC721 } from "@openzeppelin/token/ERC721/ERC721.sol";
import { Ownable2Step } from "@openzeppelin/access/Ownable2Step.sol";
/* solhint-disable-next-line no-unused-import */
import { Ownable } from "@openzeppelin/access/Ownable.sol";
import { AccessControl } from "@openzeppelin/access/AccessControl.sol";
import { ISharedErrors } from "../Interfaces/ISharedErrors.sol";

contract Reporter is ERC721, Ownable2Step, AccessControl {
    string public baseTokenURI;
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    uint256 public nextTokenId;

    constructor(address initialOwner) ERC721("Reporter", "RPTR") Ownable(initialOwner) {
        // Factory may set new minters.
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
    }

    /* ---------------------------------- Admin --------------------------------- */

    function mint(address to) public returns (uint256) {
        // Check auth.
        if (!hasRole(MINTER_ROLE, msg.sender)) revert ISharedErrors.NotAuthorized();

        // Start the coutning at 1.
        uint256 tokenId = ++nextTokenId;
        _mint(to, tokenId);

        return tokenId;
    }

    function setBaseURI(string memory baseURI_) external onlyOwner {
        // Check auth using modifier.

        // Set.
        baseTokenURI = baseURI_;
    }

    /* -------------------------------- Overrides ------------------------------- */

    function supportsInterface(bytes4 interfaceId) public view virtual override(ERC721, AccessControl) returns (bool) {
        return ERC721.supportsInterface(interfaceId) || super.supportsInterface(interfaceId);
    }

    function transferFrom(address, address, uint256) public pure override {
        revert ISharedErrors.NotImplemented();
    }

    function safeTransferFrom(address, address, uint256, bytes memory) public pure override {
        revert ISharedErrors.NotImplemented();
    }

    /* -------------------------------- Internal -------------------------------- */

    function _baseURI() internal view virtual override returns (string memory) {
        return baseTokenURI;
    }
}
