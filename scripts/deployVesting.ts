import { ethers } from "hardhat";

async function main() {
  console.log("🚀 Deploying EcoXVesting...");

  // 🟦 Replace with your deployed EcoXToken address
  const ECOX_TOKEN_ADDRESS = "0x8F76Fc5A1f8805363B8CCd2beA4E97C301e24b88";

  // Address validation (Ethers v6)
  if (!ethers.isAddress(ECOX_TOKEN_ADDRESS)) {
    throw new Error("❌ Invalid EcoXToken address");
  }

  const Vesting = await ethers.getContractFactory("EcoXVesting");

  const vesting = await Vesting.deploy(
    ECOX_TOKEN_ADDRESS,
    {
      gasLimit: 6_000_000,
      maxPriorityFeePerGas: ethers.parseUnits("50", "gwei"),
      maxFeePerGas: ethers.parseUnits("60", "gwei"),
    }
  );

  await vesting.waitForDeployment();

  console.log("✔ EcoXVesting deployed at:", await vesting.getAddress());
  console.log("📌 EcoXToken linked:", ECOX_TOKEN_ADDRESS);
  console.log("⚠ Next step: Transfer vesting allocations from Gnosis Safe.");
}

main().catch((error) => {
  console.error("❌ Deployment failed:", error);
  process.exit(1);
});
