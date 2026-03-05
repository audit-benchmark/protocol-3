pragma solidity 0.8.20;

import { StakedToken } from "../src/Staking/StakedToken.sol";
import { DeterministicDeployer } from "../src/DeployHelpers/DeterministicDeployer.sol";
import { Token } from "../src/TokenToken/Token.sol";
import { Factory } from "../src/Factory/Factory.sol";
import { FactoryInitialImplementation } from "../src/Factory/FactoryInitialImplementation.sol";
import { Registry } from "../src/Factory/Registry.sol";
import { IRegistry } from "../src/Interfaces/IRegistry.sol";
import { Staking } from "../src/Staking/Staking.sol";
import { Bounty } from "../src/Bounty/Bounty.sol";
import { StakingHarness } from "./StakingHarness.sol";
import { IDistributor } from "../src/Interfaces/IDistributor.sol";
import { VmSafe } from "@prb/test/Vm.sol";
import { PRBTest } from "@prb/test/PRBTest.sol";
import { StdCheats } from "forge-std/StdCheats.sol";
import { MockVerifier } from "./MockVerifier.sol";

/* solhint-disable max-states-count */
contract SharedGivens is PRBTest, StdCheats {
    uint256 internal constant ONE_ETH_WORTH = 1 ether;

    StakedToken internal stakedToken;
    Token internal token;
    Factory internal factory;
    Registry internal registry;
    Staking internal staking;
    StakingHarness internal stakingHarness;
    IDistributor internal distributor;

    address internal factoryImplAddress;
    address internal stakingImplementation;
    address internal bountyImplementation;
    address internal stakedTokenImplementation;
    address internal registryImplementation;

    address internal aliceTreasury;
    address internal bobTreasury;

    bytes32 internal constant SALT = keccak256("givens salt");

    VmSafe.Wallet internal initialGovenor = vm.createWallet("Initial Gov Account");
    VmSafe.Wallet internal deployerRoleAccount = vm.createWallet("Deployer Role Account");
    VmSafe.Wallet internal alice = vm.createWallet("Alice Account");
    VmSafe.Wallet internal bob = vm.createWallet("Bob Account");
    VmSafe.Wallet internal charlie = vm.createWallet("Charlie Account");

    event Transfer(address indexed from, address indexed to, uint256 amount);
    event LogQueueWithdrawal(address owner, uint256 assets, uint256 shares);
    event LogSlash(uint256 amount);
    event LogClaimRewards(address indexed staker, uint256 assets);
    event LogRewardUpdate(uint256 updatedCumulativeRewards, uint256 rewardDelta);
    event Deposit(address indexed by, address indexed owner, uint256 assets, uint256 shares);
    event Withdraw(
        address indexed sender, address indexed receiver, address indexed owner, uint256 assets, uint256 shares
    );

    error TransferFromFailed();
    error TransferFailed();
    error NotAuthorized();
    error Unauthorized();
    error NotImplemented();
    error ZeroAddress();
    error InsufficientAllowance();
    error InsufficientBalance();
    error InsufficientQueuedBalance();
    error NoQueuedWithdrawals();
    error ZeroTotalSupply();
    error ZeroDepositError();
    error InsufficientTimeElapsed();
    error WithdrawMoreThanMax();
    error CheckPointNotYetReached();

    function setUp() public virtual {
        vm.createSelectFork({ urlOrAlias: "mainnet", blockNumber: 18_358_625 });
    }

    modifier givenAStakerHasABalanceOfLpTokens(address staker, uint256 amount) {
        deal(address(stakingHarness), staker, amount, true);
        _;
    }

    modifier givenStakedTokenIsDeployed() {
        stakedToken = StakedToken(DeterministicDeployer._deploy(SALT, type(StakedToken).creationCode, new bytes(0)));
        _;
    }

    modifier givenTokenIsDeployed() {
        token = Token(DeterministicDeployer._deploy(SALT, type(Token).creationCode, abi.encode(initialGovenor.addr)));
        _;
    }

    modifier givenRewardsHaveBeenPulled() {
        _pullRewards(ONE_ETH_WORTH);
        _;
    }

    function _pullRewards(uint256 amount) internal {
        deal(address(token), address(distributor), amount, true);
        bytes32[] memory proof = new bytes32[](1);
        stakingHarness.pullRewards(0, amount, 0, proof);
    }

    modifier givenAStakerHasDeposited(address staker, uint256 amount) {
        deal(address(token), staker, amount, true);
        vm.startPrank(staker);
        token.approve(address(stakingHarness), amount);
        stakingHarness.deposit(amount, staker);
        vm.stopPrank();
        _;
    }

    modifier givenAStakerHasQueued(address staker, uint256 amount) {
        vm.startPrank(staker);
        stakingHarness.queueWithdraw(amount, staker);
        vm.stopPrank();
        _;
    }

    modifier givenImplementatonsAreDeployed() {
        factoryImplAddress = DeterministicDeployer._deployFactoryImpl(SALT, address(token), initialGovenor.addr);
        stakingImplementation = address(new Staking());
        bountyImplementation = address(new Bounty());
        stakedTokenImplementation = address(new StakedToken());
        registryImplementation = address(new Registry());
        _;
    }

    modifier givenFactoryIsDeployed() {
        vm.startPrank(initialGovenor.addr);
        FactoryInitialImplementation initialFactory =
            FactoryInitialImplementation(DeterministicDeployer._deployFactoryProxy(SALT, initialGovenor.addr));

        // Connect impl to proxy.
        bytes memory data = abi.encodeWithSelector(
            Factory.setInitialImplementations.selector,
            stakingImplementation,
            bountyImplementation,
            stakedTokenImplementation,
            registryImplementation
        );

        initialFactory.upgradeToAndCall(factoryImplAddress, data);
        factory = Factory(address(initialFactory));
        vm.stopPrank();

        _;
    }

    modifier givenSystemContractsAreDeployed() {
        vm.startPrank(initialGovenor.addr);
        factory.deploySystemContracts();
        registry = factory.registry();
        token = Token(registry.token());
        stakedToken = StakedToken(registry.stakedToken());
        registry.grantRoles(deployerRoleAccount.addr, factory.DEPLOYER_ROLE());
        vm.stopPrank();
        _;
    }

    modifier givenAliceTreasuryIsDeployed() {
        address[] memory aliceSigner = new address[](1);
        aliceSigner[0] = alice.addr;
        vm.prank(deployerRoleAccount.addr);
        aliceTreasury = factory.deployTreasurySafe(aliceSigner, 1, uint256(SALT));
        _;
    }

    modifier givenBobTreasuryIsDeployed() {
        address[] memory bobSigner = new address[](1);
        bobSigner[0] = bob.addr;
        vm.prank(deployerRoleAccount.addr);
        bobTreasury = factory.deployTreasurySafe(bobSigner, 1, uint256(SALT) + 1);
        _;
    }

    modifier givenHarnessedStakingIsDeployed(address treasury) {
        vm.startPrank(initialGovenor.addr);
        factory.setStakingImplementation(address(new StakingHarness()));
        vm.stopPrank();

        vm.prank(deployerRoleAccount.addr);
        stakingHarness = StakingHarness(factory.deployStaking(treasury));

        _;
    }

    modifier givenMockDistributorIsDeployed() {
        distributor = IDistributor(address(new MockVerifier(keccak256("anyhash"), address(token))));
        vm.prank(initialGovenor.addr);
        registry.setStakingDistributor(address(distributor));
        _;
    }

    modifier givenBountyIsDeployed(address treasury) {
        vm.prank(deployerRoleAccount.addr);
        factory.deployBounty(treasury);
        _;
    }

    modifier givenReporterIsDeployed() {
        vm.prank(initialGovenor.addr);
        factory.deployReporterNFT();
        _;
    }

    modifier givenSystemIsDeployed() {
        _systemIsDeployed();
        _;
    }

    function _systemIsDeployed()
        internal
        givenTokenIsDeployed
        givenImplementatonsAreDeployed
        givenFactoryIsDeployed
        givenSystemContractsAreDeployed
        givenAliceTreasuryIsDeployed
        givenBobTreasuryIsDeployed
        givenHarnessedStakingIsDeployed(bobTreasury)
        givenHarnessedStakingIsDeployed(aliceTreasury)
        givenMockDistributorIsDeployed
        givenReporterIsDeployed
        givenBountyIsDeployed(bobTreasury)
        givenBountyIsDeployed(aliceTreasury)
    /* solhint-disable-next-line no-empty-blocks */
    { }

    modifier givenAStakerAccountHasTokenToDeposit(address account, uint256 amount) {
        deal(address(token), account, amount, true);
        _;
    }

    modifier givenBountyIsReported(address reporter, address treasury, uint256 amount) {
        deal(address(token), reporter, amount, true);
        (,, address _bounty) = registry.packages(treasury);
        Bounty bounty = Bounty(_bounty);

        vm.prank(reporter);
        token.approve(address(bounty), amount);

        vm.prank(reporter);
        bounty.createReport(amount, keccak256(abi.encode(reporter, treasury, amount)));
        _;
    }

    modifier givenBountyIsRejected(uint256 id, address treasury) {
        (,, address _bounty) = registry.packages(treasury);
        Bounty bounty = Bounty(_bounty);
        vm.prank(treasury);
        bounty.rejectReport(id);
        _;
    }

    modifier givenReporterIsSlashed(uint256 id, address treasury) {
        (,, address _bounty) = registry.packages(treasury);
        Bounty bounty = Bounty(_bounty);
        bounty.slashReporter(id);
        _;
    }

    modifier givenBountyIsDisputed(uint256 id, address treasury) {
        (,, address _bounty) = registry.packages(treasury);
        Bounty bounty = Bounty(_bounty);
        (,,, address reporter, uint256 staked,,,,) = bounty.reports(id);
        deal(address(token), reporter, staked, true);
        vm.prank(reporter);
        token.approve(address(bounty), staked);
        vm.prank(reporter);
        bounty.appealDecision(id, staked, keccak256(abi.encodePacked(id, staked)));
        _;
    }

    modifier givenBountyIsWithdrawn(uint256 id, address treasury) {
        (,, address _bounty) = registry.packages(treasury);
        Bounty bounty = Bounty(_bounty);
        (,,, address reporter,,,,,) = bounty.reports(id);
        vm.prank(reporter);
        bounty.withdrawReport(id);
        _;
    }

    modifier givenRequestExtension(uint256 id, address treasury) {
        (,, address _bounty) = registry.packages(treasury);
        Bounty bounty = Bounty(_bounty);
        vm.prank(treasury);
        bounty.requestExtension(id);
        _;
    }

    modifier givenBountyIsAccepted(uint256 id, address treasury) {
        (,, address _bounty) = registry.packages(treasury);
        Bounty bounty = Bounty(_bounty);
        vm.prank(treasury);
        bounty.acceptReport(id);
        _;
    }

    modifier givenDaoAcceptedReport(uint256 id, address treasury) {
        (,, address _bounty) = registry.packages(treasury);
        Bounty bounty = Bounty(_bounty);
        address dao = registry.owner();
        vm.prank(dao);
        bounty.daoDecision(id, true);
        _;
    }

    modifier givenDaoRejectedReport(uint256 id, address treasury) {
        (,, address _bounty) = registry.packages(treasury);
        Bounty bounty = Bounty(_bounty);
        address dao = registry.owner();
        vm.prank(dao);
        bounty.daoDecision(id, false);
        _;
    }

    modifier givenBountyIsMissed(uint256 id, address treasury) {
        (,, address _bounty) = registry.packages(treasury);
        Bounty bounty = Bounty(_bounty);
        (,,,,, uint128 expiration,,,) = bounty.reports(id);
        vm.warp(expiration + 1);
        bounty.missed(id);
        _;
    }

    modifier givenNewBlock() {
        vm.warp(block.timestamp + 1);
        _;
    }

    modifier givenWait(uint256 timeWaited) {
        vm.warp(block.timestamp + timeWaited);
        _;
    }

    modifier givenBondRage(uint128 range, address treasury) {
        vm.prank(initialGovenor.addr);
        registry.setRange(uint256(IRegistry.VariableKey.BOND_AMOUNT), IRegistry.Range(range, range));

        (,, address _bounty) = registry.packages(treasury);
        Bounty bounty = Bounty(_bounty);
        vm.prank(treasury);
        bounty.setBondRange(IRegistry.Range(range, range));
        _;
    }
}
