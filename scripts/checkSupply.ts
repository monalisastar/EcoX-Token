import { ethers } from "hardhat";

async function main() {
  const token = await ethers.getContractAt(
    "EcoXToken",
    "0x2FBC5568b17ED544Bdb24C218b6a034DBe4Aa741" // REAL TOKEN ADDRESS
  );

  const total = await token.totalSupply();
  console.log("Total Supply:", ethers.formatUnits(total, 18));
}

main();
