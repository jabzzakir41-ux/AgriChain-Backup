// ─────────────────────────────────────────────────────────────
//  walletUtils.js — Student 2
//  Sets up the ethers.js provider and signer.
//  The provider reads from the blockchain (free, no gas).
//  The signer writes to the blockchain (costs gas, needs key).
//  All contract interactions in contractService.js use these.
// ─────────────────────────────────────────────────────────────

require("dotenv").config();
const { ethers } = require("ethers");

// ── Provider ──────────────────────────────────────────────────
// Connects to the local Hardhat network running on port 8545.
// For Sepolia, change the URL to your Alchemy/Infura endpoint.
const provider = new ethers.JsonRpcProvider(
  process.env.HARDHAT_NETWORK_URL || "http://127.0.0.1:8545"
);

// ── Signer ────────────────────────────────────────────────────
// The signer uses a private key to sign and send transactions.
// This is the deployer account from Hardhat's test accounts.
// NEVER use a real private key here in production.
const signer = new ethers.Wallet(process.env.PRIVATE_KEY, provider);

// ── Helper — get wallet address ───────────────────────────────
async function getWalletAddress() {
  return signer.address;
}

// ── Helper — get ETH balance for any address ─────────────────
async function getBalance(address) {
  const balance = await provider.getBalance(address);
  return ethers.formatEther(balance);
}

// ── Helper — get current block number ────────────────────────
async function getBlockNumber() {
  return await provider.getBlockNumber();
}

module.exports = {
  provider,
  signer,
  getWalletAddress,
  getBalance,
  getBlockNumber
};