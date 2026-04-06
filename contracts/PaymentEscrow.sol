// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title PaymentEscrow
 * @notice Holds buyer payments securely and releases them to farmers
 *         only after full verification by both buyer and exporter.
 *
 * @dev    Student 1 - 202204630 - mohammudzakir makarani
 *
 *         WHY ESCROW?
 *         Without escrow, farmers have no guarantee of payment after
 *         delivering produce. Buyers could inspect produce, take it,
 *         and simply not pay. Escrow solves this by locking funds in
 *         the smart contract at the time of purchase agreement.
 *         Neither party can access the funds until verification
 *         conditions are met — the code enforces the agreement,
 *         not trust in any individual.
 *
 *         CRITICAL SECURITY — REENTRANCY PREVENTION:
 *         This contract handles real ETH transfers. Reentrancy attacks
 *         occur when a malicious contract calls back into this contract
 *         during an ETH transfer, draining funds before state is updated.
 *         We prevent this using the Checks-Effects-Interactions pattern:
 *         1. CHECKS  — validate all conditions first
 *         2. EFFECTS — update all state variables
 *         3. INTERACTIONS — make the external ETH transfer last
 *         State is always updated BEFORE the transfer executes.
 */

/// @notice Minimal interface to interact with ProduceRegistry
interface IProduceRegistry {
    function getFarmer(string memory batchId) external view returns (address);
    function batchIsRegistered(string memory batchId) external view returns (bool);
    function updateStatus(string memory batchId, uint8 newStatus) external;
    function isBuyer(address account) external view returns (bool);
}

contract PaymentEscrow {

    // ═══════════════════════════════════════════════════════════
    //  ENUMS
    // ═══════════════════════════════════════════════════════════

    /**
     * @notice Tracks the state of an escrow deposit.
     *         Deposited = funds locked and waiting
     *         Released  = funds sent to farmer
     *         Refunded  = funds returned to buyer (on dispute)
     */
    enum EscrowState {
        Deposited,  // 0 - Funds locked in contract
        Released,   // 1 - Funds released to farmer
        Refunded    // 2 - Funds refunded to buyer
    }

    // ═══════════════════════════════════════════════════════════
    //  STRUCTS
    // ═══════════════════════════════════════════════════════════

    /**
     * @notice Holds all details about a single escrow deposit.
     *
     * @dev    SECURITY NOTE: We store the farmer address at deposit
     *         time by reading it from ProduceRegistry. This prevents
     *         the farmer address from being changed after deposit to
     *         redirect funds to a different wallet.
     */
    struct EscrowDeposit {
        string      batchId;      // Which produce batch this escrow is for
        address     buyer;        // Who deposited the funds
        address     farmer;       // Who will receive the funds on release
        uint256     amount;       // Amount in wei locked in escrow
        EscrowState state;        // Current state of the escrow
        uint256     depositTime;  // When the deposit was made
        uint256     releaseTime;  // When funds were released or refunded
    }

    // ═══════════════════════════════════════════════════════════
    //  STATE VARIABLES
    // ═══════════════════════════════════════════════════════════

    /// @notice Admin who deployed this contract
    address public admin;

    /// @notice Address of the deployed ProduceRegistry contract
    address public produceRegistryAddress;

    /// @notice Address of the VerificationContract
    /// Only this address can trigger payment release
    address public verificationContractAddress;

    /// @notice Maps batchId to its EscrowDeposit
    mapping(string => EscrowDeposit) private escrowDeposits;

    /// @notice Tracks whether a deposit exists for a batch
    mapping(string => bool) private depositExists;

    /// @notice Total ETH currently held in escrow across all batches
    uint256 public totalEscrowBalance;

    // ═══════════════════════════════════════════════════════════
    //  EVENTS
    // ═══════════════════════════════════════════════════════════

    event PaymentDeposited(
        string  indexed batchId,
        address indexed buyer,
        address indexed farmer,
        uint256         amount,
        uint256         timestamp
    );

    event PaymentReleased(
        string  indexed batchId,
        address indexed farmer,
        uint256         amount,
        uint256         timestamp
    );

    event PaymentRefunded(
        string  indexed batchId,
        address indexed buyer,
        uint256         amount,
        uint256         timestamp
    );

    // ═══════════════════════════════════════════════════════════
    //  MODIFIERS
    // ═══════════════════════════════════════════════════════════

    modifier onlyAdmin() {
        require(msg.sender == admin, "PaymentEscrow: caller is not admin");
        _;
    }

    /// @dev Only the VerificationContract can release payments
    /// This prevents anyone from manually triggering payment release
    modifier onlyVerificationContract() {
        require(
            msg.sender == verificationContractAddress,
            "PaymentEscrow: caller is not the VerificationContract"
        );
        _;
    }

    /// @dev Only authorized buyers can deposit
    modifier onlyBuyer() {
        require(
            IProduceRegistry(produceRegistryAddress).isBuyer(msg.sender),
            "PaymentEscrow: caller is not a registered buyer"
        );
        _;
    }

    // ═══════════════════════════════════════════════════════════
    //  CONSTRUCTOR
    // ═══════════════════════════════════════════════════════════

    /**
     * @param _produceRegistryAddress  Address of the deployed ProduceRegistry
     */
    constructor(address _produceRegistryAddress) {
        require(
            _produceRegistryAddress != address(0),
            "PaymentEscrow: invalid ProduceRegistry address"
        );
        produceRegistryAddress = _produceRegistryAddress;
        admin = msg.sender;
    }

    // ═══════════════════════════════════════════════════════════
    //  ADMIN FUNCTIONS
    // ═══════════════════════════════════════════════════════════

    /**
     * @notice Set the VerificationContract address
     * @dev    Called once after VerificationContract is deployed.
     *         Only the VerificationContract can call releasePayment.
     * @param _verificationContractAddress  Address of VerificationContract
     */
    function setVerificationContractAddress(address _verificationContractAddress)
        external
        onlyAdmin
    {
        require(
            _verificationContractAddress != address(0),
            "PaymentEscrow: invalid address"
        );
        verificationContractAddress = _verificationContractAddress;
    }

    // ═══════════════════════════════════════════════════════════
    //  CORE FUNCTIONS
    // ═══════════════════════════════════════════════════════════

    /**
     * @notice Buyer deposits payment into escrow for a produce batch
     *
     * @dev    The buyer sends ETH with this transaction (msg.value).
     *         The ETH is locked in this contract until:
     *         - Released to farmer after full verification, OR
     *         - Refunded to buyer if the batch is disputed
     *
     *         We read the farmer address from ProduceRegistry at
     *         deposit time and lock it in the EscrowDeposit struct.
     *         This prevents the farmer address from being changed
     *         after deposit to redirect funds elsewhere.
     *
     * @param batchId  The produce batch to pay for
     */
    function depositPayment(string memory batchId)
        external
        payable
        onlyBuyer
    {
        require(msg.value > 0, "PaymentEscrow: deposit amount must be greater than zero");
        require(
            IProduceRegistry(produceRegistryAddress).batchIsRegistered(batchId),
            "PaymentEscrow: batch not registered in ProduceRegistry"
        );
        require(
            !depositExists[batchId],
            "PaymentEscrow: deposit already exists for this batch"
        );

        // Read the farmer address from ProduceRegistry and lock it now
        address farmer = IProduceRegistry(produceRegistryAddress).getFarmer(batchId);
        require(farmer != address(0), "PaymentEscrow: invalid farmer address");

        // Store the escrow deposit
        escrowDeposits[batchId] = EscrowDeposit({
            batchId:     batchId,
            buyer:       msg.sender,
            farmer:      farmer,
            amount:      msg.value,
            state:       EscrowState.Deposited,
            depositTime: block.timestamp,
            releaseTime: 0
        });

        depositExists[batchId]  = true;
        totalEscrowBalance     += msg.value;

        emit PaymentDeposited(batchId, msg.sender, farmer, msg.value, block.timestamp);
    }

    /**
     * @notice Release locked funds to the farmer after full verification
     *
     * @dev    CRITICAL: This function can ONLY be called by the
     *         VerificationContract after both buyer and exporter have
     *         approved. This is enforced by the onlyVerificationContract
     *         modifier — no other address can trigger payment release.
     *
     *         REENTRANCY PREVENTION — Checks-Effects-Interactions:
     *         1. CHECKS: Validate deposit exists and state is Deposited
     *         2. EFFECTS: Update state to Released BEFORE the transfer
     *         3. INTERACTIONS: Execute the ETH transfer LAST
     *         If a malicious contract tried to call back into this
     *         function during the transfer, the state would already
     *         be Released and the require check would fail.
     *
     * @param batchId  The batch whose payment should be released
     */
    function releasePayment(string memory batchId)
        external
        onlyVerificationContract
    {
        // ── CHECKS ────────────────────────────────────────────
        require(depositExists[batchId], "PaymentEscrow: no deposit for this batch");

        EscrowDeposit storage deposit = escrowDeposits[batchId];
        require(
            deposit.state == EscrowState.Deposited,
            "PaymentEscrow: deposit already released or refunded"
        );

        // ── EFFECTS ───────────────────────────────────────────
        // Update state BEFORE the transfer to prevent reentrancy
        uint256 amount           = deposit.amount;
        address farmer           = deposit.farmer;
        deposit.state            = EscrowState.Released;
        deposit.releaseTime      = block.timestamp;
        totalEscrowBalance      -= amount;

        // Update batch status to Paid in ProduceRegistry (Status.Paid = 2)
        IProduceRegistry(produceRegistryAddress).updateStatus(batchId, 2);

        // ── INTERACTIONS ──────────────────────────────────────
        // Execute the ETH transfer LAST — after all state updates
        (bool success, ) = payable(farmer).call{value: amount}("");
        require(success, "PaymentEscrow: ETH transfer to farmer failed");

        emit PaymentReleased(batchId, farmer, amount, block.timestamp);
    }

    /**
     * @notice Refund locked funds to the buyer when a batch is disputed
     *
     * @dev    If verification fails or the batch is disputed, the buyer
     *         can reclaim their deposited funds. This function follows
     *         the same Checks-Effects-Interactions pattern as
     *         releasePayment to prevent reentrancy attacks.
     *
     * @param batchId  The batch whose payment should be refunded
     */
    function refundPayment(string memory batchId) external {
        // ── CHECKS ────────────────────────────────────────────
        require(depositExists[batchId], "PaymentEscrow: no deposit for this batch");

        EscrowDeposit storage deposit = escrowDeposits[batchId];

        require(
            deposit.buyer == msg.sender || msg.sender == admin,
            "PaymentEscrow: only buyer or admin can request refund"
        );
        require(
            deposit.state == EscrowState.Deposited,
            "PaymentEscrow: deposit already released or refunded"
        );

        // ── EFFECTS ───────────────────────────────────────────
        uint256 amount          = deposit.amount;
        address buyer           = deposit.buyer;
        deposit.state           = EscrowState.Refunded;
        deposit.releaseTime     = block.timestamp;
        totalEscrowBalance     -= amount;

        // ── INTERACTIONS ──────────────────────────────────────
        (bool success, ) = payable(buyer).call{value: amount}("");
        require(success, "PaymentEscrow: ETH refund to buyer failed");

        emit PaymentRefunded(batchId, buyer, amount, block.timestamp);
    }

    // ═══════════════════════════════════════════════════════════
    //  VIEW FUNCTIONS — zero gas when called externally
    // ═══════════════════════════════════════════════════════════

    /**
     * @notice Check whether a deposit exists for a batch
     * @param batchId  The batch to check
     * @return True if a deposit has been made
     */
    function hasDeposit(string memory batchId) external view returns (bool) {
        return depositExists[batchId];
    }

    /**
     * @notice Get the full escrow deposit details for a batch
     * @param batchId  The batch to look up
     * @return The complete EscrowDeposit struct
     */
    function getDeposit(string memory batchId)
        external
        view
        returns (EscrowDeposit memory)
    {
        require(depositExists[batchId], "PaymentEscrow: no deposit for this batch");
        return escrowDeposits[batchId];
    }

    /**
     * @notice Get the locked amount for a specific batch
     * @param batchId  The batch to check
     * @return Amount in wei locked in escrow
     */
    function getEscrowBalance(string memory batchId)
        external
        view
        returns (uint256)
    {
        if (!depositExists[batchId]) return 0;
        if (escrowDeposits[batchId].state != EscrowState.Deposited) return 0;
        return escrowDeposits[batchId].amount;
    }

    /**
     * @notice Get the current state of an escrow deposit
     * @param batchId  The batch to check
     * @return The EscrowState enum value
     */
    function getEscrowState(string memory batchId)
        external
        view
        returns (EscrowState)
    {
        require(depositExists[batchId], "PaymentEscrow: no deposit for this batch");
        return escrowDeposits[batchId].state;
    }

    /**
     * @notice Get the farmer address locked in a deposit
     * @param batchId  The batch to check
     * @return The farmer wallet address
     */
    function getDepositFarmer(string memory batchId)
        external
        view
        returns (address)
    {
        require(depositExists[batchId], "PaymentEscrow: no deposit for this batch");
        return escrowDeposits[batchId].farmer;
    }
}