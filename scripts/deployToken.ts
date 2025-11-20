import { ethers } from "hardhat";

async function main() {
  console.log("🚀 Deploying EcoXToken (Audit-Compliant Version)...");

  // ✅ Your Gnosis Safe Treasury (Master Treasury)
  const SAFE_TREASURY = "0x8Ebb56F3754A8Be910281D72874cD47Ef81A2666";

  // ⭐ Ethers v6 address validation
  if (!ethers.isAddress(SAFE_TREASURY)) {
    throw new Error("❌ Invalid SAFE Treasury address");
  }

  console.log("⏳ Deploying with Safe as owner + treasury:", SAFE_TREASURY);

  const EcoX = await ethers.getContractFactory("EcoXToken");

  // ⭐ Ethers v6 deployment gas config
  const token = await EcoX.deploy(
    SAFE_TREASURY,
    {
      gasLimit: 6_000_000,
      maxPriorityFeePerGas: ethers.parseUnits("50", "gwei"),
      maxFeePerGas: ethers.parseUnits("60", "gwei"),
    }
  );

  // ⭐ Ethers v6 wait for deployment
  await token.waitForDeployment();

  const tokenAddress = await token.getAddress();

  console.log("✔ EcoXToken deployed at:", tokenAddress);
  console.log("👑 Owner (Gnosis Safe):", SAFE_TREASURY);
  console.log("📦 Next step: run mintInitialSupply() from your Safe dashboard.");
}

main().catch((error) => {
  console.error("❌ Deployment failed:", error);
  process.exit(1);
});
