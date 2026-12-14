// SPDX-License-Identifier: MIT
pragma solidity >=0.8.0 <0.9.0;

contract OptimisticOracle {
    ////////////////
    /// Enums //////
    ////////////////

    enum State {
        Invalid,
        Asserted,
        Proposed,
        Disputed,
        Settled,
        Expired
    }

    /////////////////
    /// Errors //////
    /////////////////

    error AssertionNotFound();
    error AssertionProposed();
    error InvalidValue();
    error InvalidTime();
    error ProposalDisputed();
    error NotProposedAssertion();
    error AlreadyClaimed();
    error AlreadySettled();
    error AwaitingDecider();
    error NotDisputedAssertion();
    error OnlyDecider();
    error OnlyOwner();
    error TransferFailed();

    //////////////////////
    /// State Variables //
    //////////////////////

    struct EventAssertion {
        address asserter;
        address proposer;
        address disputer;
        bool proposedOutcome;
        bool resolvedOutcome;
        uint256 reward;
        uint256 bond;
        uint256 startTime;
        uint256 endTime;
        bool claimed;
        address winner;
        string description;
    }

    uint256 public constant MINIMUM_ASSERTION_WINDOW = 3 minutes;
    uint256 public constant DISPUTE_WINDOW = 3 minutes;
    address public decider;
    address public owner;
    uint256 public nextAssertionId = 1;
    mapping(uint256 => EventAssertion) public assertions;

    ////////////////
    /// Events /////
    ////////////////

    event EventAsserted(uint256 assertionId, address asserter, string description, uint256 reward);
    event OutcomeProposed(uint256 assertionId, address proposer, bool outcome);
    event OutcomeDisputed(uint256 assertionId, address disputer);
    event AssertionSettled(uint256 assertionId, bool outcome, address winner);
    event DeciderUpdated(address oldDecider, address newDecider);
    event RewardClaimed(uint256 assertionId, address winner, uint256 amount);
    event RefundClaimed(uint256 assertionId, address asserter, uint256 amount);

    ///////////////////
    /// Modifiers /////
    ///////////////////

    /**
     * @notice Modifier to restrict function access to the designated decider
     * @dev Ensures only the decider can settle disputed assertions
     */
    modifier onlyDecider() {
        if (msg.sender != decider) revert OnlyDecider();
        _;
    }

    /**
     * @notice Modifier to restrict function access to the contract owner
     * @dev Ensures only the owner can update critical contract parameters
     */
    modifier onlyOwner() {
        if (msg.sender != owner) revert OnlyOwner();
        _;
    }

    ///////////////////
    /// Constructor ///
    ///////////////////

    constructor(address _decider) {
        decider = _decider;
        owner = msg.sender;
    }

    ///////////////////
    /// Functions /////
    ///////////////////

    /**
     * @notice Updates the decider address (only contract owner)
     * @dev Changes the address authorized to settle disputed assertions.
     *      Emits DeciderUpdated event with old and new addresses.
     * @param _decider The new address that will act as decider for disputed assertions
     */
    function setDecider(address _decider) external onlyOwner {
        address oldDecider = address(decider);
        decider = _decider;
        emit DeciderUpdated(oldDecider, _decider);
    }

    /**
     * @notice Returns the complete assertion details for a given assertion ID
     * @dev Provides access to all fields of the EventAssertion struct
     * @param assertionId The unique identifier of the assertion to retrieve
     * @return The complete EventAssertion struct containing all assertion data
     */
    function getAssertion(uint256 assertionId) external view returns (EventAssertion memory) {
        return assertions[assertionId];
    }

    /**
     * @notice Creates a new assertion about an event with a true/false outcome
     * @dev Requires ETH payment as reward for correct proposers. Bond requirement is 2x the reward.
     *      Sets default timestamps if not provided. Validates timing requirements.
     * @param description Human-readable description of the event (e.g. "Did X happen by time Y?")
     * @param startTime When proposals can begin (0 for current block timestamp)
     * @param endTime When the assertion expires (0 for startTime + minimum window)
     * @return The unique assertion ID for the newly created assertion
     */
    function assertEvent(
        string memory description,
        uint256 startTime,
        uint256 endTime
    ) external payable returns (uint256) {
        if (msg.value == 0) revert InvalidValue();
        uint256 s = startTime == 0 ? block.timestamp : startTime;
        uint256 e = endTime == 0 ? s + MINIMUM_ASSERTION_WINDOW : endTime;
        if (s < block.timestamp || e < s + MINIMUM_ASSERTION_WINDOW) revert InvalidTime();

        uint256 assertionId = nextAssertionId++;
        assertions[assertionId] = EventAssertion({
            asserter: msg.sender,
            proposer: address(0),
            disputer: address(0),
            proposedOutcome: false,
            resolvedOutcome: false,
            reward: msg.value,
            bond: msg.value * 2,
            startTime: s,
            endTime: e,
            claimed: false,
            winner: address(0),
            description: description
        });

        emit EventAsserted(assertionId, msg.sender, description, msg.value);
        return assertionId;
    }

    function proposeOutcome(uint256 assertionId, bool outcome) external payable {
        EventAssertion storage a = assertions[assertionId];
        if (a.asserter == address(0)) revert AssertionNotFound();
        if (a.proposer != address(0)) revert AssertionProposed();
        if (block.timestamp < a.startTime || block.timestamp > a.endTime) revert InvalidTime();
        if (msg.value != a.bond) revert InvalidValue();

        a.proposer = msg.sender;
        a.proposedOutcome = outcome;
        a.endTime = block.timestamp + DISPUTE_WINDOW;

        emit OutcomeProposed(assertionId, msg.sender, outcome);
    }

    function disputeOutcome(uint256 assertionId) external payable {
        EventAssertion storage a = assertions[assertionId];
        if (a.asserter == address(0)) revert AssertionNotFound();
        if (a.proposer == address(0)) revert NotProposedAssertion();
        if (a.disputer != address(0)) revert ProposalDisputed();
        if (block.timestamp > a.endTime) revert InvalidTime();
        if (msg.value != a.bond) revert InvalidValue();

        a.disputer = msg.sender;
        emit OutcomeDisputed(assertionId, msg.sender);
    }

    function claimUndisputedReward(uint256 assertionId) external {
        EventAssertion storage a = assertions[assertionId];
        if (a.asserter == address(0)) revert AssertionNotFound();
        if (a.proposer == address(0)) revert NotProposedAssertion();
        if (a.disputer != address(0)) revert ProposalDisputed();
        if (block.timestamp <= a.endTime) revert InvalidTime();
        if (a.claimed) revert AlreadyClaimed();

        a.claimed = true;
        a.winner = a.proposer;
        a.resolvedOutcome = a.proposedOutcome;

        uint256 payout = a.reward + a.bond;
        (bool ok, ) = payable(a.proposer).call{ value: payout }("");
        if (!ok) revert TransferFailed();

        emit RewardClaimed(assertionId, a.proposer, payout);
    }

    function claimDisputedReward(uint256 assertionId) external {
        EventAssertion storage a = assertions[assertionId];
        if (a.asserter == address(0)) revert AssertionNotFound();
        if (a.disputer == address(0)) revert NotDisputedAssertion();
        if (a.winner == address(0)) revert AwaitingDecider();
        if (a.claimed) revert AlreadyClaimed();

        a.claimed = true;
        uint256 winnerPayout = a.reward + a.bond;
        (bool ok1, ) = payable(a.winner).call{ value: winnerPayout }("");
        if (!ok1) revert TransferFailed();

        (bool ok2, ) = payable(decider).call{ value: a.bond }("");
        if (!ok2) revert TransferFailed();

        emit RewardClaimed(assertionId, a.winner, winnerPayout);
    }

    function claimRefund(uint256 assertionId) external {
        EventAssertion storage a = assertions[assertionId];
        if (a.asserter == address(0)) revert AssertionNotFound();
        if (a.proposer != address(0)) revert AssertionProposed();
        if (block.timestamp <= a.endTime) revert InvalidTime();
        if (a.claimed) revert AlreadyClaimed();

        a.claimed = true;
        (bool ok, ) = payable(a.asserter).call{ value: a.reward }("");
        if (!ok) revert TransferFailed();

        emit RefundClaimed(assertionId, a.asserter, a.reward);
    }

    function settleAssertion(uint256 assertionId, bool resolvedOutcome) external onlyDecider {
        EventAssertion storage a = assertions[assertionId];
        if (a.asserter == address(0)) revert AssertionNotFound();
        if (a.disputer == address(0)) revert NotDisputedAssertion();
        if (a.winner != address(0)) revert AlreadySettled();

        a.resolvedOutcome = resolvedOutcome;
        a.winner = (resolvedOutcome == a.proposedOutcome) ? a.proposer : a.disputer;

        emit AssertionSettled(assertionId, resolvedOutcome, a.winner);
    }

    function getState(uint256 assertionId) external view returns (State) {
        EventAssertion storage a = assertions[assertionId];
        if (a.asserter == address(0)) return State.Invalid;
        if (a.winner != address(0)) return State.Settled;
        if (a.disputer != address(0)) return State.Disputed;
        if (a.proposer != address(0)) return block.timestamp > a.endTime ? State.Settled : State.Proposed;
        return block.timestamp > a.endTime ? State.Expired : State.Asserted;
    }

    function getResolution(uint256 assertionId) external view returns (bool) {
        EventAssertion storage a = assertions[assertionId];
        if (a.asserter == address(0)) revert AssertionNotFound();
        if (a.proposer == address(0)) revert NotProposedAssertion();
        if (a.disputer != address(0)) {
            if (a.winner == address(0)) revert AwaitingDecider();
            return a.resolvedOutcome;
        }
        if (block.timestamp <= a.endTime) revert InvalidTime();
        return a.proposedOutcome;
    }
}
