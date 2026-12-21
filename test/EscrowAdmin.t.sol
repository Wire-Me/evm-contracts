// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "./helpers/EscrowTestBase.sol";

/// @notice Covers escrow admin functions: authorization list management, fee withdrawal,
/// ongoing-offer removal, and swapping the config contract.
contract EscrowAdminTest is EscrowTestBase {
    uint internal constant AMOUNT = 100 * 10 ** 6;

    // -----------------
    // Authorized users
    // -----------------

    function test_IsAuthorizedUser_ReflectsAddAndRemove() public {
        address someUser = address(0xABCD);
        assertFalse(escrow.isAuthorizedUser(someUser));

        vm.prank(admin);
        escrow.addAuthorizedUser(someUser);
        assertTrue(escrow.isAuthorizedUser(someUser));

        vm.prank(admin);
        escrow.removeAuthorizedUser(someUser);
        assertFalse(escrow.isAuthorizedUser(someUser));
    }

    function test_AddAuthorizedUser_RevertsOnZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert("User address cannot be zero");
        escrow.addAuthorizedUser(address(0));
    }

    function test_RemoveAuthorizedUser_RevertsOnZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert("User address cannot be zero");
        escrow.removeAuthorizedUser(address(0));
    }

    function test_RemovedUser_CannotCreateEscrow() public {
        vm.prank(admin);
        escrow.removeAuthorizedUser(user);

        vm.prank(user);
        vm.expectRevert("Sender is not an authorized user wallet");
        escrow.createEscrow(USDC, AMOUNT);
    }

    // -----------------
    // Authorized brokers
    // -----------------

    function test_IsAuthorizedBroker_ReflectsAddAndRemove() public {
        address someBroker = address(0xBEEF);
        assertFalse(escrow.isAuthorizedBroker(someBroker));

        vm.prank(admin);
        escrow.addAuthorizedBroker(someBroker);
        assertTrue(escrow.isAuthorizedBroker(someBroker));

        vm.prank(admin);
        escrow.removeAuthorizedBroker(someBroker);
        assertFalse(escrow.isAuthorizedBroker(someBroker));
    }

    function test_AddAuthorizedBroker_RevertsOnZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert("Broker address cannot be zero");
        escrow.addAuthorizedBroker(address(0));
    }

    function test_RemoveAuthorizedBroker_RevertsOnZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert("Broker address cannot be zero");
        escrow.removeAuthorizedBroker(address(0));
    }

    function test_RemovedBroker_CannotCreateOffer() public {
        _userCreatesEscrow(AMOUNT);

        vm.prank(admin);
        escrow.removeAuthorizedBroker(broker);

        vm.prank(broker);
        vm.expectRevert("Sender is not an authorized broker wallet");
        escrow.createOffer(USDC, user, 0, 0);
    }

    // -----------------
    // withdrawFees
    // -----------------

    function test_WithdrawFees_TransfersAccumulatedFeesAndResetsBalance() public {
        uint feeBasisPoints = 100; // 1%

        _userCreatesEscrow(AMOUNT);
        _brokerOffers(feeBasisPoints);
        _userLinksOffer();
        _userMarksFundsReceived();

        EscrowStructs.FXEscrow memory escrowData = escrow.getEscrow(USDC, user, 0);
        vm.warp(escrowData.expirationTimestamp);

        vm.prank(broker);
        escrow.withdrawEscrowAfterCompletion(USDC, user, 0);

        uint expectedFee = (AMOUNT * feeBasisPoints) / 10000;
        assertEq(escrow.getPlatformFeeBalance(USDC), expectedFee);

        address payable treasury = payable(address(0xFEE5));
        vm.prank(admin);
        escrow.withdrawFees(USDC, treasury);

        assertEq(usdc.balanceOf(treasury), expectedFee);
        assertEq(escrow.getPlatformFeeBalance(USDC), 0);
    }

    function test_WithdrawFees_RevertsOnZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert("Cannot withdraw to zero address");
        escrow.withdrawFees(USDC, payable(address(0)));
    }

    // -----------------
    // removeOngoingBrokerOffers
    // -----------------

    function test_RemoveOngoingBrokerOffers_RemovesEntry() public {
        _userCreatesEscrow(AMOUNT);
        _brokerOffers(0);

        assertEq(escrow.getOngoingBrokerOffers(broker).length, 1);

        EscrowStructs.RemoveOngoingBrokerOfferParam[] memory toRemove = new EscrowStructs.RemoveOngoingBrokerOfferParam[](1);
        toRemove[0] = EscrowStructs.RemoveOngoingBrokerOfferParam({
            brokerAccount: broker,
            offerIndex: 0,
            token: USDC
        });

        vm.prank(admin);
        escrow.removeOngoingBrokerOffers(toRemove);

        assertEq(escrow.getOngoingBrokerOffers(broker).length, 0);
    }

    // -----------------
    // setConfigAddress
    // -----------------

    function test_SetConfigAddress_UpdatesConfig() public {
        TestStablecoin otherToken = newTestUsdc();
        EscrowConfig newConfig = new EscrowConfig(address(otherToken), address(otherToken));

        vm.prank(admin);
        escrow.setConfigAddress(address(newConfig));

        assertEq(escrow.getErc20ContractAddress(USDC), address(otherToken));
    }

    function test_SetConfigAddress_RevertsOnZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert("New config address cannot be zero");
        escrow.setConfigAddress(address(0));
    }
}
