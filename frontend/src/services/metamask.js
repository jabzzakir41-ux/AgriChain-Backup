// ─────────────────────────────────────────────────────────────
//  metamask.js — MetaMask wallet connection service
//  Handles all MetaMask interactions for the React app.
//  This is what makes the app a real dApp — users sign
//  transactions with their own wallet, not a server key.
// ─────────────────────────────────────────────────────────────

import { ethers } from 'ethers';

// ── Check if MetaMask is installed ────────────────────────────
export const isMetaMaskInstalled = () => {
  return typeof window.ethereum !== 'undefined' && window.ethereum.isMetaMask;
};

// ── Connect to MetaMask ───────────────────────────────────────
export const connectWallet = async () => {
  if (!isMetaMaskInstalled()) {
    throw new Error('MetaMask is not installed. Please install MetaMask from metamask.io');
  }

  // Request account access — MetaMask popup appears
  const accounts = await window.ethereum.request({
    method: 'eth_requestAccounts'
  });

  if (accounts.length === 0) {
    throw new Error('No accounts found. Please unlock MetaMask.');
  }

  return accounts[0]; // Return the connected wallet address
};

// ── Get current connected account ────────────────────────────
export const getCurrentAccount = async () => {
  if (!isMetaMaskInstalled()) return null;

  const accounts = await window.ethereum.request({
    method: 'eth_accounts'
  });

  return accounts.length > 0 ? accounts[0] : null;
};

// ── Get ethers provider from MetaMask ─────────────────────────
export const getProvider = () => {
  if (!isMetaMaskInstalled()) {
    throw new Error('MetaMask is not installed');
  }
  return new ethers.BrowserProvider(window.ethereum);
};

// ── Get signer from MetaMask ──────────────────────────────────
// The signer is the user's wallet — it signs transactions
export const getSigner = async () => {
  const provider = getProvider();
  return await provider.getSigner();
};

// ── Switch to Hardhat local network ──────────────────────────
// Adds the Hardhat network to MetaMask if not already there
export const switchToHardhatNetwork = async () => {
  try {
    await window.ethereum.request({
      method: 'wallet_switchEthereumChain',
      params: [{ chainId: '0x7A69' }] // 31337 in hex — Hardhat chain ID
    });
  } catch (error) {
    // Network not found — add it
    if (error.code === 4902) {
      await window.ethereum.request({
        method: 'wallet_addEthereumChain',
        params: [{
          chainId:         '0x7A69',
          chainName:       'Hardhat Local',
          nativeCurrency:  { name: 'ETH', symbol: 'ETH', decimals: 18 },
          rpcUrls:         ['http://127.0.0.1:8545'],
          blockExplorerUrls: null
        }]
      });
    } else {
      throw error;
    }
  }
};

// ── Get current network chain ID ──────────────────────────────
export const getChainId = async () => {
  const provider = getProvider();
  const network  = await provider.getNetwork();
  return network.chainId.toString();
};

// ── Listen for account changes ────────────────────────────────
export const onAccountChange = (callback) => {
  if (!isMetaMaskInstalled()) return;
  window.ethereum.on('accountsChanged', (accounts) => {
    callback(accounts[0] || null);
  });
};

// ── Listen for network changes ────────────────────────────────
export const onNetworkChange = (callback) => {
  if (!isMetaMaskInstalled()) return;
  window.ethereum.on('chainChanged', callback);
};

// ── Format wallet address for display ────────────────────────
export const formatAddress = (address) => {
  if (!address) return '';
  return `${address.substring(0, 6)}...${address.substring(address.length - 4)}`;
};