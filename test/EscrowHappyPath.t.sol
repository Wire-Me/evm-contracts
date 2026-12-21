// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "./helpers/EscrowTestBase.sol";

/// @notice The happy path of the calls a seller and a broker make themselves: createEscrow,
/// createOffer, createOfferWithExpiration, linkOfferToEscrow, markFundsAsReceived and the broker
/// security deposit. EscrowLifecycle.t.sol picks up everything downstream of these.
contract EscrowHappyPathTest is EscrowTestBase {

    function test_CreateEscrow_WithERC20() public {

        uint amount = 100 * oneToken;

        _userCreatesEscrow(amount);

        // Verify escrow exists
        EscrowStructs.FXEscrow memory escrowData = escrow.getEscrow(USDC, user, 0);

        assertEq(escrowData.amount, amount);
        assertEq(escrowData.token, USDC);
        assertTrue(escrowData.createdAt > 0);
        assertFalse(escrowData.isWithdrawn);

        // Ensure funds moved to escrow contract
        assertEq(usdc.balanceOf(address(escrow)), amount);
        assertEq(usdc.balanceOf(user), 900 * oneToken);
    }

    function test_CreateOffer_WithERC20() public {

        // -----------------
        // Create the Transaction
        // -----------------

        uint amount = 100 * oneToken;
        _userCreatesEscrow(amount);

        _brokerOffers(0);

        // Verify off exists
        EscrowStructs.FXEscrowOffer memory offerData = escrow.getOffer(USDC, broker, 0);

        assertEq(offerData.feeBasisPoints, 0);
        assertTrue(offerData.createdAt > 0);
        assertEq(offerData.escrowAccount, user);
        assertEq(offerData.escrowIndex, 0);
    }

    function test_CreateOfferWithExpiration_UsesCustomDuration() public {
        uint amount = 100 * oneToken;
        _userCreatesEscrow(amount);

        uint256 customDuration = 3 hours;
        vm.prank(broker);
        escrow.createOfferWithExpiration(USDC, user, 0, 0, customDuration);

        _userLinksOffer();

        uint256 expectedTimestamp = block.timestamp + customDuration;
        _userMarksFundsReceived();

        EscrowStructs.FXEscrow memory escrowData = escrow.getEscrow(USDC, user, 0);
        assertEq(escrowData.expirationTimestamp, expectedTimestamp);
    }

    function test_CreateOfferWithExpiration_RevertsAboveMaxDuration() public {
        uint amount = 100 * oneToken;
        _userCreatesEscrow(amount);

        uint256 tooLong = escrow.MAX_OFFER_EXPIRATION_DURATION() + 1;

        vm.prank(broker);
        vm.expectRevert("Expiration duration exceeds maximum allowed");
        escrow.createOfferWithExpiration(USDC, user, 0, 0, tooLong);
    }

    function test_CreateOffer_WithoutExpiration_FallsBackToBrokerDepositLogic() public {
        uint amount = 100 * oneToken;
        _userCreatesEscrow(amount);

        // Broker has no security deposit, so the non-broker fallback duration applies
        _brokerOffers(0);
        _userLinksOffer();

        uint256 expectedTimestamp = block.timestamp + escrow.EXPIRATION_DURATION_FOR_NON_BROKERS();
        _userMarksFundsReceived();

        EscrowStructs.FXEscrow memory escrowData = escrow.getEscrow(USDC, user, 0);
        assertEq(escrowData.expirationTimestamp, expectedTimestamp);
    }

    function test_DepositSecurityDeposit() public {

        // -----------------
        // Deposit the security deposit
        // -----------------

        uint amount = 500 * oneToken;
        _brokerDeposits(amount);

        // Verify deposit exists
        EscrowStructs.BrokerDeposit memory brokerDeposit = escrow.getBrokerDeposit(broker);

        assertEq(brokerDeposit.amount, amount);
        assertTrue(brokerDeposit.createdAt > 0);

        // Verify funds moved to escrow contract
        assertEq(usdc.balanceOf(address(escrow)), amount);
        assertEq(usdc.balanceOf(broker), brokerInitialBalance - amount);
    }

    function test_WithdrawSecurityDeposit() public {

        // -----------------
        // Deposit the security deposit
        // -----------------

        uint amount = 500 * oneToken;
        _brokerDeposits(amount);

        // Verify deposit exists
        EscrowStructs.BrokerDeposit memory brokerDeposit = escrow.getBrokerDeposit(broker);

        assertEq(brokerDeposit.amount, amount);
        assertTrue(brokerDeposit.createdAt > 0);

        // Verify funds moved to escrow contract
        assertEq(usdc.balanceOf(address(escrow)), amount);
        assertEq(usdc.balanceOf(broker), brokerInitialBalance - amount);

        // -----------------
        // Withdraw the security deposit
        // -----------------

        vm.prank(broker);
        escrow.withdrawSecurityDeposit();

        // Verify funds moved from escrow contract
        assertEq(usdc.balanceOf(address(escrow)), 0);
        assertEq(usdc.balanceOf(broker), brokerInitialBalance);
    }
}

// The Binance-Peg USDC and USDT on BNB Smart Chain
contract EscrowHappyPath18DecimalTokenTest is EscrowHappyPathTest {
    function _tokenDecimals() internal pure override returns (uint8) {
        return 18;
    }
}
