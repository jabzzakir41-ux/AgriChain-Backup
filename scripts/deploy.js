// ─────────────────────────────────────────────────────────────
//  AgriChain Deployment Script — Student 3
//  Deploys all three contracts in the correct order:
//  1. ProduceRegistry     (no dependencies)
//  2. VerificationContract (needs ProduceRegistry address)
//  3. PaymentEscrow        (needs ProduceRegistry address)
//  Then wires them together and saves addresses to
//  deployed-addresses.json for Student 2 to use.
//
//  Run locally:  npx hardhat run scripts/deploy.js
//  Run Sepolia:  npx hardhat run scripts/deploy.js --network sepolia
// ─────────────────────────────────────────────────────────────

const { ethers } = require("hardhat");
const fs         = require("fs");

async function main() {

  // Get the deployer account
  const [deployer] = await ethers.getSigners();
  console.log("Deploying contracts with account:", deployer.address);
  console.log("─────────────────────────────────────────────────");

  // ── STEP 1: Deploy ProduceRegistry ──────────────────────────
  // No constructor arguments needed — just deploy it first
  console.log("Deploying ProduceRegistry...");
  const ProduceRegistry = await ethers.getContractFactory("ProduceRegistry");
  const produceRegistry = await ProduceRegistry.deploy();
  await produceRegistry.waitForDeployment();
  const produceRegistryAddress = await produceRegistry.getAddress();
  console.log("ProduceRegistry deployed to:", produceRegistryAddress);

  // ── STEP 2: Deploy VerificationContract ─────────────────────
  // Needs ProduceRegistry address as constructor argument
  console.log("\nDeploying VerificationContract...");
  const VerificationContract = await ethers.getContractFactory("VerificationContract");
  const verificationContract = await VerificationContract.deploy(produceRegistryAddress);
  await verificationContract.waitForDeployment();
  const verificationContractAddress = await verificationContract.getAddress();
  console.log("VerificationContract deployed to:", verificationContractAddress);

  // ── STEP 3: Deploy PaymentEscrow ────────────────────────────
  // Needs ProduceRegistry address as constructor argument
  console.log("\nDeploying PaymentEscrow...");
  const PaymentEscrow = await ethers.getContractFactory("PaymentEscrow");
  const paymentEscrow = await PaymentEscrow.deploy(produceRegistryAddress);
  await paymentEscrow.waitForDeployment();
  const paymentEscrowAddress = await paymentEscrow.getAddress();
  console.log("PaymentEscrow deployed to:", paymentEscrowAddress);

  // ── STEP 4: Wire contracts together ─────────────────────────
  // Tell VerificationContract where PaymentEscrow lives
  console.log("\nWiring contracts together...");
  await verificationContract.setPaymentEscrowAddress(paymentEscrowAddress);
  console.log("VerificationContract wired to PaymentEscrow");

  // Tell PaymentEscrow where VerificationContract lives
  await paymentEscrow.setVerificationContractAddress(verificationContractAddress);
  console.log("PaymentEscrow wired to VerificationContract");

  // Tell ProduceRegistry to trust VerificationContract and PaymentEscrow
  await produceRegistry.addAuthorizedContract(verificationContractAddress);
  console.log("VerificationContract authorized in ProduceRegistry");

  await produceRegistry.addAuthorizedContract(paymentEscrowAddress);
  console.log("PaymentEscrow authorized in ProduceRegistry");

  // ── STEP 5: Save addresses to deployed-addresses.json ───────
  // Student 2 needs these addresses to connect the backend to
  // the correct deployed contracts
  const addresses = {
    network:                  "hardhat-local",
    deployedAt:               new Date().toISOString(),
    deployer:                 deployer.address,
    ProduceRegistry:          produceRegistryAddress,
    VerificationContract:     verificationContractAddress,
    PaymentEscrow:            paymentEscrowAddress
  };

  fs.writeFileSync(
    "deployed-addresses.json",
    JSON.stringify(addresses, null, 2)
  );

  console.log("\n─────────────────────────────────────────────────");
  console.log("All contracts deployed and wired successfully!");
  console.log("Addresses saved to deployed-addresses.json");
  console.log("─────────────────────────────────────────────────");
  console.log("\nContract Addresses:");
  console.log("  ProduceRegistry:      ", produceRegistryAddress);
  console.log("  VerificationContract: ", verificationContractAddress);
  console.log("  PaymentEscrow:        ", paymentEscrowAddress);
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });