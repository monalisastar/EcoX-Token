import { ethers } from "ethers";
import dotenv from "dotenv";
dotenv.config();

async function main() {
  const provider = new ethers.JsonRpcProvider(process.env.POLYGON_MAINNET_RPC_URL);

  const signer = new ethers.Wallet(
    process.env.DEPLOYER_PRIVATE_KEY!,
    provider
  );

  const tokenAddress = "0x2FBC5568b17ED544Bdb24C218b6a034DBe4Aa741"; // MAINNET TOKEN
  const safeAddress = "0x8Ebb56F3754A8Be910281D72874cD47Ef81A2666";   // MAINNET SAFE

  const abi = ["function mintInitialSupply() external"];

  const token = new ethers.Contract(tokenAddress, abi, signer);

  console.log("🚀 Sending mint transaction...");

  const tx = await token.mintInitialSupply({
    gasLimit: 200000
  });

  console.log("⏳ Waiting for confirmation...");
  await tx.wait();

  console.log("🎉 SUCCESS: 1B ECOX minted to SAFE:", safeAddress);
}

main();
