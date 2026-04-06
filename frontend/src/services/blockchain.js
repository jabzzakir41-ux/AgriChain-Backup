import { ethers } from 'ethers';
import { getSigner, getProvider } from './metamask';

const ADDRESSES = {
  ProduceRegistry:      process.env.REACT_APP_PRODUCE_REGISTRY_ADDRESS      || '0x5FbDB2315678afecb367f032d93F642f64180aa3',
  VerificationContract: process.env.REACT_APP_VERIFICATION_CONTRACT_ADDRESS || '0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512',
  PaymentEscrow:        process.env.REACT_APP_PAYMENT_ESCROW_ADDRESS        || '0x9fE46736679d2D9a65F0992F2272dE9f3c7fa6e0',
};

const PRODUCE_REGISTRY_ABI = [
  "function registerProduce(string batchId, string cropType, string gpsCoordinates, string inputsUsed, uint256 quantity, string ipfsCID) external",
  "function getBatch(string batchId) external view returns (tuple(bytes32 produceHash, string batchId, address farmer, string cropType, string gpsCoordinates, string inputsUsed, uint256 quantity, string ipfsCID, uint256 timestamp, uint8 status))",
  "function getStatus(string batchId) external view returns (uint8)",
  "function batchIsRegistered(string batchId) external view returns (bool)",
  "function getFarmer(string batchId) external view returns (address)",
  "function isFarmer(address account) external view returns (bool)",
  "function isBuyer(address account) external view returns (bool)",
  "function isExporter(address account) external view returns (bool)",
  "function disputeBatch(string batchId, string reason) external",
  "function addFarmer(address farmer) external",
  "function addBuyer(address buyer) external",
  "function addExporter(address exporter) external",
  "function removeFarmer(address farmer) external",
  "function admin() external view returns (address)",
  "event ProduceRegistered(string indexed batchId, address indexed farmer, string cropType, uint256 quantity, bytes32 produceHash, uint256 timestamp)",
];

const VERIFICATION_ABI = [
  "function requestVerification(string batchId) external",
  "function approveQuality(string batchId) external",
  "function confirmExport(string batchId) external",
  "function rejectBatch(string batchId, string reason) external",
  "function getVerificationRecord(string batchId) external view returns (tuple(string batchId, address buyer, address exporter, bool buyerApproved, bool exporterConfirmed, uint256 buyerApprovalTime, uint256 exporterConfirmTime, bool isFullyVerified))",
  "function isFullyVerified(string batchId) external view returns (bool)",
  "function hasVerificationRequest(string batchId) external view returns (bool)",
  "event BatchFullyVerified(string indexed batchId, address indexed buyer, address indexed exporter, uint256 timestamp)",
];

const PAYMENT_ESCROW_ABI = [
  "function depositPayment(string batchId) external payable",
  "function refundPayment(string batchId) external",
  "function hasDeposit(string batchId) external view returns (bool)",
  "function getEscrowBalance(string batchId) external view returns (uint256)",
  "function getEscrowState(string batchId) external view returns (uint8)",
  "function getDeposit(string batchId) external view returns (tuple(string batchId, address buyer, address farmer, uint256 amount, uint8 state, uint256 depositTime, uint256 releaseTime))",
  "event PaymentReleased(string indexed batchId, address indexed farmer, uint256 amount, uint256 timestamp)",
];

const getReadContract = async (address, abi) => {
  const provider = getProvider();
  return new ethers.Contract(address, abi, provider);
};

const getWriteContract = async (address, abi) => {
  const signer = await getSigner();
  return new ethers.Contract(address, abi, signer);
};

// ─── Shared helper: decode batchId from transaction input ────
const decodeBatchIdFromTx = async (txHash) => {
  try {
    const tx = await window.ethereum.request({
      method: 'eth_getTransactionByHash',
      params: [txHash]
    });
    if (!tx || !tx.input || tx.input.length < 10) return null;
    const inputData = tx.input.slice(10);
    const offset = parseInt(inputData.slice(0, 64), 16) * 2;
    const length = parseInt(inputData.slice(offset, offset + 64), 16) * 2;
    const hex    = inputData.slice(offset + 64, offset + 64 + length);
    let batchId = '';
    for (let i = 0; i < hex.length; i += 2) {
      const code = parseInt(hex.slice(i, i + 2), 16);
      if (code > 0) batchId += String.fromCharCode(code);
    }
    return batchId || null;
  } catch (e) {
    return null;
  }
};

// ═════════════════════════════════════════════════════════════
//  ROLE CHECKING
// ═════════════════════════════════════════════════════════════

export const checkUserRole = async (address) => {
  const contract = await getReadContract(ADDRESSES.ProduceRegistry, PRODUCE_REGISTRY_ABI);
  const [isAdmin, isFarmer, isBuyer, isExporter] = await Promise.all([
    contract.admin().then(admin => admin.toLowerCase() === address.toLowerCase()),
    contract.isFarmer(address),
    contract.isBuyer(address),
    contract.isExporter(address),
  ]);
  if (isAdmin)    return 'Admin';
  if (isFarmer)   return 'Farmer';
  if (isBuyer)    return 'Buyer';
  if (isExporter) return 'Exporter';
  return null;
};

// ═════════════════════════════════════════════════════════════
//  PRODUCE REGISTRY FUNCTIONS
// ═════════════════════════════════════════════════════════════

export const registerProduce = async (batchId, cropType, gpsCoordinates, inputsUsed, quantity, ipfsCID = '') => {
  const contract = await getWriteContract(ADDRESSES.ProduceRegistry, PRODUCE_REGISTRY_ABI);
  const tx = await contract.registerProduce(batchId, cropType, gpsCoordinates, inputsUsed, quantity, ipfsCID);
  const receipt = await tx.wait();
  return { success: true, transactionHash: receipt.hash, blockNumber: receipt.blockNumber };
};

export const getBatch = async (batchId) => {
  const contract = await getReadContract(ADDRESSES.ProduceRegistry, PRODUCE_REGISTRY_ABI);
  const batch = await contract.getBatch(batchId);
  const statusLabels = ['Pending', 'Verified', 'Paid', 'Disputed'];
  return {
    batchId:        batch.batchId,
    farmer:         batch.farmer,
    cropType:       batch.cropType,
    gpsCoordinates: batch.gpsCoordinates,
    inputsUsed:     batch.inputsUsed,
    quantity:       batch.quantity.toString(),
    ipfsCID:        batch.ipfsCID,
    timestamp:      batch.timestamp.toString(),
    status:         statusLabels[Number(batch.status)] || 'Unknown',
    produceHash:    batch.produceHash,
  };
};

export const batchIsRegistered = async (batchId) => {
  const contract = await getReadContract(ADDRESSES.ProduceRegistry, PRODUCE_REGISTRY_ABI);
  return await contract.batchIsRegistered(batchId);
};

export const disputeBatch = async (batchId, reason) => {
  const contract = await getWriteContract(ADDRESSES.ProduceRegistry, PRODUCE_REGISTRY_ABI);
  const tx = await contract.disputeBatch(batchId, reason);
  const receipt = await tx.wait();
  return { success: true, transactionHash: receipt.hash };
};

// ═════════════════════════════════════════════════════════════
//  VERIFICATION FUNCTIONS
// ═════════════════════════════════════════════════════════════

export const requestVerification = async (batchId) => {
  const contract = await getWriteContract(ADDRESSES.VerificationContract, VERIFICATION_ABI);
  const tx = await contract.requestVerification(batchId);
  const receipt = await tx.wait();
  return { success: true, transactionHash: receipt.hash };
};

export const approveQuality = async (batchId) => {
  const contract = await getWriteContract(ADDRESSES.VerificationContract, VERIFICATION_ABI);
  const tx = await contract.approveQuality(batchId);
  const receipt = await tx.wait();
  return { success: true, transactionHash: receipt.hash };
};

export const confirmExport = async (batchId) => {
  const contract = await getWriteContract(ADDRESSES.VerificationContract, VERIFICATION_ABI);
  const tx = await contract.confirmExport(batchId);
  const receipt = await tx.wait();
  return { success: true, transactionHash: receipt.hash };
};

export const rejectBatch = async (batchId, reason) => {
  const contract = await getWriteContract(ADDRESSES.VerificationContract, VERIFICATION_ABI);
  const tx = await contract.rejectBatch(batchId, reason);
  const receipt = await tx.wait();
  return { success: true, transactionHash: receipt.hash };
};

export const getVerificationRecord = async (batchId) => {
  const contract = await getReadContract(ADDRESSES.VerificationContract, VERIFICATION_ABI);
  const record = await contract.getVerificationRecord(batchId);
  return {
    batchId:             record.batchId,
    buyer:               record.buyer,
    exporter:            record.exporter,
    buyerApproved:       record.buyerApproved,
    exporterConfirmed:   record.exporterConfirmed,
    buyerApprovalTime:   record.buyerApprovalTime.toString(),
    exporterConfirmTime: record.exporterConfirmTime.toString(),
    isFullyVerified:     record.isFullyVerified,
  };
};

// ═════════════════════════════════════════════════════════════
//  PAYMENT ESCROW FUNCTIONS
// ═════════════════════════════════════════════════════════════

export const depositPayment = async (batchId, amountInEther) => {
  const contract = await getWriteContract(ADDRESSES.PaymentEscrow, PAYMENT_ESCROW_ABI);
  const amountInWei = ethers.parseEther(amountInEther.toString());
  const tx = await contract.depositPayment(batchId, { value: amountInWei });
  const receipt = await tx.wait();
  return { success: true, transactionHash: receipt.hash };
};

export const refundPayment = async (batchId) => {
  const contract = await getWriteContract(ADDRESSES.PaymentEscrow, PAYMENT_ESCROW_ABI);
  const tx = await contract.refundPayment(batchId);
  const receipt = await tx.wait();
  return { success: true, transactionHash: receipt.hash };
};

export const getEscrowDetails = async (batchId) => {
  const contract = await getReadContract(ADDRESSES.PaymentEscrow, PAYMENT_ESCROW_ABI);
  const hasDeposit = await contract.hasDeposit(batchId);
  if (!hasDeposit) return { batchId, hasDeposit: false, balance: '0', state: 'No deposit' };
  const [balance, state, deposit] = await Promise.all([
    contract.getEscrowBalance(batchId),
    contract.getEscrowState(batchId),
    contract.getDeposit(batchId),
  ]);
  const stateLabels = ['Deposited', 'Released', 'Refunded'];
  return {
    batchId,
    hasDeposit:  true,
    balance:     ethers.formatEther(balance) + ' ETH',
    state:       stateLabels[Number(state)] || 'Unknown',
    buyer:       deposit.buyer,
    farmer:      deposit.farmer,
    depositTime: deposit.depositTime.toString(),
  };
};

// ═════════════════════════════════════════════════════════════
//  ADMIN FUNCTIONS
// ═════════════════════════════════════════════════════════════

export const addFarmer = async (address) => {
  const contract = await getWriteContract(ADDRESSES.ProduceRegistry, PRODUCE_REGISTRY_ABI);
  const tx = await contract.addFarmer(address);
  const receipt = await tx.wait();
  return { success: true, transactionHash: receipt.hash };
};

export const addBuyer = async (address) => {
  const contract = await getWriteContract(ADDRESSES.ProduceRegistry, PRODUCE_REGISTRY_ABI);
  const tx = await contract.addBuyer(address);
  const receipt = await tx.wait();
  return { success: true, transactionHash: receipt.hash };
};

export const addExporter = async (address) => {
  const contract = await getWriteContract(ADDRESSES.ProduceRegistry, PRODUCE_REGISTRY_ABI);
  const tx = await contract.addExporter(address);
  const receipt = await tx.wait();
  return { success: true, transactionHash: receipt.hash };
};

export const removeFarmer = async (address) => {
  const contract = await getWriteContract(ADDRESSES.ProduceRegistry, PRODUCE_REGISTRY_ABI);
  const tx = await contract.removeFarmer(address);
  const receipt = await tx.wait();
  return { success: true, transactionHash: receipt.hash };
};

// ═════════════════════════════════════════════════════════════
//  FARMER BATCH HISTORY
// ═════════════════════════════════════════════════════════════

export const getFarmerBatches = async (farmerAddress) => {
  try {
    const PRODUCE_REGISTERED_TOPIC = '0xbfa0239fd5eab0b029c381e49415e4cc612f38c54fd7c2e444acae485e7f7a52';
    const farmerTopic = '0x000000000000000000000000' + farmerAddress.toLowerCase().slice(2);
    const logs = await window.ethereum.request({
      method: 'eth_getLogs',
      params: [{
        fromBlock: '0x0',
        toBlock: 'latest',
        address: ADDRESSES.ProduceRegistry,
        topics: [PRODUCE_REGISTERED_TOPIC, null, farmerTopic],
      }]
    });
    const batchIds = [];
    for (const log of logs) {
      const batchId = await decodeBatchIdFromTx(log.transactionHash);
      if (batchId) batchIds.push(batchId);
    }
    return [...new Set(batchIds)];
  } catch (e) {
    console.error('getFarmerBatches error:', e);
    return [];
  }
};

// ═════════════════════════════════════════════════════════════
//  BUYER BATCH HISTORY
//  Finds all batches this buyer has interacted with on the
//  VerificationContract (requestVerification, approveQuality,
//  depositPayment)
// ═════════════════════════════════════════════════════════════

export const getBuyerBatches = async (buyerAddress) => {
  try {
    // Get all transactions sent by the buyer to VerificationContract and PaymentEscrow
    const [verifyLogs, escrowLogs] = await Promise.all([
      window.ethereum.request({
        method: 'eth_getLogs',
        params: [{ fromBlock: '0x0', toBlock: 'latest', address: ADDRESSES.VerificationContract }]
      }),
      window.ethereum.request({
        method: 'eth_getLogs',
        params: [{ fromBlock: '0x0', toBlock: 'latest', address: ADDRESSES.PaymentEscrow }]
      }),
    ]);

    const allLogs = [...verifyLogs, ...escrowLogs];
    const txHashes = [...new Set(allLogs.map(l => l.transactionHash))];
    const batchIds = new Set();

    await Promise.all(txHashes.map(async (txHash) => {
      try {
        const tx = await window.ethereum.request({
          method: 'eth_getTransactionByHash',
          params: [txHash]
        });
        if (!tx || tx.from.toLowerCase() !== buyerAddress.toLowerCase()) return;
        const batchId = await decodeBatchIdFromTx(txHash);
        if (batchId) batchIds.add(batchId);
      } catch (e) {}
    }));

    return [...batchIds];
  } catch (e) {
    console.error('getBuyerBatches error:', e);
    return [];
  }
};

// ═════════════════════════════════════════════════════════════
//  EXPORTER BATCH HISTORY
//  Finds all batches this exporter has interacted with on the
//  VerificationContract (confirmExport, rejectBatch)
// ═════════════════════════════════════════════════════════════

export const getExporterBatches = async (exporterAddress) => {
  try {
    const logs = await window.ethereum.request({
      method: 'eth_getLogs',
      params: [{ fromBlock: '0x0', toBlock: 'latest', address: ADDRESSES.VerificationContract }]
    });

    const txHashes = [...new Set(logs.map(l => l.transactionHash))];
    const batchIds = new Set();

    await Promise.all(txHashes.map(async (txHash) => {
      try {
        const tx = await window.ethereum.request({
          method: 'eth_getTransactionByHash',
          params: [txHash]
        });
        if (!tx || tx.from.toLowerCase() !== exporterAddress.toLowerCase()) return;
        const batchId = await decodeBatchIdFromTx(txHash);
        if (batchId) batchIds.add(batchId);
      } catch (e) {}
    }));

    return [...batchIds];
  } catch (e) {
    console.error('getExporterBatches error:', e);
    return [];
  }
};

export const getProduceRegistryContract = () => {
  const provider = getProvider();
  return new ethers.Contract(ADDRESSES.ProduceRegistry, PRODUCE_REGISTRY_ABI, provider);
};