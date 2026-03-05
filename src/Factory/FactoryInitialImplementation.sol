// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

import { UUPSUpgradeable } from "@openzeppelin/proxy/utils/UUPSUpgradeable.sol";

contract FactoryInitialImplementation is UUPSUpgradeable {
    error UUPSUnauthorized();

    address private immutable _owner;

    constructor(address initialOwner) {
        _owner = initialOwner;
    }

    function _authorizeUpgrade(address) internal view override {
        if (msg.sender != _owner) {
            revert UUPSUnauthorized();
        }
    }
}
