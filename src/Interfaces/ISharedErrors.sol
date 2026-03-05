// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.20;

interface ISharedErrors {
    /* --------------------------------- Errors --------------------------------- */

    error ZeroAddress();
    error NotAuthorized();
    error OutOfBounds();
    error EmptyArray();
    error NotRegistered();
    error MissingDeployment();
    error AlreadyRegistered();
    error NotImplemented();
}
