require("@nomicfoundation/hardhat-ethers");
require("@nomicfoundation/hardhat-verify");
require("dotenv").config();

const PRIVATE_KEY = process.env.PRIVATE_KEY || "";
const AMOY_RPC = process.env.POLYGON_AMOY_RPC_URL || "";
const MAINNET_RPC = process.env.POLYGON_MAINNET_RPC_URL || "";
const POLYGONSCAN_KEY = process.env.POLYGONSCAN_API_KEY || "";

module.exports = {
  solidity: "0.8.20",

  networks: {
    polygonMainnet: {
      type: "http",
      url: MAINNET_RPC,
      accounts: PRIVATE_KEY ? [PRIVATE_KEY] : [],
    },
  },

  etherscan: {
    apiKey: POLYGONSCAN_KEY,
    customChains: [
      {
        network: "polygonMainnet",
        chainId: 137,
        urls: {
          apiURL: "https://api.polygonscan.com/api",
          browserURL: "https://polygonscan.com",
        },
      },
    ],
  },
};
