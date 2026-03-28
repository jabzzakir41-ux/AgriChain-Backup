// ─────────────────────────────────────────────────────────────
//  AgriChain Test Suite
//  Tests for ProduceRegistry.sol, VerificationContract.sol,
//  and PaymentEscrow.sol
//
//  To run:  npx hardhat test
//
//  What we are testing:
//  1.  Deployment — contracts deploy and wire up correctly
//  2.  Participant management — add farmers, buyers, exporters
//  3.  Produce registration — hash stored, duplicates blocked
//  4.  Access control — unauthorized calls rejected
//  5.  Verification flow — buyer + exporter both must approve
//  6.  Payment escrow — deposit, release, refund
//  7.  Full end-to-end — register → verify → pay
//  8.  Hash integrity — tampered data detected
//  9.  Dispute flow — rejection and refund path
// ─────────────────────────────────────────────────────────────

const { expect }  = require("chai");
const { ethers }  = require("hardhat");

describe("AgriChain Platform", function () {

  // ─── Shared contract instances ───────────────────────────────
  let produceRegistry;
  let verificationContract;
  let paymentEscrow;

  // ─── Shared accounts ─────────────────────────────────────────
  let admin;      // Deploys all contracts, manages participants
  let farmer;     // Registers produce batches
  let buyer;      // Approves quality, deposits payment
  let exporter;   // Confirms export readiness
  let stranger;   // Random address with no role

  // ─── Sample produce batch data ────────────────────────────────
  const BATCH_ID       = "ZMB-MAIZE-2026-001";
  const CROP_TYPE      = "Maize";
  const GPS_COORDS     = "-15.4167, 28.2833";
  const INPUTS_USED    = "CAN Fertilizer, Glyphosate";
  const QUANTITY       = 5000;
  const IPFS_CID       = "QmXoypizjW3WknFiJnKLwHCnL72vedxjQkDDP1mXWo6uco";
  const PAYMENT_AMOUNT = ethers.parseEther("1.0");

  // ─────────────────────────────────────────────────────────────
  //  beforeEach — deploys fresh contracts before every test
  // ─────────────────────────────────────────────────────────────
  beforeEach(async function () {

    [admin, farmer, buyer, exporter, stranger] = await ethers.getSigners();

    // ── Deploy ProduceRegistry (no dependencies) ──
    const ProduceRegistry = await ethers.getContractFactory("ProduceRegistry");
    produceRegistry = await ProduceRegistry.deploy();
    await produceRegistry.waitForDeployment();

    // ── Deploy VerificationContract ──
    const VerificationContract = await ethers.getContractFactory("VerificationContract");
    verificationContract = await VerificationContract.deploy(
      await produceRegistry.getAddress()
    );
    await verificationContract.waitForDeployment();

    // ── Deploy PaymentEscrow ──
    const PaymentEscrow = await ethers.getContractFactory("PaymentEscrow");
    paymentEscrow = await PaymentEscrow.deploy(
      await produceRegistry.getAddress()
    );
    await paymentEscrow.waitForDeployment();

    // ── Wire contracts together ──
    await verificationContract.connect(admin).setPaymentEscrowAddress(
      await paymentEscrow.getAddress()
    );
    await paymentEscrow.connect(admin).setVerificationContractAddress(
      await verificationContract.getAddress()
    );

    // ── Register participants ──
    await produceRegistry.connect(admin).addFarmer(farmer.address);
    await produceRegistry.connect(admin).addBuyer(buyer.address);
    await produceRegistry.connect(admin).addExporter(exporter.address);

    // ── Authorize VerificationContract and PaymentEscrow to update status ──
    await produceRegistry.connect(admin).addAuthorizedContract(
      await verificationContract.getAddress()
    );
    await produceRegistry.connect(admin).addAuthorizedContract(
      await paymentEscrow.getAddress()
    );
  });

  // ═════════════════════════════════════════════════════════════
  //  TEST GROUP 1 — Deployment
  // ═════════════════════════════════════════════════════════════
  describe("Deployment", function () {

    it("Should set admin correctly on all contracts", async function () {
      expect(await produceRegistry.admin()).to.equal(admin.address);
      expect(await verificationContract.admin()).to.equal(admin.address);
      expect(await paymentEscrow.admin()).to.equal(admin.address);
    });

    it("Should wire ProduceRegistry address into VerificationContract", async function () {
      expect(await verificationContract.produceRegistryAddress()).to.equal(
        await produceRegistry.getAddress()
      );
    });

    it("Should wire ProduceRegistry address into PaymentEscrow", async function () {
      expect(await paymentEscrow.produceRegistryAddress()).to.equal(
        await produceRegistry.getAddress()
      );
    });

    it("Should wire PaymentEscrow address into VerificationContract", async function () {
      expect(await verificationContract.paymentEscrowAddress()).to.equal(
        await paymentEscrow.getAddress()
      );
    });

    it("Should wire VerificationContract address into PaymentEscrow", async function () {
      expect(await paymentEscrow.verificationContractAddress()).to.equal(
        await verificationContract.getAddress()
      );
    });

  });

  // ═════════════════════════════════════════════════════════════
  //  TEST GROUP 2 — Participant Management
  // ═════════════════════════════════════════════════════════════
  describe("Participant Management", function () {

    it("Should register farmer, buyer, and exporter correctly", async function () {
      expect(await produceRegistry.isFarmer(farmer.address)).to.equal(true);
      expect(await produceRegistry.isBuyer(buyer.address)).to.equal(true);
      expect(await produceRegistry.isExporter(exporter.address)).to.equal(true);
    });

    it("Should NOT register stranger as any role", async function () {
      expect(await produceRegistry.isFarmer(stranger.address)).to.equal(false);
      expect(await produceRegistry.isBuyer(stranger.address)).to.equal(false);
      expect(await produceRegistry.isExporter(stranger.address)).to.equal(false);
    });

    it("Should allow admin to remove a farmer", async function () {
      await produceRegistry.connect(admin).removeFarmer(farmer.address);
      expect(await produceRegistry.isFarmer(farmer.address)).to.equal(false);
    });

    it("Should REJECT non-admin adding a farmer", async function () {
      await expect(
        produceRegistry.connect(stranger).addFarmer(stranger.address)
      ).to.be.revertedWith("ProduceRegistry: caller is not admin");
    });

    it("Should REJECT adding the same farmer twice", async function () {
      await expect(
        produceRegistry.connect(admin).addFarmer(farmer.address)
      ).to.be.revertedWith("ProduceRegistry: already a farmer");
    });

  });

  // ═════════════════════════════════════════════════════════════
  //  TEST GROUP 3 — Produce Registration
  // ═════════════════════════════════════════════════════════════
  describe("Produce Registration", function () {

    it("Should register a produce batch successfully", async function () {
      await produceRegistry.connect(farmer).registerProduce(
        BATCH_ID, CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID
      );

      const batch = await produceRegistry.getBatch(BATCH_ID);
      expect(batch.batchId).to.equal(BATCH_ID);
      expect(batch.farmer).to.equal(farmer.address);
      expect(batch.cropType).to.equal(CROP_TYPE);
      expect(batch.quantity).to.equal(QUANTITY);
    });

    it("Should set status to Pending after registration", async function () {
      await produceRegistry.connect(farmer).registerProduce(
        BATCH_ID, CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID
      );
      const batch = await produceRegistry.getBatch(BATCH_ID);
      expect(batch.status).to.equal(0);
    });

    it("Should store a non-zero keccak256 hash after registration", async function () {
      await produceRegistry.connect(farmer).registerProduce(
        BATCH_ID, CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID
      );
      const batch = await produceRegistry.getBatch(BATCH_ID);
      expect(batch.produceHash).to.not.equal(
        "0x0000000000000000000000000000000000000000000000000000000000000000"
      );
    });

    it("Should mark batch as registered after registration", async function () {
      await produceRegistry.connect(farmer).registerProduce(
        BATCH_ID, CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID
      );
      expect(await produceRegistry.batchIsRegistered(BATCH_ID)).to.equal(true);
    });

    it("Should emit ProduceRegistered event on registration", async function () {
      await expect(
        produceRegistry.connect(farmer).registerProduce(
          BATCH_ID, CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID
        )
      ).to.emit(produceRegistry, "ProduceRegistered");
    });

    it("Should REJECT duplicate batch registration — prevents double-selling", async function () {
      await produceRegistry.connect(farmer).registerProduce(
        BATCH_ID, CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID
      );
      await expect(
        produceRegistry.connect(farmer).registerProduce(
          BATCH_ID, CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID
        )
      ).to.be.revertedWith("ProduceRegistry: batch already registered");
    });

    it("Should REJECT registration with empty batch ID", async function () {
      await expect(
        produceRegistry.connect(farmer).registerProduce(
          "", CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID
        )
      ).to.be.revertedWith("ProduceRegistry: batch ID cannot be empty");
    });

    it("Should REJECT registration with zero quantity", async function () {
      await expect(
        produceRegistry.connect(farmer).registerProduce(
          BATCH_ID, CROP_TYPE, GPS_COORDS, INPUTS_USED, 0, IPFS_CID
        )
      ).to.be.revertedWith("ProduceRegistry: quantity must be greater than zero");
    });

    it("Should REJECT a non-farmer trying to register produce", async function () {
      await expect(
        produceRegistry.connect(stranger).registerProduce(
          BATCH_ID, CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID
        )
      ).to.be.revertedWith("ProduceRegistry: caller is not a registered farmer");
    });

  });

  // ═════════════════════════════════════════════════════════════
  //  TEST GROUP 4 — Hash Integrity Verification
  // ═════════════════════════════════════════════════════════════
  describe("Hash Integrity Verification", function () {

    let registrationTimestamp;

    beforeEach(async function () {
      const tx = await produceRegistry.connect(farmer).registerProduce(
        BATCH_ID, CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID
      );
      const receipt = await tx.wait();
      const block   = await ethers.provider.getBlock(receipt.blockNumber);
      registrationTimestamp = block.timestamp;
    });

    it("Should return TRUE for valid unmodified produce data", async function () {
      const isValid = await produceRegistry.verifyProduce(
        BATCH_ID, farmer.address, CROP_TYPE,
        GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID,
        registrationTimestamp
      );
      expect(isValid).to.equal(true);
    });

    it("Should return FALSE if crop type was tampered with", async function () {
      const isValid = await produceRegistry.verifyProduce(
        BATCH_ID, farmer.address, "Wheat",
        GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID,
        registrationTimestamp
      );
      expect(isValid).to.equal(false);
    });

    it("Should return FALSE if quantity was tampered with", async function () {
      const isValid = await produceRegistry.verifyProduce(
        BATCH_ID, farmer.address, CROP_TYPE,
        GPS_COORDS, INPUTS_USED, 9999, IPFS_CID,
        registrationTimestamp
      );
      expect(isValid).to.equal(false);
    });

    it("Should return FALSE if GPS coordinates were tampered with", async function () {
      const isValid = await produceRegistry.verifyProduce(
        BATCH_ID, farmer.address, CROP_TYPE,
        "-14.0000, 27.0000",
        INPUTS_USED, QUANTITY, IPFS_CID,
        registrationTimestamp
      );
      expect(isValid).to.equal(false);
    });

    it("Should return FALSE if IPFS CID was tampered with", async function () {
      const isValid = await produceRegistry.verifyProduce(
        BATCH_ID, farmer.address, CROP_TYPE,
        GPS_COORDS, INPUTS_USED, QUANTITY,
        "QmFAKECIDtamperedDocument123",
        registrationTimestamp
      );
      expect(isValid).to.equal(false);
    });

    it("Should return FALSE if farmer address was tampered with", async function () {
      const isValid = await produceRegistry.verifyProduce(
        BATCH_ID, stranger.address,
        CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID,
        registrationTimestamp
      );
      expect(isValid).to.equal(false);
    });

  });

  // ═════════════════════════════════════════════════════════════
  //  TEST GROUP 5 — Verification Flow
  // ═════════════════════════════════════════════════════════════
  describe("Verification Flow", function () {

    beforeEach(async function () {
      await produceRegistry.connect(farmer).registerProduce(
        BATCH_ID, CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID
      );
      await verificationContract.connect(farmer).requestVerification(BATCH_ID);
    });

    it("Should open a verification request successfully", async function () {
      expect(
        await verificationContract.hasVerificationRequest(BATCH_ID)
      ).to.equal(true);
    });

    it("Should record buyer quality approval", async function () {
      await verificationContract.connect(buyer).approveQuality(BATCH_ID);
      expect(await verificationContract.isBuyerApproved(BATCH_ID)).to.equal(true);
    });

    it("Should record exporter confirmation", async function () {
      await verificationContract.connect(exporter).confirmExport(BATCH_ID);
      expect(await verificationContract.isExporterConfirmed(BATCH_ID)).to.equal(true);
    });

    it("Should mark batch as fully verified after both approvals", async function () {
      await verificationContract.connect(buyer).approveQuality(BATCH_ID);
      await verificationContract.connect(exporter).confirmExport(BATCH_ID);
      expect(await verificationContract.isFullyVerified(BATCH_ID)).to.equal(true);
    });

    it("Should update ProduceRegistry status to Verified after both approvals", async function () {
      await verificationContract.connect(buyer).approveQuality(BATCH_ID);
      await verificationContract.connect(exporter).confirmExport(BATCH_ID);
      expect(await produceRegistry.getStatus(BATCH_ID)).to.equal(1);
    });

    it("Should emit BatchFullyVerified event when both approve", async function () {
      await verificationContract.connect(buyer).approveQuality(BATCH_ID);
      await expect(
        verificationContract.connect(exporter).confirmExport(BATCH_ID)
      ).to.emit(verificationContract, "BatchFullyVerified");
    });

    it("Should REJECT buyer approving the same batch twice", async function () {
      await verificationContract.connect(buyer).approveQuality(BATCH_ID);
      await expect(
        verificationContract.connect(buyer).approveQuality(BATCH_ID)
      ).to.be.revertedWith("VerificationContract: buyer already approved this batch");
    });

    it("Should REJECT exporter confirming the same batch twice", async function () {
      await verificationContract.connect(exporter).confirmExport(BATCH_ID);
      await expect(
        verificationContract.connect(exporter).confirmExport(BATCH_ID)
      ).to.be.revertedWith("VerificationContract: exporter already confirmed this batch");
    });

    it("Should REJECT non-buyer trying to approve quality", async function () {
      await expect(
        verificationContract.connect(stranger).approveQuality(BATCH_ID)
      ).to.be.revertedWith("VerificationContract: caller is not an authorized buyer");
    });

    it("Should REJECT non-exporter trying to confirm export", async function () {
      await expect(
        verificationContract.connect(stranger).confirmExport(BATCH_ID)
      ).to.be.revertedWith("VerificationContract: caller is not an authorized exporter");
    });

    it("Should NOT be fully verified after only buyer approval", async function () {
      await verificationContract.connect(buyer).approveQuality(BATCH_ID);
      expect(await verificationContract.isFullyVerified(BATCH_ID)).to.equal(false);
    });

    it("Should NOT be fully verified after only exporter confirmation", async function () {
      await verificationContract.connect(exporter).confirmExport(BATCH_ID);
      expect(await verificationContract.isFullyVerified(BATCH_ID)).to.equal(false);
    });

  });

  // ═════════════════════════════════════════════════════════════
  //  TEST GROUP 6 — Payment Escrow
  // ═════════════════════════════════════════════════════════════
  describe("Payment Escrow", function () {

    beforeEach(async function () {
      await produceRegistry.connect(farmer).registerProduce(
        BATCH_ID, CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID
      );
    });

    it("Should accept a payment deposit from a buyer", async function () {
      await paymentEscrow.connect(buyer).depositPayment(
        BATCH_ID, { value: PAYMENT_AMOUNT }
      );
      expect(await paymentEscrow.hasDeposit(BATCH_ID)).to.equal(true);
    });

    it("Should lock the correct amount in escrow", async function () {
      await paymentEscrow.connect(buyer).depositPayment(
        BATCH_ID, { value: PAYMENT_AMOUNT }
      );
      const balance = await paymentEscrow.getEscrowBalance(BATCH_ID);
      expect(balance).to.equal(PAYMENT_AMOUNT);
    });

    it("Should store the correct farmer address in the deposit", async function () {
      await paymentEscrow.connect(buyer).depositPayment(
        BATCH_ID, { value: PAYMENT_AMOUNT }
      );
      const depositFarmer = await paymentEscrow.getDepositFarmer(BATCH_ID);
      expect(depositFarmer).to.equal(farmer.address);
    });

    it("Should emit PaymentDeposited event on deposit", async function () {
      await expect(
        paymentEscrow.connect(buyer).depositPayment(
          BATCH_ID, { value: PAYMENT_AMOUNT }
        )
      ).to.emit(paymentEscrow, "PaymentDeposited");
    });

    it("Should REJECT deposit of zero ETH", async function () {
      await expect(
        paymentEscrow.connect(buyer).depositPayment(BATCH_ID, { value: 0 })
      ).to.be.revertedWith("PaymentEscrow: deposit amount must be greater than zero");
    });

    it("Should REJECT duplicate deposit for the same batch", async function () {
      await paymentEscrow.connect(buyer).depositPayment(
        BATCH_ID, { value: PAYMENT_AMOUNT }
      );
      await expect(
        paymentEscrow.connect(buyer).depositPayment(
          BATCH_ID, { value: PAYMENT_AMOUNT }
        )
      ).to.be.revertedWith("PaymentEscrow: deposit already exists for this batch");
    });

    it("Should REJECT non-buyer trying to deposit", async function () {
      await expect(
        paymentEscrow.connect(stranger).depositPayment(
          BATCH_ID, { value: PAYMENT_AMOUNT }
        )
      ).to.be.revertedWith("PaymentEscrow: caller is not a registered buyer");
    });

    it("Should REJECT manual payment release — only VerificationContract can release", async function () {
      await paymentEscrow.connect(buyer).depositPayment(
        BATCH_ID, { value: PAYMENT_AMOUNT }
      );
      await expect(
        paymentEscrow.connect(admin).releasePayment(BATCH_ID)
      ).to.be.revertedWith("PaymentEscrow: caller is not the VerificationContract");
    });

    it("Should allow buyer to get a refund on an active deposit", async function () {
      await paymentEscrow.connect(buyer).depositPayment(
        BATCH_ID, { value: PAYMENT_AMOUNT }
      );
      await paymentEscrow.connect(buyer).refundPayment(BATCH_ID);
      expect(await paymentEscrow.getEscrowState(BATCH_ID)).to.equal(2);
    });

    it("Should emit PaymentRefunded event on refund", async function () {
      await paymentEscrow.connect(buyer).depositPayment(
        BATCH_ID, { value: PAYMENT_AMOUNT }
      );
      await expect(
        paymentEscrow.connect(buyer).refundPayment(BATCH_ID)
      ).to.emit(paymentEscrow, "PaymentRefunded");
    });

  });

  // ═════════════════════════════════════════════════════════════
  //  TEST GROUP 7 — Full End-to-End Flow
  // ═════════════════════════════════════════════════════════════
  describe("Full End-to-End Flow", function () {

    it("Should complete the full supply chain cycle successfully", async function () {
      // Step 1 — Farmer registers produce batch
      await produceRegistry.connect(farmer).registerProduce(
        BATCH_ID, CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID
      );
      expect(await produceRegistry.batchIsRegistered(BATCH_ID)).to.equal(true);

      // Step 2 — Buyer deposits payment into escrow
      await paymentEscrow.connect(buyer).depositPayment(
        BATCH_ID, { value: PAYMENT_AMOUNT }
      );
      expect(await paymentEscrow.hasDeposit(BATCH_ID)).to.equal(true);
      expect(await paymentEscrow.getEscrowBalance(BATCH_ID)).to.equal(PAYMENT_AMOUNT);

      // Step 3 — Open verification request
      await verificationContract.connect(farmer).requestVerification(BATCH_ID);

      // Step 4 — Record farmer balance before payment release
      const farmerBalanceBefore = await ethers.provider.getBalance(farmer.address);

      // Step 5 — Buyer approves quality
      await verificationContract.connect(buyer).approveQuality(BATCH_ID);
      expect(await verificationContract.isBuyerApproved(BATCH_ID)).to.equal(true);

      // Step 6 — Exporter confirms — triggers automatic payment release
      await verificationContract.connect(exporter).confirmExport(BATCH_ID);

      // Step 7 — Batch is fully verified
      expect(await verificationContract.isFullyVerified(BATCH_ID)).to.equal(true);

      // Step 8 — Status is now Paid (2)
      expect(await produceRegistry.getStatus(BATCH_ID)).to.equal(2);

      // Step 9 — Escrow balance is now zero
      expect(await paymentEscrow.getEscrowBalance(BATCH_ID)).to.equal(0);

      // Step 10 — Farmer received the payment
      const farmerBalanceAfter = await ethers.provider.getBalance(farmer.address);
      expect(farmerBalanceAfter).to.be.greaterThan(farmerBalanceBefore);
    });

    it("Should handle the dispute and refund path correctly", async function () {
      await produceRegistry.connect(farmer).registerProduce(
        BATCH_ID, CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID
      );
      await paymentEscrow.connect(buyer).depositPayment(
        BATCH_ID, { value: PAYMENT_AMOUNT }
      );
      await verificationContract.connect(farmer).requestVerification(BATCH_ID);

      // Exporter rejects the batch
      await verificationContract.connect(exporter).rejectBatch(
        BATCH_ID, "Moisture content too high for export standards"
      );

      // Status should be Disputed (3)
      expect(await produceRegistry.getStatus(BATCH_ID)).to.equal(3);

      // Buyer requests refund
      await paymentEscrow.connect(buyer).refundPayment(BATCH_ID);

      // Escrow state should be Refunded (2)
      expect(await paymentEscrow.getEscrowState(BATCH_ID)).to.equal(2);
    });

  });

  // ═════════════════════════════════════════════════════════════
  //  TEST GROUP 8 — Dispute Flow
  // ═════════════════════════════════════════════════════════════
  describe("Dispute Flow", function () {

    beforeEach(async function () {
      await produceRegistry.connect(farmer).registerProduce(
        BATCH_ID, CROP_TYPE, GPS_COORDS, INPUTS_USED, QUANTITY, IPFS_CID
      );
    });

    it("Should allow buyer to dispute a batch", async function () {
      await produceRegistry.connect(buyer).disputeBatch(
        BATCH_ID, "Counterfeit inputs detected"
      );
      expect(await produceRegistry.getStatus(BATCH_ID)).to.equal(3);
    });

    it("Should emit BatchDisputed event on dispute", async function () {
      await expect(
        produceRegistry.connect(buyer).disputeBatch(
          BATCH_ID, "Counterfeit inputs detected"
        )
      ).to.emit(produceRegistry, "BatchDisputed");
    });

    it("Should REJECT dispute with empty reason", async function () {
      await expect(
        produceRegistry.connect(buyer).disputeBatch(BATCH_ID, "")
      ).to.be.revertedWith("ProduceRegistry: reason cannot be empty");
    });

    it("Should REJECT dispute from an unauthorized address", async function () {
      await expect(
        produceRegistry.connect(stranger).disputeBatch(
          BATCH_ID, "Trying to cause trouble"
        )
      ).to.be.revertedWith("ProduceRegistry: not authorized to dispute");
    });

  });

});