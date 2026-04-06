// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title VerificationContract
 * @notice Manages the two-stage verification workflow for produce batches.
 *         A buyer must approve quality AND an exporter must confirm export
 *         readiness before a batch is considered fully verified.
 *
 * @dev    Student 1 - 202204630 - mohammudzakir makarani
 *
 *         WHY TWO-STAGE VERIFICATION?
 *         Single-party approval is vulnerable to collusion — a corrupt
 *         buyer could approve fake or low-quality produce for personal
 *         gain. Requiring two independent parties (buyer + exporter)
 *         means both would have to be corrupt simultaneously, making
 *         fraud significantly harder and more costly to execute.
 *
 *         Once both approvals are recorded, this contract automatically
 *         triggers payment release on the PaymentEscrow contract.
 *         This is the automation that guarantees fair payment to farmers
 *         without relying on any human intermediary.
 */

/// @notice Minimal interface to interact with ProduceRegistry
interface IProduceRegistry {
    function batchIsRegistered(string memory batchId) external view returns (bool);
    function getFarmer(string memory batchId) external view returns (address);
    function updateStatus(string memory batchId, uint8 newStatus) external;
    function isBuyer(address account) external view returns (bool);
    function isExporter(address account) external view returns (bool);
}

/// @notice Minimal interface to interact with PaymentEscrow
interface IPaymentEscrow {
    function releasePayment(string memory batchId) external;
    function hasDeposit(string memory batchId) external view returns (bool);
}

contract VerificationContract {

    // ═══════════════════════════════════════════════════════════
    //  STRUCTS
    // ═══════════════════════════════════════════════════════════

    /**
     * @notice Tracks the verification state of a single produce batch.
     *         Both buyerApproved and exporterConfirmed must be true
     *         before the batch reaches Verified status and payment
     *         is released.
     */
    struct VerificationRecord {
        string  batchId;              // Which batch this record is for
        address buyer;                // Buyer who approved quality
        address exporter;             // Exporter who confirmed readiness
        bool    buyerApproved;        // True once buyer approves quality
        bool    exporterConfirmed;    // True once exporter confirms export
        uint256 buyerApprovalTime;    // Timestamp of buyer approval
        uint256 exporterConfirmTime;  // Timestamp of exporter confirmation
        bool    isFullyVerified;      // True when both approvals received
    }

    // ═══════════════════════════════════════════════════════════
    //  STATE VARIABLES
    // ═══════════════════════════════════════════════════════════

    /// @notice Admin who deployed this contract
    address public admin;

    /// @notice Address of the deployed ProduceRegistry contract
    address public produceRegistryAddress;

    /// @notice Address of the deployed PaymentEscrow contract
    address public paymentEscrowAddress;

    /// @notice Maps batchId to its VerificationRecord
    mapping(string => VerificationRecord) public verificationRecords;

    /// @notice Tracks which batches have an open verification request
    mapping(string => bool) public hasVerificationRequest;

    // ═══════════════════════════════════════════════════════════
    //  EVENTS
    // ═══════════════════════════════════════════════════════════

    event VerificationRequested(
        string  indexed batchId,
        address indexed requestedBy,
        uint256         timestamp
    );

    event QualityApproved(
        string  indexed batchId,
        address indexed buyer,
        uint256         timestamp
    );

    event ExportConfirmed(
        string  indexed batchId,
        address indexed exporter,
        uint256         timestamp
    );

    event BatchFullyVerified(
        string  indexed batchId,
        address indexed buyer,
        address indexed exporter,
        uint256         timestamp
    );

    event BatchRejected(
        string  indexed batchId,
        address indexed rejectedBy,
        string          reason,
        uint256         timestamp
    );

    // ═══════════════════════════════════════════════════════════
    //  MODIFIERS
    // ═══════════════════════════════════════════════════════════

    modifier onlyAdmin() {
        require(msg.sender == admin, "VerificationContract: caller is not admin");
        _;
    }

    /// @dev Only authorized buyers from ProduceRegistry can call this
    modifier onlyBuyer() {
        require(
            IProduceRegistry(produceRegistryAddress).isBuyer(msg.sender),
            "VerificationContract: caller is not an authorized buyer"
        );
        _;
    }

    /// @dev Only authorized exporters from ProduceRegistry can call this
    modifier onlyExporter() {
        require(
            IProduceRegistry(produceRegistryAddress).isExporter(msg.sender),
            "VerificationContract: caller is not an authorized exporter"
        );
        _;
    }

    /// @dev Ensures a verification request exists for this batch
    modifier requestMustExist(string memory batchId) {
        require(
            hasVerificationRequest[batchId],
            "VerificationContract: no verification request for this batch"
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
            "VerificationContract: invalid ProduceRegistry address"
        );
        produceRegistryAddress = _produceRegistryAddress;
        admin = msg.sender;
    }

    // ═══════════════════════════════════════════════════════════
    //  ADMIN FUNCTIONS
    // ═══════════════════════════════════════════════════════════

    /**
     * @notice Set the PaymentEscrow contract address
     * @dev    Called once after PaymentEscrow is deployed.
     *         This wires up the automatic payment release trigger.
     * @param _paymentEscrowAddress  Address of the deployed PaymentEscrow
     */
    function setPaymentEscrowAddress(address _paymentEscrowAddress) external onlyAdmin {
        require(_paymentEscrowAddress != address(0), "VerificationContract: invalid address");
        paymentEscrowAddress = _paymentEscrowAddress;
    }

    // ═══════════════════════════════════════════════════════════
    //  CORE FUNCTIONS
    // ═══════════════════════════════════════════════════════════

    /**
     * @notice Open a verification request for a registered produce batch
     * @dev    Anyone can request verification for a batch that exists
     *         in ProduceRegistry. This opens the window for buyer and
     *         exporter to submit their approvals.
     * @param batchId  The batch to submit for verification
     */
    function requestVerification(string memory batchId) external {
        require(
            IProduceRegistry(produceRegistryAddress).batchIsRegistered(batchId),
            "VerificationContract: batch not found in ProduceRegistry"
        );
        require(
            !hasVerificationRequest[batchId],
            "VerificationContract: verification already requested for this batch"
        );

        verificationRecords[batchId] = VerificationRecord({
            batchId:             batchId,
            buyer:               address(0),
            exporter:            address(0),
            buyerApproved:       false,
            exporterConfirmed:   false,
            buyerApprovalTime:   0,
            exporterConfirmTime: 0,
            isFullyVerified:     false
        });

        hasVerificationRequest[batchId] = true;
        emit VerificationRequested(batchId, msg.sender, block.timestamp);
    }

    /**
     * @notice Buyer approves the quality of a produce batch
     *
     * @dev    The buyer has physically inspected or tested the batch
     *         and confirms the quality meets the agreed standard.
     *         This records the first of two required approvals.
     *
     *         After calling this, the function checks whether the
     *         exporter has already confirmed. If both approvals are
     *         now present, it triggers the full verification flow.
     *
     * @param batchId  The batch to approve
     */
    function approveQuality(string memory batchId)
        external
        onlyBuyer
        requestMustExist(batchId)
    {
        VerificationRecord storage record = verificationRecords[batchId];

        require(!record.isFullyVerified,  "VerificationContract: batch already fully verified");
        require(!record.buyerApproved,    "VerificationContract: buyer already approved this batch");

        record.buyer            = msg.sender;
        record.buyerApproved    = true;
        record.buyerApprovalTime= block.timestamp;

        emit QualityApproved(batchId, msg.sender, block.timestamp);

        // Check if both approvals are now in place
        _checkAndFinalizeVerification(batchId);
    }

    /**
     * @notice Exporter confirms that the batch is ready for export
     *
     * @dev    The exporter confirms the batch meets export requirements
     *         (e.g. phytosanitary standards, moisture content, packaging).
     *         This records the second of two required approvals.
     *
     *         After calling this, the function checks whether the buyer
     *         has already approved. If both approvals are now present,
     *         it triggers the full verification flow.
     *
     * @param batchId  The batch to confirm
     */
    function confirmExport(string memory batchId)
        external
        onlyExporter
        requestMustExist(batchId)
    {
        VerificationRecord storage record = verificationRecords[batchId];

        require(!record.isFullyVerified,    "VerificationContract: batch already fully verified");
        require(!record.exporterConfirmed,  "VerificationContract: exporter already confirmed this batch");

        record.exporter            = msg.sender;
        record.exporterConfirmed   = true;
        record.exporterConfirmTime = block.timestamp;

        emit ExportConfirmed(batchId, msg.sender, block.timestamp);

        // Check if both approvals are now in place
        _checkAndFinalizeVerification(batchId);
    }

    /**
     * @notice Reject a produce batch during verification
     * @dev    Either buyer or exporter can reject. This sets the batch
     *         to Disputed status, blocking payment release and allowing
     *         the buyer to reclaim escrow funds.
     * @param batchId  The batch to reject
     * @param reason   Explanation of why the batch is being rejected
     */
    function rejectBatch(string memory batchId, string memory reason)
        external
        requestMustExist(batchId)
    {
        require(
            IProduceRegistry(produceRegistryAddress).isBuyer(msg.sender) ||
            IProduceRegistry(produceRegistryAddress).isExporter(msg.sender),
            "VerificationContract: not authorized to reject"
        );
        require(bytes(reason).length > 0, "VerificationContract: reason cannot be empty");

        VerificationRecord storage record = verificationRecords[batchId];
        require(!record.isFullyVerified, "VerificationContract: cannot reject a verified batch");

        // Update status to Disputed in ProduceRegistry (Status.Disputed = 3)
        IProduceRegistry(produceRegistryAddress).updateStatus(batchId, 3);

        emit BatchRejected(batchId, msg.sender, reason, block.timestamp);
    }

    // ═══════════════════════════════════════════════════════════
    //  INTERNAL FUNCTIONS
    //  Internal functions can only be called from within this
    //  contract — not from outside. They are cheaper than public
    //  functions because they do not appear in the ABI.
    // ═══════════════════════════════════════════════════════════

    /**
     * @notice Check if both approvals are in place and finalize if so
     *
     * @dev    This is called after every approveQuality() and
     *         confirmExport() call. It checks whether both approvals
     *         have been recorded. If yes:
     *         1. Marks the record as fully verified
     *         2. Updates ProduceRegistry status to Verified (1)
     *         3. Triggers payment release on PaymentEscrow if a
     *            deposit exists for this batch
     *
     *         This is the core automation of the platform — no human
     *         needs to manually trigger payment after verification.
     *
     * @param batchId  The batch to check and potentially finalize
     */
    function _checkAndFinalizeVerification(string memory batchId) internal {
        VerificationRecord storage record = verificationRecords[batchId];

        if (record.buyerApproved && record.exporterConfirmed) {
            record.isFullyVerified = true;

            // Update status to Verified in ProduceRegistry (Status.Verified = 1)
            IProduceRegistry(produceRegistryAddress).updateStatus(batchId, 1);

            emit BatchFullyVerified(
                batchId,
                record.buyer,
                record.exporter,
                block.timestamp
            );

            // Automatically release payment if escrow has funds for this batch
            if (
                paymentEscrowAddress != address(0) &&
                IPaymentEscrow(paymentEscrowAddress).hasDeposit(batchId)
            ) {
                IPaymentEscrow(paymentEscrowAddress).releasePayment(batchId);
            }
        }
    }

    // ═══════════════════════════════════════════════════════════
    //  VIEW FUNCTIONS — zero gas when called externally
    // ═══════════════════════════════════════════════════════════

    /**
     * @notice Check whether a batch has been fully verified
     * @param batchId  The batch to check
     * @return True if both buyer and exporter have approved
     */
    function isFullyVerified(string memory batchId) external view returns (bool) {
        return verificationRecords[batchId].isFullyVerified;
    }

    /**
     * @notice Get the full verification record for a batch
     * @param batchId  The batch to look up
     * @return The complete VerificationRecord struct
     */
    function getVerificationRecord(string memory batchId)
        external
        view
        returns (VerificationRecord memory)
    {
        return verificationRecords[batchId];
    }

    /**
     * @notice Check whether buyer has approved a batch
     * @param batchId  The batch to check
     * @return True if buyer has approved
     */
    function isBuyerApproved(string memory batchId) external view returns (bool) {
        return verificationRecords[batchId].buyerApproved;
    }

    /**
     * @notice Check whether exporter has confirmed a batch
     * @param batchId  The batch to check
     * @return True if exporter has confirmed
     */
    function isExporterConfirmed(string memory batchId) external view returns (bool) {
        return verificationRecords[batchId].exporterConfirmed;
    }
}