// ─────────────────────────────────────────────────────────────
//  routes/produce.js — Student 2
//  API routes for produce registration and verification.
//  These are the endpoints that Flutter calls for anything
//  related to registering and checking produce batches.
// ─────────────────────────────────────────────────────────────

const express = require("express");
const router  = express.Router();
const {
  registerProduce,
  getBatch,
  verifyProduce,
  batchIsRegistered,
  getStatus,
  disputeBatch
} = require("../contractService");

// ── POST /api/produce/register ────────────────────────────────
// Farmer registers a new produce batch on the blockchain
// Body: { batchId, cropType, gpsCoordinates, inputsUsed, quantity, ipfsCID }
router.post("/register", async (req, res) => {
  try {
    const {
      batchId, cropType, gpsCoordinates,
      inputsUsed, quantity, ipfsCID
    } = req.body;

    // Validate required fields
    if (!batchId || !cropType || !gpsCoordinates || !quantity) {
      return res.status(400).json({
        success: false,
        error: "Missing required fields: batchId, cropType, gpsCoordinates, quantity"
      });
    }

    const result = await registerProduce(
      batchId, cropType, gpsCoordinates,
      inputsUsed || "", quantity, ipfsCID || ""
    );

    res.status(201).json(result);
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// ── GET /api/produce/:batchId ─────────────────────────────────
// Get full details of a registered produce batch
router.get("/:batchId", async (req, res) => {
  try {
    const { batchId } = req.params;
    const batch = await getBatch(batchId);
    res.status(200).json(batch);
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// ── POST /api/produce/verify ──────────────────────────────────
// Verify whether produce data matches the on-chain hash
// Body: { batchId, farmer, cropType, gpsCoordinates, inputsUsed, quantity, ipfsCID, timestamp }
router.post("/verify", async (req, res) => {
  try {
    const {
      batchId, farmer, cropType,
      gpsCoordinates, inputsUsed,
      quantity, ipfsCID, timestamp
    } = req.body;

    const result = await verifyProduce(
      batchId, farmer, cropType,
      gpsCoordinates, inputsUsed,
      quantity, ipfsCID, timestamp
    );

    res.status(200).json(result);
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// ── GET /api/produce/exists/:batchId ─────────────────────────
// Check whether a batch has been registered
router.get("/exists/:batchId", async (req, res) => {
  try {
    const { batchId } = req.params;
    const exists = await batchIsRegistered(batchId);
    res.status(200).json({ batchId, exists });
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// ── GET /api/produce/status/:batchId ─────────────────────────
// Get the current status of a batch
router.get("/status/:batchId", async (req, res) => {
  try {
    const { batchId } = req.params;
    const result = await getStatus(batchId);
    res.status(200).json(result);
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// ── POST /api/produce/dispute ─────────────────────────────────
// Dispute a produce batch
// Body: { batchId, reason }
router.post("/dispute", async (req, res) => {
  try {
    const { batchId, reason } = req.body;

    if (!batchId || !reason) {
      return res.status(400).json({
        success: false,
        error: "Missing required fields: batchId, reason"
      });
    }

    const result = await disputeBatch(batchId, reason);
    res.status(200).json(result);
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

module.exports = router;