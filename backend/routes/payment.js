// ─────────────────────────────────────────────────────────────
//  routes/payment.js — Student 2
//  API routes for the payment escrow system.
//  Buyer deposits payment, payment is automatically released
//  after full verification, or refunded on dispute.
// ─────────────────────────────────────────────────────────────

const express = require("express");
const router  = express.Router();
const {
  depositPayment,
  refundPayment,
  getEscrowDetails
} = require("../contractService");

// ── POST /api/payment/deposit ─────────────────────────────────
// Buyer deposits payment into escrow for a produce batch
// Body: { batchId, amountInEther }
router.post("/deposit", async (req, res) => {
  try {
    const { batchId, amountInEther } = req.body;

    if (!batchId || !amountInEther) {
      return res.status(400).json({
        success: false,
        error: "Missing required fields: batchId, amountInEther"
      });
    }

    if (amountInEther <= 0) {
      return res.status(400).json({
        success: false,
        error: "Amount must be greater than zero"
      });
    }

    const result = await depositPayment(batchId, amountInEther);
    res.status(201).json(result);
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// ── POST /api/payment/refund ──────────────────────────────────
// Buyer requests a refund for a disputed or cancelled batch
// Body: { batchId }
router.post("/refund", async (req, res) => {
  try {
    const { batchId } = req.body;

    if (!batchId) {
      return res.status(400).json({
        success: false,
        error: "Missing required field: batchId"
      });
    }

    const result = await refundPayment(batchId);
    res.status(200).json(result);
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

// ── GET /api/payment/:batchId ─────────────────────────────────
// Get escrow balance and state for a specific batch
router.get("/:batchId", async (req, res) => {
  try {
    const { batchId } = req.params;
    const details = await getEscrowDetails(batchId);
    res.status(200).json(details);
  } catch (error) {
    res.status(500).json({
      success: false,
      error: error.message
    });
  }
});

module.exports = router;