// ─────────────────────────────────────────────────────────────
//  api.js — React Frontend
//  All API calls to the Express backend.
//  Same backend that Flutter uses — just called from React.
// ─────────────────────────────────────────────────────────────

import axios from 'axios';

const BASE_URL = 'http://localhost:3000';

const api = axios.create({
  baseURL: BASE_URL,
  headers: { 'Content-Type': 'application/json' }
});

// ── Health ────────────────────────────────────────────────────
export const checkHealth = () => api.get('/health');

// ── Produce ───────────────────────────────────────────────────
export const registerProduce = (data) =>
  api.post('/api/produce/register', data);

export const getBatch = (batchId) =>
  api.get(`/api/produce/${batchId}`);

export const verifyProduce = (data) =>
  api.post('/api/produce/verify', data);

export const getStatus = (batchId) =>
  api.get(`/api/produce/status/${batchId}`);

export const disputeBatch = (data) =>
  api.post('/api/produce/dispute', data);

// ── Verification ──────────────────────────────────────────────
export const requestVerification = (batchId) =>
  api.post('/api/verify/request', { batchId });

export const approveQuality = (batchId) =>
  api.post('/api/verify/approve', { batchId });

export const confirmExport = (batchId) =>
  api.post('/api/verify/confirm', { batchId });

export const rejectBatch = (data) =>
  api.post('/api/verify/reject', data);

export const getVerificationRecord = (batchId) =>
  api.get(`/api/verify/${batchId}`);

// ── Payment ───────────────────────────────────────────────────
export const depositPayment = (data) =>
  api.post('/api/payment/deposit', data);

export const refundPayment = (batchId) =>
  api.post('/api/payment/refund', { batchId });

export const getEscrowDetails = (batchId) =>
  api.get(`/api/payment/${batchId}`);