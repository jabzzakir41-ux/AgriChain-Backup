// ─────────────────────────────────────────────────────────────
//  setup.js — registers test participants after deployment
//  Run with: npx hardhat run scripts/setup.js
// ─────────────────────────────────────────────────────────────

const { ethers } = require("hardhat");
const addresses  = require("../deployed-addresses.json");

async function main() {
  const [admin, farmer, buyer, exporter] = await ethers.getSigners();

  console.log("Setting up test participants...");
  console.log("Admin:   ", admin.address);
  console.log("Farmer:  ", farmer.address);
  console.log("Buyer:   ", buyer.address);
  console.log("Exporter:", exporter.address);
  console.log("─────────────────────────────────────────────────");

  // Load ProduceRegistry contract
  const ProduceRegistry = await ethers.getContractAt(
    "ProduceRegistry",
    addresses.ProduceRegistry
  );

  // Register participants
  await ProduceRegistry.addFarmer(farmer.address);
  console.log("Farmer registered:  ", farmer.address);

  await ProduceRegistry.addBuyer(buyer.address);
  console.log("Buyer registered:   ", buyer.address);

  await ProduceRegistry.addExporter(exporter.address);
  console.log("Exporter registered:", exporter.address);

  console.log("─────────────────────────────────────────────────");
  console.log("Setup complete! Use these addresses in the app:");
  console.log("Farmer:  ", farmer.address);
  console.log("Buyer:   ", buyer.address);
  console.log("Exporter:", exporter.address);
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });