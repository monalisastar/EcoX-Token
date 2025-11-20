import { ethers } from "ethers";
import dotenv from "dotenv";
dotenv.config();

async function main() {
  const rpc = process.env.POLYGON_AMOY_RPC_URL;
  const address = process.env.CHECK_ADDRESS;

  if (!rpc) throw new Error("❌ POLYGON_AMOY_RPC_URL missing in .env");
  if (!address) throw new Error("❌ CHECK_ADDRESS missing in .env");

  const provider = new ethers.JsonRpcProvider(rpc);

  const balance = await provider.getBalance(address);
  console.log("Balance:", ethers.formatEther(balance), "MATIC");
}

main().catch(console.error);
