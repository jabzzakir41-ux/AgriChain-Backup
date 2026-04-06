// ─────────────────────────────────────────────────────────────
//  routes/verification.js — Student 2
//  API routes for the two-stage verification workflow.
//  Buyer approves quality, exporter confirms export readiness.
//  When both approve, payment is automatically released.
// ─────────────────────────────────────────────────────────────

const express = require("express");
const router  = express.Router();
const {
  requestVerification,
  approveQuality,
  confirmExport,
  rejectBatch,
  getVerificationRecord
} = require("../contractService");

// ── POST /api/verify/request ──────────────────────────────────
// Open a verification request for a registered batch
// Body: { batchId }
router.post("/request", async (req, res) => {
  try {
    const { batchId } = req.body;

    if (!batchId) {
      return res.status(400).json({
        success: false,
        error: "Missing required field: batchId"
      });
    }

    const result = await requestVerification(batchId);
    res.status(201).json(result);
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// ── POST /api/verify/approve ──────────────────────────────────
// Buyer approves the quality of a produce batch
// Body: { batchId }
router.post("/approve", async (req, res) => {
  try {
    const { batchId } = req.body;

    if (!batchId) {
      return res.status(400).json({
        success: false,
        error: "Missing required field: batchId"
      });
    }

    const result = await approveQuality(batchId);
    res.status(200).json(result);
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// ── POST /api/verify/confirm ──────────────────────────────────
// Exporter confirms that the batch is ready for export
// Body: { batchId }
router.post("/confirm", async (req, res) => {
  try {
    const { batchId } = req.body;

    if (!batchId) {
      return res.status(400).json({
        success: false,
        error: "Missing required field: batchId"
      });
    }

    const result = await confirmExport(batchId);
    res.status(200).json(result);
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// ── POST /api/verify/reject ───────────────────────────────────
// Buyer or exporter rejects a batch with a reason
// Body: { batchId, reason }
router.post("/reject", async (req, res) => {
  try {
    const { batchId, reason } = req.body;

    if (!batchId || !reason) {
      return res.status(400).json({
        success: false,
        error: "Missing required fields: batchId, reason"
      });
    }

    const result = await rejectBatch(batchId, reason);
    res.status(200).json(result);
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// ── GET /api/verify/:batchId ──────────────────────────────────
// Get the full verification record for a batch
router.get("/:batchId", async (req, res) => {
  try {
    const { batchId } = req.params;
    const record = await getVerificationRecord(batchId);
    res.status(200).json(record);
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

module.exports = router;