// SPDX-License-Identifier: GNU-3.0
pragma solidity ^0.8.30;

/// @notice Records the escrow contract and the ERC20 contracts it uses. Nothing on chain reads it any
/// more (the smart-wallet contracts that did are gone), but contracts-manager still deploys it and
/// stores it as the `WalletConfig` contract: wallet-nexus takes the latest row to fill in the
/// configuration of every Openfort wallet. Keep it deployable until wallet-nexus reads those
/// addresses from the escrow's own contracts instead.
contract WalletConfig {
    address public fxEscrowMultiContract;
    mapping(bytes32 => address) public erc20TokenContracts;

    constructor(
        address _fxEscrowMultiContract,
        address _usdcErc20Contract,
        address _usdtErc20Contract
    ) {
        fxEscrowMultiContract = _fxEscrowMultiContract;

        erc20TokenContracts[keccak256("USDC")] = _usdcErc20Contract;
        erc20TokenContracts[keccak256("USDT")] = _usdtErc20Contract;
    }
}