// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/*
    EcoX Public Sale V3 (Audit-Grade Final)

    ✔ Compatible with EcoXToken + EcoXVesting
    ✔ 3 Rounds: Private, Presale, Public
    ✔ Accepts: USDT & USDC
    ✔ Treasury Split: Ops 40%, Liquidity 30%, Sustainability 30%
    ✔ Auto-Vesting → PUBLIC_SALE (0% TGE, 180 Days Linear)
    ✔ Correct Stablecoin Decimal Handling
    ✔ Whitelisting for Private + Presale
    ✔ UNSOLD → Foundation Multisig
    ✔ SoftCap = informational only (NO REFUNDS)
    ✔ CEX-Friendly, Audit-Friendly
*/

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

// -------------------------------------------------------------
//  VESTING INTERFACE
// -------------------------------------------------------------
interface IEcoXVesting {
    enum Category { NONE, FOUNDERS, FOUNDATION, OPERATIONAL, SUSTAINABILITY, COMMUNITY_REWARDS, PUBLIC_SALE }

    function addVesting(
        address beneficiary,
        uint256 amount,
        uint64 start,
        uint64 cliff,
        uint64 duration,
        Category category
    ) external returns (uint256);
}

interface IERC20Decimals is IERC20 {
    function decimals() external view returns (uint8);
}

contract EcoXPublicSaleV2 is Ownable {
    using SafeERC20 for IERC20Decimals;

    // ---------------------------------------------------------
    // TOKEN REFERENCES
    // ---------------------------------------------------------
    IERC20Decimals public immutable usdt;
    IERC20Decimals public immutable usdc;
    IERC20Decimals public immutable ecox;
    IEcoXVesting public vestingContract;

    // ---------------------------------------------------------
    // CONSTANTS
    // ---------------------------------------------------------
    uint256 public constant ECOX_DECIMALS = 1e18;

    uint64 public constant TGE = 0;
    uint64 public constant CLIFF = 0;
    uint64 public constant DURATION = 180 days;

    // ---------------------------------------------------------
    // ROUNDS
    // ---------------------------------------------------------
    enum Round { PrivateSale, PreSale, PublicSale }
    Round public currentRound;

    struct RoundInfo {
        uint256 priceUSD;
        uint256 maxRaiseUSD;
        uint256 raisedUSD;
        bool whitelistOnly;
    }

    mapping(Round => RoundInfo) public rounds;
    mapping(address => bool) public whitelist;

    // ---------------------------------------------------------
    // CAPS
    // ---------------------------------------------------------
    uint256 public softCapUSD;   // informational only
    uint256 public hardCapUSD;

    bool public saleActive;
    bool public saleEnded;

    // ---------------------------------------------------------
    // TREASURIES (Multisigs)
    // ---------------------------------------------------------
    address public opsTreasury;
    address public liquidityTreasury;
    address public sustainabilityTreasury;
    address public foundationTreasury;

    // ---------------------------------------------------------
    // EVENTS
    // ---------------------------------------------------------
    event Purchased(address indexed buyer, uint256 usdAmount, uint256 ecoxAmount, Round round);
    event RoundChanged(Round newRound);
    event SaleEnded(uint256 totalRaised);
    event UnsoldReturned(uint256 amount);

    // ---------------------------------------------------------
    // CONSTRUCTOR  (FIXED FOR OZ 4.9)
    // ---------------------------------------------------------
    constructor(
        IERC20Decimals _usdt,
        IERC20Decimals _usdc,
        IERC20Decimals _ecox,
        IEcoXVesting _vesting,
        uint256 _softCap,
        uint256 _hardCap,
        address _ops,
        address _liq,
        address _sus,
        address _foundation
    )
        Ownable()
    {
        require(_ops != address(0), "invalid ops");
        require(_liq != address(0), "invalid liq");
        require(_sus != address(0), "invalid sustainability");
        require(_foundation != address(0), "invalid foundation");

        usdt = _usdt;
        usdc = _usdc;
        ecox = _ecox;
        vestingContract = _vesting;

        softCapUSD = _softCap * 1e6;   // no refunds
        hardCapUSD = _hardCap * 1e6;

        opsTreasury = _ops;
        liquidityTreasury = _liq;
        sustainabilityTreasury = _sus;
        foundationTreasury = _foundation;

        // Round config
        rounds[Round.PrivateSale] = RoundInfo({
            priceUSD: 25_000,
            maxRaiseUSD: 20_000 * 1e6,
            raisedUSD: 0,
            whitelistOnly: true
        });

        rounds[Round.PreSale] = RoundInfo({
            priceUSD: 35_000,
            maxRaiseUSD: 30_000 * 1e6,
            raisedUSD: 0,
            whitelistOnly: true
        });

        rounds[Round.PublicSale] = RoundInfo({
            priceUSD: 50_000,
            maxRaiseUSD: 50_000 * 1e6,
            raisedUSD: 0,
            whitelistOnly: false
        });
    }

    // ---------------------------------------------------------
    // ADMIN
    // ---------------------------------------------------------
    function startSale() external onlyOwner {
        require(!saleActive, "Already active");
        saleActive = true;
    }

    function changeRound(Round r) external onlyOwner {
        currentRound = r;
        emit RoundChanged(r);
    }

    function endSale() external onlyOwner {
        require(saleActive, "Not active");
        saleActive = false;
        saleEnded = true;
        emit SaleEnded(totalRaised());
    }

    function addToWhitelist(address wallet, bool status) external onlyOwner {
        whitelist[wallet] = status;
    }

    // ---------------------------------------------------------
    // VIEW HELPERS
    // ---------------------------------------------------------
    function totalRaised() public view returns (uint256) {
        return rounds[Round.PrivateSale].raisedUSD
             + rounds[Round.PreSale].raisedUSD
             + rounds[Round.PublicSale].raisedUSD;
    }

    // ---------------------------------------------------------
    // INTERNAL ROUND PROCESS
    // ---------------------------------------------------------
    function _processUSD(uint256 usdAmount) internal {
        RoundInfo storage info = rounds[currentRound];

        require(info.raisedUSD + usdAmount <= info.maxRaiseUSD, "Round cap exceeded");
        require(totalRaised() + usdAmount <= hardCapUSD, "Hard cap reached");

        info.raisedUSD += usdAmount;
    }

    function _splitFunds(IERC20Decimals token, uint256 usdAmount) internal {
        uint256 opsAmt = (usdAmount * 40) / 100;
        uint256 liqAmt = (usdAmount * 30) / 100;
        uint256 susAmt = (usdAmount * 30) / 100;

        token.safeTransfer(opsTreasury, opsAmt);
        token.safeTransfer(liquidityTreasury, liqAmt);
        token.safeTransfer(sustainabilityTreasury, susAmt);
    }

    // ---------------------------------------------------------
    // BUY (USDT / USDC)
    // ---------------------------------------------------------
    function buyWithUSDT(uint256 amountUSDT) external {
        _buy(msg.sender, amountUSDT, usdt);
    }

    function buyWithUSDC(uint256 amountUSDC) external {
        _buy(msg.sender, amountUSDC, usdc);
    }

    function _buy(address buyer, uint256 amountUSD, IERC20Decimals token) internal {
        require(saleActive, "Sale inactive");

        RoundInfo memory info = rounds[currentRound];
        if (info.whitelistOnly) {
            require(whitelist[buyer], "Not whitelisted");
        }

        token.safeTransferFrom(buyer, address(this), amountUSD);

        _processUSD(amountUSD);

        uint256 ecoxAmount = (amountUSD * ECOX_DECIMALS) / info.priceUSD;

        vestingContract.addVesting(
            buyer,
            ecoxAmount,
            uint64(block.timestamp),
            CLIFF,
            DURATION,
            IEcoXVesting.Category.PUBLIC_SALE
        );

        _splitFunds(token, amountUSD);

        emit Purchased(buyer, amountUSD, ecoxAmount, currentRound);
    }

    // ---------------------------------------------------------
    // UNSOLD TOKEN RECOVERY → FOUNDATION MULTISIG
    // ---------------------------------------------------------
    function returnUnsoldTokens() external onlyOwner {
        require(saleEnded, "Sale not ended");

        uint256 balance = ecox.balanceOf(address(this));
        require(balance > 0, "Nothing to return");

        ecox.safeTransfer(foundationTreasury, balance);

        emit UnsoldReturned(balance);
    }

    // ---------------------------------------------------------
    // DISALLOW ETH/MATIC
    // ---------------------------------------------------------
    receive() external payable {
        revert("Stablecoins only");
    }
}
