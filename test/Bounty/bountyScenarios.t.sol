pragma solidity 0.8.20;

import { Bounty } from "../../src/Bounty/Bounty.sol";
import { SharedGivens } from "../SharedGivens.sol";

contract BountyScenarios is SharedGivens {
    function test_WhenReportIsAccepted()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, 1000 ether)
        givenAStakerHasDeposited(aliceTreasury, 1000 ether)
        givenBondRage(100 ether, aliceTreasury)
        givenBountyIsReported(charlie.addr, aliceTreasury, 100 ether)
        givenBountyIsAccepted(0, aliceTreasury)
    {
        (, address _staking, address _bounty) = registry.packages(aliceTreasury);
        assertEq(_staking, address(stakingHarness));
        Bounty bounty = Bounty(_bounty);
        // Then report is accepted
        (Bounty.States state,,,,,,,,) = bounty.reports(0);
        assertEq(uint8(state), uint8(Bounty.States.CLOSED));

        // 1000 slashed from treasury
        assertEq(stakingHarness.maxWithdraw(aliceTreasury), 0);

        // 500 slashed from pool
        assertEq(stakingHarness.maxWithdraw(alice.addr), 500 ether);
    }

    function test_WhenReportIsAccepted_AndTreasuryQueued()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, 1000 ether)
        givenAStakerHasDeposited(aliceTreasury, 1000 ether)
        givenBondRage(100 ether, aliceTreasury)
        givenBountyIsReported(charlie.addr, aliceTreasury, 100 ether)
        givenAStakerHasQueued(aliceTreasury, 500 ether)
        givenBountyIsAccepted(0, aliceTreasury)
    {
        (, address _staking, address _bounty) = registry.packages(aliceTreasury);
        assertEq(_staking, address(stakingHarness));
        Bounty bounty = Bounty(_bounty);
        // Then report is accepted
        (Bounty.States state,,,,,,,,) = bounty.reports(0);
        assertEq(uint8(state), uint8(Bounty.States.CLOSED));

        // 1000 slashed from treasury
        assertEq(stakingHarness.maxWithdraw(aliceTreasury), 0);

        // 500 slashed from pool
        assertEq(stakingHarness.maxWithdraw(alice.addr), 500 ether);
    }

    function test_WhenReportIsAccepted_AndTreasuryQueued200Returned()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(alice.addr, 1200 ether)
        givenAStakerHasDeposited(aliceTreasury, 1200 ether)
        givenBondRage(100 ether, aliceTreasury)
        givenBountyIsReported(charlie.addr, aliceTreasury, 100 ether)
        // Queue 375 in 75 token batches, different blocks
        givenAStakerHasQueued(aliceTreasury, 75 ether)
        givenNewBlock
        givenAStakerHasQueued(aliceTreasury, 75 ether)
        givenNewBlock
        givenAStakerHasQueued(aliceTreasury, 75 ether)
        givenNewBlock
        givenAStakerHasQueued(aliceTreasury, 75 ether)
        givenNewBlock
        givenAStakerHasQueued(aliceTreasury, 75 ether)
        givenNewBlock
        givenBountyIsAccepted(0, aliceTreasury)
    {
        (, address _staking, address _bounty) = registry.packages(aliceTreasury);
        assertEq(_staking, address(stakingHarness));
        Bounty bounty = Bounty(_bounty);
        // Then report is accepted
        (Bounty.States state,,,,,,,,) = bounty.reports(0);
        assertEq(uint8(state), uint8(Bounty.States.CLOSED));

        // 1000 slashed from treasury
        assertAlmostEq(stakingHarness.maxWithdraw(aliceTreasury), 200 ether, 1);

        // 500 slashed from pool
        assertEq(stakingHarness.maxWithdraw(alice.addr), 700 ether);
    }

    function test_WhenReportIsAccepted_AndTreasuryQueued200ReturnedExistingQueue()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(aliceTreasury, 2500 ether)
        givenBondRage(100 ether, aliceTreasury)
        givenBountyIsReported(charlie.addr, aliceTreasury, 100 ether)
        // Queue 500 in 100 token batches, different blocks
        givenAStakerHasQueued(aliceTreasury, 100 ether)
        givenNewBlock
        givenAStakerHasQueued(aliceTreasury, 100 ether)
        givenNewBlock
        givenAStakerHasQueued(aliceTreasury, 100 ether)
        givenNewBlock
        givenAStakerHasQueued(aliceTreasury, 100 ether)
        givenNewBlock
        givenAStakerHasQueued(aliceTreasury, 100 ether)
        givenNewBlock
        givenBountyIsAccepted(0, aliceTreasury)
    {
        (, address _staking, address _bounty) = registry.packages(aliceTreasury);
        assertEq(_staking, address(stakingHarness));
        Bounty bounty = Bounty(_bounty);
        // Then report is accepted
        (Bounty.States state,,,,,,,,) = bounty.reports(0);
        assertEq(uint8(state), uint8(Bounty.States.CLOSED));

        // 1000 slashed from treasury
        assertAlmostEq(stakingHarness.maxWithdraw(aliceTreasury), 1500 ether, 1);

        // 500 shortfall queued for later.
        (,, uint256 poolExclTreasuryToBurn, uint256 poolExclTreasuryReporter) = bounty.slashingQueue(charlie.addr);

        assertEq(poolExclTreasuryToBurn + poolExclTreasuryReporter, 500 ether);
    }

    function test_WhenRejected()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(aliceTreasury, 2500 ether)
        givenBondRage(100 ether, aliceTreasury)
        givenBountyIsReported(charlie.addr, aliceTreasury, 100 ether)
        givenBountyIsRejected(0, aliceTreasury)
    {
        (, address _staking, address _bounty) = registry.packages(aliceTreasury);
        assertEq(_staking, address(stakingHarness));
        Bounty bounty = Bounty(_bounty);

        // Then report is rejected
        (Bounty.States state,,,,,, uint128 disputeWindowExpires,,) = bounty.reports(0);
        assertEq(uint8(state), uint8(Bounty.States.REJECTED));
        assertEq(disputeWindowExpires, block.timestamp + 1 weeks);
    }

    function test_WhenRejectedAndDisputePasses()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(aliceTreasury, 2500 ether)
        givenBondRage(100 ether, aliceTreasury)
        givenBountyIsReported(charlie.addr, aliceTreasury, 100 ether)
        givenBountyIsRejected(0, aliceTreasury)
        givenWait(1 weeks + 1)
        givenReporterIsSlashed(0, aliceTreasury)
    {
        (, address _staking, address _bounty) = registry.packages(aliceTreasury);
        assertEq(_staking, address(stakingHarness));
        Bounty bounty = Bounty(_bounty);

        // Then report is rejected
        (Bounty.States state,,,,,,,,) = bounty.reports(0);
        assertEq(uint8(state), uint8(Bounty.States.CLOSED));
    }

    function test_WhenRejectedAndDisputed()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(aliceTreasury, 2500 ether)
        givenBondRage(100 ether, aliceTreasury)
        givenBountyIsReported(charlie.addr, aliceTreasury, 100 ether)
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
    {
        (, address _staking, address _bounty) = registry.packages(aliceTreasury);
        assertEq(_staking, address(stakingHarness));
        Bounty bounty = Bounty(_bounty);

        // Then report is rejected
        (Bounty.States state,, uint8 appealLevel,,, uint128 expiresAt,,,) = bounty.reports(0);
        assertEq(uint8(state), uint8(Bounty.States.DISPUTED));
        assertEq(expiresAt, block.timestamp + 5 days);
        assertEq(appealLevel, 1);
    }

    function test_WhenRejectedMultipleTimes()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(aliceTreasury, 2500 ether)
        givenBondRage(100 ether, aliceTreasury)
        givenBountyIsReported(charlie.addr, aliceTreasury, 100 ether)
        // Reject 1
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
        // Reject 2
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
    {
        (, address _staking, address _bounty) = registry.packages(aliceTreasury);
        assertEq(_staking, address(stakingHarness));
        Bounty bounty = Bounty(_bounty);

        // Then report is rejected
        (Bounty.States state,, uint8 appealLevel,,, uint128 expiresAt,,,) = bounty.reports(0);
        assertEq(uint8(state), uint8(Bounty.States.DISPUTED));
        assertEq(expiresAt, block.timestamp + 5 days);
        assertEq(appealLevel, 2);
    }

    function test_WhenExcalatedToDao()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(aliceTreasury, 2500 ether)
        givenBondRage(100 ether, aliceTreasury)
        givenBountyIsReported(charlie.addr, aliceTreasury, 100 ether)
        // Reject 1
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
        // Reject 2
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
        // Reject 3
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
    {
        (, address _staking, address _bounty) = registry.packages(aliceTreasury);
        assertEq(_staking, address(stakingHarness));
        Bounty bounty = Bounty(_bounty);

        // Then report is rejected
        (Bounty.States state,, uint8 appealLevel,,,,,,) = bounty.reports(0);
        assertEq(uint8(state), uint8(Bounty.States.DAO_REVIEW));
        assertEq(appealLevel, 3);
    }

    function test_WhenDaoRejects()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(aliceTreasury, 2500 ether)
        givenBondRage(100 ether, aliceTreasury)
        givenBountyIsReported(charlie.addr, aliceTreasury, 100 ether)
        // Reject 1
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
        // Reject 2
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
        // Reject 3
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
        // Reject 4
        givenDaoRejectedReport(0, aliceTreasury)
    {
        (, address _staking, address _bounty) = registry.packages(aliceTreasury);
        assertEq(_staking, address(stakingHarness));
        Bounty bounty = Bounty(_bounty);

        // Then report is rejected
        (Bounty.States state,,,,,,,,) = bounty.reports(0);
        assertEq(uint8(state), uint8(Bounty.States.CLOSED));
    }

    function test_WhenDaoAccepts()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(aliceTreasury, 2500 ether)
        givenBondRage(100 ether, aliceTreasury)
        givenBountyIsReported(charlie.addr, aliceTreasury, 100 ether)
        // Reject 1
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
        // Reject 2
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
        // Reject 3
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
        // Reject 4
        givenDaoAcceptedReport(0, aliceTreasury)
    {
        (, address _staking, address _bounty) = registry.packages(aliceTreasury);
        assertEq(_staking, address(stakingHarness));
        Bounty bounty = Bounty(_bounty);

        // Then report is rejected
        (Bounty.States state,,,,,,,,) = bounty.reports(0);
        assertEq(uint8(state), uint8(Bounty.States.CLOSED));
    }

    function test_WhenRequestingOneExtension()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(aliceTreasury, 2500 ether)
        givenBondRage(100 ether, aliceTreasury)
        givenBountyIsReported(charlie.addr, aliceTreasury, 100 ether)
        givenWait(5 days - 1)
        givenRequestExtension(0, aliceTreasury)
    {
        (, address _staking, address _bounty) = registry.packages(aliceTreasury);
        assertEq(_staking, address(stakingHarness));
        Bounty bounty = Bounty(_bounty);

        // Then report is rejected
        (Bounty.States state,,,,, uint128 expiresAt,,,) = bounty.reports(0);
        assertEq(uint8(state), uint8(Bounty.States.CREATED));
        assertAlmostEq(expiresAt, block.timestamp + 5 days, 1);
    }

    function test_WhenRequestingEveryExtension()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(aliceTreasury, 2500 ether)
        givenBondRage(100 ether, aliceTreasury)
        givenBountyIsReported(charlie.addr, aliceTreasury, 100 ether)
        givenWait(5 days - 1)
        givenRequestExtension(0, aliceTreasury)
        givenWait(5 days - 1)
        // Reject 1
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
        givenRequestExtension(0, aliceTreasury)
        givenWait(5 days - 1)
        // Reject 2
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
        givenRequestExtension(0, aliceTreasury)
    {
        (, address _staking, address _bounty) = registry.packages(aliceTreasury);
        assertEq(_staking, address(stakingHarness));
        Bounty bounty = Bounty(_bounty);

        // Then report is rejected
        (Bounty.States state,,,,, uint128 expiresAt,,,) = bounty.reports(0);
        assertEq(uint8(state), uint8(Bounty.States.DISPUTED));
        assertAlmostEq(expiresAt, block.timestamp + 10 days, 1);
    }

    function test_WhenMissedExtension()
        external
        givenSystemIsDeployed
        givenAStakerHasDeposited(aliceTreasury, 2500 ether)
        givenBondRage(100 ether, aliceTreasury)
        givenBountyIsReported(charlie.addr, aliceTreasury, 100 ether)
        givenWait(5 days - 1)
        givenRequestExtension(0, aliceTreasury)
        givenWait(5 days - 1)
        // Reject 1
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
        givenRequestExtension(0, aliceTreasury)
        givenWait(5 days - 1)
        // Reject 2
        givenBountyIsRejected(0, aliceTreasury)
        givenBountyIsDisputed(0, aliceTreasury)
        givenRequestExtension(0, aliceTreasury)
        givenWait(5 days)
        givenBountyIsMissed(0, aliceTreasury)
    {
        (, address _staking, address _bounty) = registry.packages(aliceTreasury);
        assertEq(_staking, address(stakingHarness));
        Bounty bounty = Bounty(_bounty);

        // Then report is rejected
        (Bounty.States state,,,,, uint128 expiresAt,,,) = bounty.reports(0);
        assertEq(uint8(state), uint8(Bounty.States.CLOSED));
    }
}
