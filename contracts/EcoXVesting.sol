// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title EcoXVesting
 * @notice Audit-grade multi-category vesting contract for the EcoX ecosystem.
 *
 * Features:
 * - Unlimited vesting schedules per wallet
 * - Cliff + linear vesting
 * - Correct multisig routing for sustainability, ops, foundation, community
 * - Revocable + recoverable unallocated tokens
 * - Pausable + reentrancy-protected
 */

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/security/Pausable.sol";

contract EcoXVesting is Ownable, ReentrancyGuard, Pausable {

    IERC20 public immutable ecox;

    // -------------------------------------------------------
    //  REAL MULTISIG TREASURIES
    // -------------------------------------------------------

    // Foundation (Founders, Foundation, Public Sale)
    address public constant FOUNDATION_TREASURY =
        0xf58e75C26e69C6067d83e87C3d5C60D04f49614e;

    // Operational
    address public constant OPERATIONAL_TREASURY =
        0x31d9EaE175e0CAd24Ce89C214aCA26AFfBed6F33;

    // Community Incentives / Rewards
    address public constant COMMUNITY_TREASURY =
        0xB8e2733997c9a4d388a605d92cd96d9C71E328EC;

    // Sustainability multisig
    address public constant SUSTAINABILITY_TREASURY =
        0x29fb77C33377978B691c29E00d89fd90eF88eF23;

    // -------------------------------------------------------
    //  CATEGORY ENUM
    // -------------------------------------------------------
    enum Category {
        NONE,
        FOUNDERS,
        FOUNDATION,
        OPERATIONAL,
        SUSTAINABILITY,
        COMMUNITY_REWARDS,
        PUBLIC_SALE
    }

    struct VestingInfo {
        uint256 totalAmount;
        uint256 claimedAmount;
        uint64 startTime;
        uint64 cliff;
        uint64 duration;
        bool active;
        Category category;
    }

    mapping(address => VestingInfo[]) public vestings;

    uint256 public totalAllocated;

    event VestingCreated(
        address indexed beneficiary,
        uint256 indexed vestingId,
        uint256 amount,
        uint64 start,
        uint64 cliff,
        uint64 duration,
        Category category
    );

    event VestingRevoked(
        address indexed beneficiary,
        uint256 indexed vestingId,
        uint256 unvestedReturned,
        Category category
    );

    event TokensClaimed(
        address indexed beneficiary,
        uint256 indexed vestingId,
        uint256 amount
    );

    event UnallocatedRecovered(uint256 amount);

    // -------------------------------------------------------
    //  CONSTRUCTOR (OZ 4.9 COMPATIBLE)
    // -------------------------------------------------------
    constructor(IERC20 _ecox)
        Ownable()
    {
        require(address(_ecox) != address(0), "invalid token");
        ecox = _ecox;
    }

    // -------------------------------------------------------
    //  CATEGORY TREASURY ROUTING
    // -------------------------------------------------------
    function _categoryTreasury(Category c) internal pure returns (address) {
        if (c == Category.FOUNDERS) return FOUNDATION_TREASURY;
        if (c == Category.FOUNDATION) return FOUNDATION_TREASURY;
        if (c == Category.PUBLIC_SALE) return FOUNDATION_TREASURY;

        if (c == Category.OPERATIONAL) return OPERATIONAL_TREASURY;

        if (c == Category.SUSTAINABILITY) return SUSTAINABILITY_TREASURY;

        if (c == Category.COMMUNITY_REWARDS) return COMMUNITY_TREASURY;

        revert("invalid category");
    }

    // -------------------------------------------------------
    //  CREATE VESTING
    // -------------------------------------------------------
    function addVesting(
        address beneficiary,
        uint256 amount,
        uint64 startTime,
        uint64 cliffDuration,
        uint64 vestingDuration,
        Category category
    )
        external
        onlyOwner
        whenNotPaused
        returns (uint256)
    {
        require(beneficiary != address(0), "invalid wallet");
        require(amount > 0, "zero amount");
        require(category != Category.NONE, "invalid category");
        require(vestingDuration >= cliffDuration, "duration < cliff");

        require(
            ecox.balanceOf(address(this)) >= totalAllocated + amount,
            "insufficient tokens deposited"
        );

        vestings[beneficiary].push(
            VestingInfo({
                totalAmount: amount,
                claimedAmount: 0,
                startTime: startTime,
                cliff: cliffDuration,
                duration: vestingDuration,
                active: true,
                category: category
            })
        );

        uint256 vestingId = vestings[beneficiary].length - 1;
        totalAllocated += amount;

        emit VestingCreated(
            beneficiary,
            vestingId,
            amount,
            startTime,
            cliffDuration,
            vestingDuration,
            category
        );

        return vestingId;
    }

    // -------------------------------------------------------
    //  CLAIMABLE VIEW
    // -------------------------------------------------------
    function claimable(address beneficiary, uint256 vestingId)
        public
        view
        returns (uint256)
    {
        require(vestingId < vestings[beneficiary].length, "invalid id");

        VestingInfo memory v = vestings[beneficiary][vestingId];
        if (!v.active) return 0;

        if (block.timestamp < v.startTime + v.cliff) return 0;

        uint256 elapsed = block.timestamp - v.startTime;

        uint256 vestedTotal =
            elapsed >= v.duration
                ? v.totalAmount
                : (v.totalAmount * elapsed) / v.duration;

        if (vestedTotal <= v.claimedAmount) return 0;

        return vestedTotal - v.claimedAmount;
    }

    // -------------------------------------------------------
    //  CLAIM TOKENS
    // -------------------------------------------------------
    function claim(uint256 vestingId)
        external
        nonReentrant
        whenNotPaused
    {
        _claim(msg.sender, vestingId);
    }

    function claimFor(address beneficiary, uint256 vestingId)
        external
        onlyOwner
        nonReentrant
        whenNotPaused
    {
        _claim(beneficiary, vestingId);
    }

    function _claim(address beneficiary, uint256 vestingId) internal {
        require(vestingId < vestings[beneficiary].length, "invalid id");

        VestingInfo storage v = vestings[beneficiary][vestingId];
        require(v.active, "inactive");

        uint256 amount = claimable(beneficiary, vestingId);
        require(amount > 0, "nothing to claim");

        v.claimedAmount += amount;
        totalAllocated -= amount;

        if (!ecox.transfer(beneficiary, amount))
            revert("transfer failed");

        emit TokensClaimed(beneficiary, vestingId, amount);
    }

    // -------------------------------------------------------
    //  REVOKE VESTING
    // -------------------------------------------------------
    function revokeVesting(address beneficiary, uint256 vestingId)
        external
        onlyOwner
        nonReentrant
        whenNotPaused
    {
        require(vestingId < vestings[beneficiary].length, "invalid id");

        VestingInfo storage v = vestings[beneficiary][vestingId];
        require(v.active, "already inactive");

        uint256 vested =
            block.timestamp < v.startTime + v.cliff
                ? 0
                : (
                    block.timestamp >= v.startTime + v.duration
                        ? v.totalAmount
                        : (v.totalAmount *
                            (block.timestamp - v.startTime)) /
                            v.duration
                );

        uint256 unvested = v.totalAmount - vested;
        v.active = false;
        totalAllocated -= unvested;

        if (unvested > 0) {
            address treasury = _categoryTreasury(v.category);
            if (!ecox.transfer(treasury, unvested))
                revert("return failed");
        }

        emit VestingRevoked(
            beneficiary,
            vestingId,
            unvested,
            v.category
        );
    }

    // -------------------------------------------------------
    //  RECOVER UNALLOCATED TOKENS (FOUNDATION ONLY)
    // -------------------------------------------------------
    function recoverUnallocated(uint256 amount)
        external
        onlyOwner
        nonReentrant
    {
        uint256 unlocked =
            ecox.balanceOf(address(this)) - totalAllocated;

        require(unlocked >= amount, "not enough unlocked");

        if (!ecox.transfer(FOUNDATION_TREASURY, amount))
            revert("transfer failed");

        emit UnallocatedRecovered(amount);
    }

    // -------------------------------------------------------
    //  EMERGENCY CONTROLS
    // -------------------------------------------------------
    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }
}
