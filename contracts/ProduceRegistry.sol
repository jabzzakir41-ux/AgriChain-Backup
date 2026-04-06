// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title ProduceRegistry
 * @notice Core contract for the Agricultural Supply Chain Platform.
 *         Farmers register produce batches with cryptographic hashing
 *         of all metadata. The hash acts as a tamper-proof fingerprint —
 *         any modification to any field produces a completely different hash,
 *         immediately revealing fraud or data manipulation.
 *
 * @dev    Student 1 - 202204630 mohammudzakir makarani
 *         Key cryptographic mechanism: keccak256 hashing via abi.encodePacked.
 *         Access control: onlyAdmin, onlyFarmer, onlyBuyer, onlyExporter modifiers.
 *         Gas optimization: mappings for O(1) lookups, events for audit trail,
 *         bytes32 for fixed-size hash storage, IPFS for off-chain file storage.
 */
contract ProduceRegistry {

    // ═══════════════════════════════════════════════════════════
    //  ENUMS
    // ═══════════════════════════════════════════════════════════

    /**
     * @notice Tracks the lifecycle status of a produce batch.
     *         Each status maps to a uint8 value internally:
     *         Pending=0, Verified=1, Paid=2, Disputed=3
     */
    enum Status {
        Pending,    // Registered but not yet verified by buyer and exporter
        Verified,   // Both buyer and exporter have approved the batch
        Paid,       // Payment has been released to the farmer
        Disputed    // Batch has been flagged as fraudulent or problematic
    }

    // ═══════════════════════════════════════════════════════════
    //  STRUCTS
    //
    //  GAS OPTIMIZATION NOTE:
    //  bytes32 is used for produceHash because a keccak256 hash
    //  is always exactly 32 bytes. Using bytes32 costs one storage
    //  slot vs string which requires dynamic allocation.
    //  uint256 is used for quantity and timestamp as the EVM
    //  operates natively on 256-bit words.
    // ═══════════════════════════════════════════════════════════

    struct ProduceBatch {
        bytes32 produceHash;      // keccak256 fingerprint of all metadata
        string  batchId;          // Unique identifier for this produce batch
        address farmer;           // Wallet address of the registering farmer
        string  cropType;         // e.g. "Maize", "Soya", "Wheat", "Groundnuts"
        string  gpsCoordinates;   // Farm GPS location e.g. "-15.4167, 28.2833"
        string  inputsUsed;       // Fertilizers, pesticides, seeds used
        uint256 quantity;         // Quantity in kilograms
        string  ipfsCID;          // IPFS Content ID pointing to crop photos
        uint256 timestamp;        // Block timestamp at registration
        Status  status;           // Current lifecycle status
    }

    // ═══════════════════════════════════════════════════════════
    //  STATE VARIABLES
    //
    //  GAS OPTIMIZATION NOTE:
    //  All primary lookups use mappings instead of arrays.
    //  Mappings provide O(1) access — constant gas cost regardless
    //  of how many batches are registered. Arrays would require
    //  loops, costing gas proportional to the array length.
    // ═══════════════════════════════════════════════════════════

    /// @notice The admin is the deployer — registers approved participants
    address public admin;

    /// @notice Maps batchId to its ProduceBatch struct
    mapping(string => ProduceBatch) private produceBatches;

    /// @notice Tracks whether a batchId has been registered
    /// Used to prevent duplicate registrations (double-selling prevention)
    mapping(string => bool) private batchExists;

    /// @notice Whitelisted farmer addresses
    mapping(address => bool) public isFarmer;

    /// @notice Whitelisted buyer addresses
    mapping(address => bool) public isBuyer;

    /// @notice Whitelisted exporter addresses
    mapping(address => bool) public isExporter;

    /// @notice Authorized contract addresses that can update batch status
    /// This allows VerificationContract and PaymentEscrow to call updateStatus
    mapping(address => bool) public isAuthorizedContract;

    // ═══════════════════════════════════════════════════════════
    //  EVENTS
    //
    //  GAS OPTIMIZATION NOTE:
    //  Events cost approximately 375 gas per indexed topic.
    //  Storing the same data in a storage array would cost
    //  approximately 20,000 gas per slot — over 50x more expensive.
    //  We use events for the immutable audit trail because they
    //  are permanently logged on the blockchain at minimal cost.
    //
    //  The 'indexed' keyword allows filtering events by that
    //  field — e.g. find all batches from a specific farmer.
    // ═══════════════════════════════════════════════════════════

    event ProduceRegistered(
        string  indexed batchId,
        address indexed farmer,
        string          cropType,
        uint256         quantity,
        bytes32         produceHash,
        uint256         timestamp
    );

    event BatchStatusUpdated(
        string  indexed batchId,
        Status          newStatus,
        uint256         timestamp
    );

    event BatchDisputed(
        string  indexed batchId,
        address indexed disputedBy,
        string          reason,
        uint256         timestamp
    );

    event FarmerAdded(address indexed farmer);
    event FarmerRemoved(address indexed farmer);
    event BuyerAdded(address indexed buyer);
    event ExporterAdded(address indexed exporter);
    event AuthorizedContractAdded(address indexed contractAddress);

    // ═══════════════════════════════════════════════════════════
    //  MODIFIERS
    //  Modifiers are reusable access control conditions.
    //  They run BEFORE the function body executes.
    //  The underscore _ means "now run the function body".
    // ═══════════════════════════════════════════════════════════

    /// @dev Only the admin (deployer) can call this function
    modifier onlyAdmin() {
        require(msg.sender == admin, "ProduceRegistry: caller is not admin");
        _;
    }

    /// @dev Only admin or an authorized contract can update status
    /// This allows VerificationContract and PaymentEscrow to call updateStatus
    modifier onlyAdminOrAuthorizedContract() {
        require(
            msg.sender == admin || isAuthorizedContract[msg.sender],
            "ProduceRegistry: caller is not authorized to update status"
        );
        _;
    }

    /// @dev Only whitelisted farmers can call this function
    modifier onlyFarmer() {
        require(isFarmer[msg.sender], "ProduceRegistry: caller is not a registered farmer");
        _;
    }

    /// @dev Only whitelisted buyers can call this function
    modifier onlyBuyer() {
        require(isBuyer[msg.sender], "ProduceRegistry: caller is not a registered buyer");
        _;
    }

    /// @dev Only whitelisted exporters can call this function
    modifier onlyExporter() {
        require(isExporter[msg.sender], "ProduceRegistry: caller is not a registered exporter");
        _;
    }

    /// @dev Ensures a batch has been registered before acting on it
    modifier batchMustExist(string memory batchId) {
        require(batchExists[batchId], "ProduceRegistry: batch does not exist");
        _;
    }

    // ═══════════════════════════════════════════════════════════
    //  CONSTRUCTOR
    //  Runs once at deployment. Sets the admin.
    // ═══════════════════════════════════════════════════════════

    constructor() {
        admin = msg.sender;
    }

    // ═══════════════════════════════════════════════════════════
    //  ADMIN FUNCTIONS
    //  Only the admin can register participants.
    //  This prevents Sybil attacks — you cannot self-register
    //  as a buyer to approve your own fraudulent produce.
    // ═══════════════════════════════════════════════════════════

    /**
     * @notice Register a farmer wallet address
     * @param farmer The wallet address to whitelist as a farmer
     */
    function addFarmer(address farmer) external onlyAdmin {
        require(farmer != address(0), "ProduceRegistry: invalid address");
        require(!isFarmer[farmer], "ProduceRegistry: already a farmer");
        isFarmer[farmer] = true;
        emit FarmerAdded(farmer);
    }

    /**
     * @notice Remove a farmer wallet address
     * @param farmer The wallet address to remove
     */
    function removeFarmer(address farmer) external onlyAdmin {
        require(isFarmer[farmer], "ProduceRegistry: not a farmer");
        isFarmer[farmer] = false;
        emit FarmerRemoved(farmer);
    }

    /**
     * @notice Register a buyer wallet address
     * @param buyer The wallet address to whitelist as a buyer
     */
    function addBuyer(address buyer) external onlyAdmin {
        require(buyer != address(0), "ProduceRegistry: invalid address");
        require(!isBuyer[buyer], "ProduceRegistry: already a buyer");
        isBuyer[buyer] = true;
        emit BuyerAdded(buyer);
    }

    /**
     * @notice Register an exporter wallet address
     * @param exporter The wallet address to whitelist as an exporter
     */
    function addExporter(address exporter) external onlyAdmin {
        require(exporter != address(0), "ProduceRegistry: invalid address");
        require(!isExporter[exporter], "ProduceRegistry: already an exporter");
        isExporter[exporter] = true;
        emit ExporterAdded(exporter);
    }

    /**
     * @notice Authorize a contract address to call updateStatus
     * @dev    Called after VerificationContract and PaymentEscrow are deployed.
     *         This allows those contracts to update batch status automatically
     *         when verification is complete or payment is released.
     * @param contractAddress  The contract address to authorize
     */
    function addAuthorizedContract(address contractAddress) external onlyAdmin {
        require(contractAddress != address(0), "ProduceRegistry: invalid address");
        isAuthorizedContract[contractAddress] = true;
        emit AuthorizedContractAdded(contractAddress);
    }

    // ═══════════════════════════════════════════════════════════
    //  CORE FUNCTIONS
    // ═══════════════════════════════════════════════════════════

    /**
     * @notice Register a new produce batch on the blockchain
     *
     * @dev    This is the most important function. It:
     *         1. Validates all inputs
     *         2. Checks the batchId has not been registered before
     *            (prevents double-selling — same batch to two buyers)
     *         3. Computes a keccak256 hash of ALL metadata combined
     *         4. Stores the ProduceBatch struct in the mapping
     *         5. Emits ProduceRegistered event for the audit trail
     *
     *         CRYPTOGRAPHY NOTE:
     *         abi.encodePacked() concatenates all parameters into
     *         a single byte array. keccak256() hashes that array
     *         into a 32-byte digest. This digest is the unique
     *         fingerprint of this exact batch at this exact moment.
     *         Any modification to any field — even changing quantity
     *         by 1 kg — produces a completely different hash.
     *
     * @param batchId         Unique identifier for this batch
     * @param cropType        Type of crop e.g. "Maize"
     * @param gpsCoordinates  GPS location of the farm
     * @param inputsUsed      Fertilizers and pesticides used
     * @param quantity        Quantity in kilograms
     * @param ipfsCID         IPFS Content ID of uploaded crop photos
     */
    function registerProduce(
        string memory batchId,
        string memory cropType,
        string memory gpsCoordinates,
        string memory inputsUsed,
        uint256 quantity,
        string memory ipfsCID
    ) external onlyFarmer {
        // Prevent double-selling — same batch cannot be registered twice
        require(!batchExists[batchId], "ProduceRegistry: batch already registered");

        // Input validation
        require(bytes(batchId).length > 0,       "ProduceRegistry: batch ID cannot be empty");
        require(bytes(cropType).length > 0,       "ProduceRegistry: crop type cannot be empty");
        require(bytes(gpsCoordinates).length > 0, "ProduceRegistry: GPS coordinates cannot be empty");
        require(quantity > 0,                     "ProduceRegistry: quantity must be greater than zero");

        // ── CRYPTOGRAPHIC HASHING ──────────────────────────────
        // Compute the keccak256 hash of all metadata combined.
        // This is the tamper-proof fingerprint of this produce batch.
        // Anyone can later verify the batch by providing the same
        // data and checking if the recomputed hash matches this one.
        bytes32 produceHash = keccak256(
            abi.encodePacked(
                batchId,
                msg.sender,       // farmer's wallet address
                cropType,
                gpsCoordinates,
                inputsUsed,
                quantity,
                ipfsCID,
                block.timestamp   // registration timestamp
            )
        );

        // Store the full produce batch record
        produceBatches[batchId] = ProduceBatch({
            produceHash:    produceHash,
            batchId:        batchId,
            farmer:         msg.sender,
            cropType:       cropType,
            gpsCoordinates: gpsCoordinates,
            inputsUsed:     inputsUsed,
            quantity:       quantity,
            ipfsCID:        ipfsCID,
            timestamp:      block.timestamp,
            status:         Status.Pending
        });

        // Mark batch as registered to prevent future duplicates
        batchExists[batchId] = true;

        // Emit the audit trail event — permanently on the blockchain
        emit ProduceRegistered(
            batchId,
            msg.sender,
            cropType,
            quantity,
            produceHash,
            block.timestamp
        );
    }

    /**
     * @notice Update the status of a produce batch
     * @dev    Callable by admin, VerificationContract, or PaymentEscrow.
     *         Uses onlyAdminOrAuthorizedContract modifier so that
     *         the VerificationContract can automatically update status
     *         to Verified after both approvals, and PaymentEscrow can
     *         update to Paid after releasing funds.
     * @param batchId    The batch to update
     * @param newStatus  The new status as uint8 (0=Pending,1=Verified,2=Paid,3=Disputed)
     */
    function updateStatus(string memory batchId, uint8 newStatus)
        external
        onlyAdminOrAuthorizedContract
        batchMustExist(batchId)
    {
        produceBatches[batchId].status = Status(newStatus);
        emit BatchStatusUpdated(batchId, Status(newStatus), block.timestamp);
    }

    /**
     * @notice Flag a produce batch as disputed
     * @param batchId  The batch to dispute
     * @param reason   A short explanation of the dispute
     */
    function disputeBatch(string memory batchId, string memory reason)
        external
        batchMustExist(batchId)
    {
        require(
            isBuyer[msg.sender] || isExporter[msg.sender] || msg.sender == admin,
            "ProduceRegistry: not authorized to dispute"
        );
        require(bytes(reason).length > 0, "ProduceRegistry: reason cannot be empty");

        produceBatches[batchId].status = Status.Disputed;
        emit BatchDisputed(batchId, msg.sender, reason, block.timestamp);
    }

    // ═══════════════════════════════════════════════════════════
    //  VIEW FUNCTIONS
    //  Marked 'view' — cost ZERO gas when called externally.
    //  They only read from the blockchain, never write to it.
    // ═══════════════════════════════════════════════════════════

    /**
     * @notice Verify whether a produce batch is authentic and untampered
     *
     * @dev    This is the core anti-fraud verification function.
     *         It recomputes the keccak256 hash from the provided data
     *         and compares it against the stored on-chain hash.
     *         If they match — data is authentic.
     *         If they differ — data has been tampered with.
     *
     * @param batchId        The batch ID to verify
     * @param farmer         The claimed farmer address
     * @param cropType       The claimed crop type
     * @param gpsCoordinates The claimed GPS coordinates
     * @param inputsUsed     The claimed inputs
     * @param quantity       The claimed quantity
     * @param ipfsCID        The claimed IPFS CID
     * @param timestamp      The original registration timestamp
     * @return isValid       True if authentic, false if tampered
     */
    function verifyProduce(
        string memory batchId,
        address farmer,
        string memory cropType,
        string memory gpsCoordinates,
        string memory inputsUsed,
        uint256 quantity,
        string memory ipfsCID,
        uint256 timestamp
    ) external view batchMustExist(batchId) returns (bool isValid) {
        bytes32 computedHash = keccak256(
            abi.encodePacked(
                batchId,
                farmer,
                cropType,
                gpsCoordinates,
                inputsUsed,
                quantity,
                ipfsCID,
                timestamp
            )
        );
        return computedHash == produceBatches[batchId].produceHash;
    }

    /**
     * @notice Get the full details of a produce batch
     * @param batchId  The batch to retrieve
     * @return The complete ProduceBatch struct
     */
    function getBatch(string memory batchId)
        external
        view
        batchMustExist(batchId)
        returns (ProduceBatch memory)
    {
        return produceBatches[batchId];
    }

    /**
     * @notice Get the current status of a batch
     * @param batchId  The batch to check
     * @return The current Status enum value
     */
    function getStatus(string memory batchId)
        external
        view
        batchMustExist(batchId)
        returns (Status)
    {
        return produceBatches[batchId].status;
    }

    /**
     * @notice Check whether a batch has been registered
     * @param batchId  The batch ID to check
     * @return True if registered, false if not
     */
    function batchIsRegistered(string memory batchId) external view returns (bool) {
        return batchExists[batchId];
    }

    /**
     * @notice Get the farmer address for a registered batch
     * @param batchId  The batch to look up
     * @return The farmer's wallet address
     */
    function getFarmer(string memory batchId)
        external
        view
        batchMustExist(batchId)
        returns (address)
    {
        return produceBatches[batchId].farmer;
    }
}