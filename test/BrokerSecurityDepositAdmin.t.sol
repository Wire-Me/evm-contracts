// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "./helpers/EscrowTestBase.sol";

/// @notice Covers broker-security-deposit admin actions (confiscate/freeze) and the 48-hour
/// cooldown rule in canWithdrawSecurityDeposit after a broker's most recent offer.
contract BrokerSecurityDepositAdminTest is EscrowTestBase {
    uint internal constant DEPOSIT_AMOUNT = 500 * 10 ** 6;
    uint internal constant ESCROW_AMOUNT = 100 * 10 ** 6;

    function _deposit() internal {
        _brokerDeposits(DEPOSIT_AMOUNT);
    }

    // -----------------
    // confiscateBrokerSecurityDeposit
    // -----------------

    function test_ConfiscateBrokerSecurityDeposit_MovesFundsToPlatformFees() public {
        _deposit();

        vm.prank(admin);
        escrow.confiscateBrokerSecurityDeposit(broker);

        EscrowStructs.BrokerDeposit memory deposit = escrow.getBrokerDeposit(broker);
        assertEq(deposit.amount, 0);
        assertEq(escrow.getPlatformFeeBalance(USDC), DEPOSIT_AMOUNT);
    }

    function test_ConfiscateBrokerSecurityDeposit_RevertsIfNoDeposit() public {
        vm.prank(admin);
        vm.expectRevert("No security deposit to confiscate");
        escrow.confiscateBrokerSecurityDeposit(broker);
    }

    // -----------------
    // freezeBrokerSecurityDeposit
    // -----------------

    function test_FreezeBrokerSecurityDeposit_SetsFrozenFlag() public {
        _deposit();

        vm.prank(admin);
        escrow.freezeBrokerSecurityDeposit(broker);

        assertTrue(escrow.isBrokerSecurityDepositFrozen(broker));
    }

    function test_FreezeBrokerSecurityDeposit_RevertsIfNoDeposit() public {
        vm.prank(admin);
        vm.expectRevert("Broker does not have a security deposit to freeze");
        escrow.freezeBrokerSecurityDeposit(broker);
    }

    function test_WithdrawSecurityDeposit_RevertsIfFrozen() public {
        _deposit();

        vm.prank(admin);
        escrow.freezeBrokerSecurityDeposit(broker);

        vm.prank(broker);
        vm.expectRevert("Broker's security deposit is currently frozen");
        escrow.withdrawSecurityDeposit();
    }

    // -----------------
    // canWithdrawSecurityDeposit 48h cooldown
    // -----------------

    function test_CanWithdrawSecurityDeposit_FalseWithin48HoursOfLastOffer() public {
        _deposit();

        _userCreatesEscrow(ESCROW_AMOUNT);
        _brokerOffers(0);

        assertFalse(escrow.canWithdrawSecurityDeposit(broker));
    }

    function test_CanWithdrawSecurityDeposit_TrueAfter48HoursOfLastOffer() public {
        _deposit();

        _userCreatesEscrow(ESCROW_AMOUNT);
        _brokerOffers(0);

        vm.warp(block.timestamp + 48 hours + 1);

        assertTrue(escrow.canWithdrawSecurityDeposit(broker));
    }

    function test_WithdrawSecurityDeposit_RevertsWithin48HoursOfLastOffer() public {
        _deposit();

        _userCreatesEscrow(ESCROW_AMOUNT);
        _brokerOffers(0);

        vm.prank(broker);
        vm.expectRevert("Cannot withdraw security deposit yet");
        escrow.withdrawSecurityDeposit();
    }
}
