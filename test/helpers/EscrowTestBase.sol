// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../../src/fx-contracts/fx-escrow/FxEscrowMulti.sol";
import "../../src/fx-contracts/fx-escrow/proxy/ProxyFxEscrowMulti.sol";

import "../../src/test-tokens/TestStablecoin.sol";
import "../../lib/forge-std/src/Test.sol";

/// @dev The tests and the deploy scripts share one mock ERC20 (src/test-tokens/TestStablecoin.sol)
/// so there's a single definition to keep in step with what actually gets deployed locally.
function newTestUsdc() returns (TestStablecoin) {
    return newTestUsdc(6);
}

function newTestUsdc(uint8 decimals_) returns (TestStablecoin) {
    return new TestStablecoin("Test USD Coin", "USDC", decimals_);
}

/// @notice Shared deployment/setup for the escrow test suites. Deploys one escrow proxy whose
/// admin is `admin` (standing in for the Safe), plus one authorized user (the seller) and one
/// authorized broker. Both are plain accounts, as embedded (Openfort) wallets are in production:
/// they call the escrow themselves, so a test acts as them with `vm.prank`, or with the helpers
/// below for the steps every suite repeats.
abstract contract EscrowTestBase is Test {
    uint internal oneToken;
    uint internal brokerInitialBalance;
    uint internal userInitialBalance;
    bytes32 internal constant USDC = keccak256("USDC");
    bytes32 internal constant USDT = keccak256("USDT");
    bytes32 internal constant NATIVE = keccak256("NATIVE");

    address internal admin = address(1);
    address internal user = makeAddr("user");
    address internal broker = makeAddr("broker");

    TestStablecoin internal usdc;

    FxEscrowMulti internal escrowImpl;
    ProxyFxEscrowMulti internal escrowProxy;
    FxEscrowMulti internal escrow;

    EscrowConfig internal escrowConfig;

    /// USDC and USDT have 6 decimals on Base, Ethereum and Sepolia, and 18 on BNB Smart Chain. A
    /// suite overrides this to run against the other.
    function _tokenDecimals() internal pure virtual returns (uint8) {
        return 6;
    }

    function setUp() public virtual {
        oneToken = 10 ** _tokenDecimals();
        brokerInitialBalance = 1000 * oneToken;
        userInitialBalance = 1000 * oneToken;

        vm.startPrank(admin);

        // -----------------
        // Deploy Mock Token
        // -----------------
        usdc = newTestUsdc(_tokenDecimals());

        // -----------------
        // Deploy Escrow
        // -----------------
        escrowConfig = new EscrowConfig(
            address(usdc),
            address(usdc)
        );

        escrowImpl = new FxEscrowMulti();

        escrowProxy = new ProxyFxEscrowMulti(
            address(escrowImpl),
            admin,
            address(escrowConfig),
            500 * oneToken,
            48 hours
        );

        escrow = FxEscrowMulti(payable(address(escrowProxy)));

        // -----------------
        // Authorize the user and the broker
        // -----------------
        escrow.addAuthorizedUser(user);
        escrow.addAuthorizedBroker(broker);

        vm.stopPrank();

        usdc.mint(user, userInitialBalance);
        usdc.mint(broker, brokerInitialBalance);
    }

    // -----------------
    // Steps most suites repeat. Each one acts as the account itself, so none can be called
    // inside a vm.startPrank block.
    // -----------------

    /// @dev The user deposits `amount` of USDC into a new escrow (the escrow pulls it with transferFrom).
    function _userCreatesEscrow(uint amount) internal {
        vm.startPrank(user);
        usdc.approve(address(escrow), amount);
        escrow.createEscrow(USDC, amount);
        vm.stopPrank();
    }

    /// @dev The broker offers on the user's escrow 0.
    function _brokerOffers(uint feeBasisPoints) internal {
        vm.prank(broker);
        escrow.createOffer(USDC, user, 0, feeBasisPoints);
    }

    /// @dev The user commits to the broker's offer 0 on escrow 0.
    function _userLinksOffer() internal {
        vm.prank(user);
        escrow.linkOfferToEscrow(USDC, 0, broker, 0);
    }

    /// @dev The user confirms the buyer's fiat payment on escrow 0.
    function _userMarksFundsReceived() internal {
        vm.prank(user);
        escrow.markFundsAsReceived(USDC, 0);
    }

    /// @dev The broker deposits `amount` of USDC as its security deposit.
    function _brokerDeposits(uint amount) internal {
        vm.startPrank(broker);
        usdc.approve(address(escrow), amount);
        escrow.upsertSecurityDeposit(USDC, amount);
        vm.stopPrank();
    }
}
