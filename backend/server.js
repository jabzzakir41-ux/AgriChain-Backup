// ─────────────────────────────────────────────────────────────
//  server.js — Student 2
//  Main Express server entry point.
//  This is what starts the backend API.
//  Run it with: node server.js
//  The server listens on port 3000 by default.
//
//  Available endpoints:
//  POST   /api/produce/register
//  GET    /api/produce/:batchId
//  POST   /api/produce/verify
//  GET    /api/produce/exists/:batchId
//  GET    /api/produce/status/:batchId
//  POST   /api/produce/dispute
//  POST   /api/verify/request
//  POST   /api/verify/approve
//  POST   /api/verify/confirm
//  POST   /api/verify/reject
//  GET    /api/verify/:batchId
//  POST   /api/payment/deposit
//  POST   /api/payment/refund
//  GET    /api/payment/:batchId
// ─────────────────────────────────────────────────────────────

require("dotenv").config();
const express = require("express");
const cors    = require("cors");

// ── Import route files ────────────────────────────────────────
const produceRoutes      = require("./routes/produce");
const verificationRoutes = require("./routes/verification");
const paymentRoutes      = require("./routes/payment");

// ── Create Express app ────────────────────────────────────────
const app  = express();
const PORT = process.env.PORT || 3000;

// ── Middleware ────────────────────────────────────────────────
// cors() allows Flutter to call this API from a different origin
// express.json() parses incoming JSON request bodies
app.use(cors());
app.use(express.json());

// ── Health check endpoint ─────────────────────────────────────
// Flutter can call GET /health to confirm the server is running
app.get("/health", (req, res) => {
  res.status(200).json({
    status:  "running",
    message: "AgriChain backend is online",
    port:    PORT,
    time:    new Date().toISOString()
  });
});

// ── Mount routes ──────────────────────────────────────────────
app.use("/api/produce",      produceRoutes);
app.use("/api/verify",       verificationRoutes);
app.use("/api/payment",      paymentRoutes);

// ── 404 handler ───────────────────────────────────────────────
app.use((req, res) => {
  res.status(404).json({
    success: false,
    error:   `Route not found: ${req.method} ${req.url}`
  });
});

// ── Global error handler ──────────────────────────────────────
app.use((err, req, res, next) => {
  console.error("Unhandled error:", err.message);
  res.status(500).json({
    success: false,
    error:   err.message
  });
});

// ── Start server ──────────────────────────────────────────────
app.listen(PORT, () => {
  console.log("─────────────────────────────────────────────────");
  console.log(`AgriChain Backend running on port ${PORT}`);
  console.log(`Health check: http://localhost:${PORT}/health`);
  console.log("─────────────────────────────────────────────────");
  console.log("Available endpoints:");
  console.log(`  POST http://localhost:${PORT}/api/produce/register`);
  console.log(`  GET  http://localhost:${PORT}/api/produce/:batchId`);
  console.log(`  POST http://localhost:${PORT}/api/produce/verify`);
  console.log(`  POST http://localhost:${PORT}/api/verify/request`);
  console.log(`  POST http://localhost:${PORT}/api/verify/approve`);
  console.log(`  POST http://localhost:${PORT}/api/verify/confirm`);
  console.log(`  POST http://localhost:${PORT}/api/verify/reject`);
  console.log(`  POST http://localhost:${PORT}/api/payment/deposit`);
  console.log(`  POST http://localhost:${PORT}/api/payment/refund`);
  console.log(`  GET  http://localhost:${PORT}/api/payment/:batchId`);
  console.log("─────────────────────────────────────────────────");
});

module.exports = app;