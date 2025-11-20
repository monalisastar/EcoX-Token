import { ethers } from "hardhat";

async function main() {
  const ecox = await ethers.getContractAt(
    "EcoXToken",
    "0x2FBC5568b17ED544Bdb24C218b6a034DBe4Aa741"
  );

  const treasury = await ecox.ecoxMainTreasury();
  console.log("Constructor Treasury Arg:", treasury);
}

main();
