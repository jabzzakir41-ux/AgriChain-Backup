// ─────────────────────────────────────────────────────────────
//  contractService.js — Student 2
//  All smart contract interactions live here.
//  This file loads the contract ABIs and addresses, creates
//  contract instances, and exports functions that the routes
//  call to interact with the blockchain.
//
//  READ functions  — use provider (free, no gas)
//  WRITE functions — use signer (costs gas, needs private key)
// ─────────────────────────────────────────────────────────────

require("dotenv").config();
const { ethers } = require("ethers");
const { provider, signer } = require("./walletUtils");
const fs = require("fs");
const path = require("path");

// ── Load deployed addresses ───────────────────────────────────
const addresses = {
  ProduceRegistry:      process.env.PRODUCE_REGISTRY_ADDRESS,
  VerificationContract: process.env.VERIFICATION_CONTRACT_ADDRESS,
  PaymentEscrow:        process.env.PAYMENT_ESCROW_ADDRESS
};

// ── Load ABIs from Hardhat artifacts ─────────────────────────
// Hardhat generates these automatically when you compile.
// They tell ethers.js what functions each contract has.
function loadABI(contractName) {
  const artifactPath = path.join(
    __dirname,
    `../artifacts/contracts/${contractName}.sol/${contractName}.json`
  );
  const artifact = JSON.parse(fs.readFileSync(artifactPath, "utf8"));
  return artifact.abi;
}

const produceRegistryABI      = loadABI("ProduceRegistry");
const verificationContractABI = loadABI("VerificationContract");
const paymentEscrowABI        = loadABI("PaymentEscrow");

// ── Contract instances ────────────────────────────────────────
// Read-only instances use provider (no gas needed)
const produceRegistryRead = new ethers.Contract(
  addresses.ProduceRegistry,
  produceRegistryABI,
  provider
);
const verificationContractRead = new ethers.Contract(
  addresses.VerificationContract,
  verificationContractABI,
  provider
);
const paymentEscrowRead = new ethers.Contract(
  addresses.PaymentEscrow,
  paymentEscrowABI,
  provider
);

// Write instances use signer (gas needed)
const produceRegistryWrite = new ethers.Contract(
  addresses.ProduceRegistry,
  produceRegistryABI,
  signer
);
const verificationContractWrite = new ethers.Contract(
  addresses.VerificationContract,
  verificationContractABI,
  signer
);
const paymentEscrowWrite = new ethers.Contract(
  addresses.PaymentEscrow,
  paymentEscrowABI,
  signer
);

// ═════════════════════════════════════════════════════════════
//  PRODUCE REGISTRY FUNCTIONS
// ═════════════════════════════════════════════════════════════

/**
 * Register a new produce batch on the blockchain
 * Called by: POST /api/produce/register
 */
async function registerProduce(
  batchId, cropType, gpsCoordinates,
  inputsUsed, quantity, ipfsCID
) {
  const tx = await produceRegistryWrite.registerProduce(
    batchId, cropType, gpsCoordinates,
    inputsUsed, quantity, ipfsCID
  );
  const receipt = await tx.wait();
  return {
    success:         true,
    transactionHash: receipt.hash,
    blockNumber:     receipt.blockNumber,
    batchId
  };
}

/**
 * Get full details of a produce batch
 * Called by: GET /api/produce/:batchId
 */
async function getBatch(batchId) {
  const batch = await produceRegistryRead.getBatch(batchId);
  return {
    batchId:        batch.batchId,
    farmer:         batch.farmer,
    cropType:       batch.cropType,
    gpsCoordinates: batch.gpsCoordinates,
    inputsUsed:     batch.inputsUsed,
    quantity:       batch.quantity.toString(),
    ipfsCID:        batch.ipfsCID,
    timestamp:      batch.timestamp.toString(),
    status:         getStatusLabel(Number(batch.status)),
    produceHash:    batch.produceHash
  };
}

/**
 * Verify whether produce data is authentic and untampered
 * Called by: POST /api/produce/verify
 */
async function verifyProduce(
  batchId, farmer, cropType,
  gpsCoordinates, inputsUsed,
  quantity, ipfsCID, timestamp
) {
  const isValid = await produceRegistryRead.verifyProduce(
    batchId, farmer, cropType,
    gpsCoordinates, inputsUsed,
    quantity, ipfsCID, timestamp
  );
  return { batchId, isValid };
}

/**
 * Check whether a batch has been registered
 * Called by: GET /api/produce/exists/:batchId
 */
async function batchIsRegistered(batchId) {
  return await produceRegistryRead.batchIsRegistered(batchId);
}

/**
 * Get the current status of a batch
 * Called by: GET /api/produce/status/:batchId
 */
async function getStatus(batchId) {
  const status = await produceRegistryRead.getStatus(batchId);
  return { batchId, status: getStatusLabel(Number(status)) };
}

/**
 * Dispute a produce batch
 * Called by: POST /api/produce/dispute
 */
async function disputeBatch(batchId, reason) {
  const tx = await produceRegistryWrite.disputeBatch(batchId, reason);
  const receipt = await tx.wait();
  return {
    success:         true,
    transactionHash: receipt.hash,
    batchId,
    reason
  };
}

// ═════════════════════════════════════════════════════════════
//  VERIFICATION CONTRACT FUNCTIONS
// ═════════════════════════════════════════════════════════════

/**
 * Open a verification request for a batch
 * Called by: POST /api/verify/request
 */
async function requestVerification(batchId) {
  const tx = await verificationContractWrite.requestVerification(batchId);
  const receipt = await tx.wait();
  return {
    success:         true,
    transactionHash: receipt.hash,
    batchId
  };
}

/**
 * Buyer approves produce quality
 * Called by: POST /api/verify/approve
 */
async function approveQuality(batchId) {
  const tx = await verificationContractWrite.approveQuality(batchId);
  const receipt = await tx.wait();
  return {
    success:         true,
    transactionHash: receipt.hash,
    batchId
  };
}

/**
 * Exporter confirms export readiness
 * Called by: POST /api/verify/confirm
 */
async function confirmExport(batchId) {
  const tx = await verificationContractWrite.confirmExport(batchId);
  const receipt = await tx.wait();
  return {
    success:         true,
    transactionHash: receipt.hash,
    batchId
  };
}

/**
 * Buyer or exporter rejects a batch
 * Called by: POST /api/verify/reject
 */
async function rejectBatch(batchId, reason) {
  const tx = await verificationContractWrite.rejectBatch(batchId, reason);
  const receipt = await tx.wait();
  return {
    success:         true,
    transactionHash: receipt.hash,
    batchId,
    reason
  };
}

/**
 * Get the full verification record for a batch
 * Called by: GET /api/verify/:batchId
 */
async function getVerificationRecord(batchId) {
  const record = await verificationContractRead.getVerificationRecord(batchId);
  return {
    batchId:            record.batchId,
    buyer:              record.buyer,
    exporter:           record.exporter,
    buyerApproved:      record.buyerApproved,
    exporterConfirmed:  record.exporterConfirmed,
    isFullyVerified:    record.isFullyVerified,
    buyerApprovalTime:  record.buyerApprovalTime.toString(),
    exporterConfirmTime:record.exporterConfirmTime.toString()
  };
}

// ═════════════════════════════════════════════════════════════
//  PAYMENT ESCROW FUNCTIONS
// ═════════════════════════════════════════════════════════════

/**
 * Buyer deposits payment into escrow for a batch
 * Called by: POST /api/payment/deposit
 */
async function depositPayment(batchId, amountInEther) {
  const amountInWei = ethers.parseEther(amountInEther.toString());
  const tx = await paymentEscrowWrite.depositPayment(
    batchId,
    { value: amountInWei }
  );
  const receipt = await tx.wait();
  return {
    success:         true,
    transactionHash: receipt.hash,
    batchId,
    amount:          amountInEther + " ETH"
  };
}

/**
 * Buyer requests a refund for a disputed batch
 * Called by: POST /api/payment/refund
 */
async function refundPayment(batchId) {
  const tx = await paymentEscrowWrite.refundPayment(batchId);
  const receipt = await tx.wait();
  return {
    success:         true,
    transactionHash: receipt.hash,
    batchId
  };
}

/**
 * Get escrow balance and state for a batch
 * Called by: GET /api/payment/:batchId
 */
async function getEscrowDetails(batchId) {
  const hasDeposit = await paymentEscrowRead.hasDeposit(batchId);
  if (!hasDeposit) {
    return { batchId, hasDeposit: false, balance: "0", state: "No deposit" };
  }
  const balance = await paymentEscrowRead.getEscrowBalance(batchId);
  const state   = await paymentEscrowRead.getEscrowState(batchId);
  const deposit = await paymentEscrowRead.getDeposit(batchId);
  return {
    batchId,
    hasDeposit:  true,
    balance:     ethers.formatEther(balance) + " ETH",
    state:       getEscrowStateLabel(Number(state)),
    buyer:       deposit.buyer,
    farmer:      deposit.farmer,
    depositTime: deposit.depositTime.toString()
  };
}

// ═════════════════════════════════════════════════════════════
//  HELPER FUNCTIONS
// ═════════════════════════════════════════════════════════════

// Convert status number to human-readable label
function getStatusLabel(status) {
  const labels = ["Pending", "Verified", "Paid", "Disputed"];
  return labels[status] || "Unknown";
}

// Convert escrow state number to human-readable label
function getEscrowStateLabel(state) {
  const labels = ["Deposited", "Released", "Refunded"];
  return labels[state] || "Unknown";
}

module.exports = {
  registerProduce,
  getBatch,
  verifyProduce,
  batchIsRegistered,
  getStatus,
  disputeBatch,
  requestVerification,
  approveQuality,
  confirmExport,
  rejectBatch,
  getVerificationRecord,
  depositPayment,
  refundPayment,
  getEscrowDetails
};