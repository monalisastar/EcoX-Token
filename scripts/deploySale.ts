import { ethers } from "hardhat";

async function main() {
  console.log("🚀 Deploying EcoXPublicSaleV2...");

  // REPLACE ALL OF THESE WITH REAL ADDRESSES
  const usdt = "REPLACE_WITH_TESTNET_USDT";
  const usdc = "REPLACE_WITH_TESTNET_USDC";
  const ecox = "REPLACE_WITH_TOKEN_ADDRESS";
  const vesting = "REPLACE_WITH_VESTING_ADDRESS";

  const softCap = 50000;  // example, no refunds anyway
  const hardCap = 100000; // example

  const opsTreasury = "0x31d9EaE175e0CAd24Ce89C214aCA26AFfBed6F33";
  const liquidityTreasury = "REPLACE_WITH_LIQUIDITY_WALLET";
  const sustainabilityTreasury = "0x29fb77C33377978B691c29E00d89fd90eF88eF23";
  const foundationTreasury = "REPLACE_WITH_FOUNDATION_MULTISIG";

  const Sale = await ethers.getContractFactory("EcoXPublicSaleV2");

  const sale = await Sale.deploy(
    usdt,
    usdc,
    ecox,
    vesting,
    softCap,
    hardCap,
    opsTreasury,
    liquidityTreasury,
    sustainabilityTreasury,
    foundationTreasury
  );

  await sale.waitForDeployment();

  console.log("✔ EcoXPublicSaleV2 deployed at:", await sale.getAddress());
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
