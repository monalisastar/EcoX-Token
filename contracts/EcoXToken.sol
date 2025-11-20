// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title EcoXToken (ECOX)
 * @notice Audit-compliant, CEX-friendly, fixed-supply ERC20 token.
 *
 * Improvements:
 * - Gnosis Safe treasury injected via constructor (not hardcoded)
 * - Owner = Safe directly (prevents accidental personal ownership)
 * - Emits event on initial mint
 * - No admin backdoors, no re-minting, no blacklist, no taxes
 */
contract EcoXToken is ERC20, Ownable {

    uint256 public constant MAX_SUPPLY = 1_000_000_000 * 10**18;

    // Ensure one-time minting only
    bool public minted;

    // EcoX Main Treasury (Gnosis Safe)
    address public immutable ecoxMainTreasury;

    // Event for auditors + explorers
    event InitialMint(address indexed treasury, uint256 amount);

    /**
     * @notice Constructor sets Safe as owner and treasury.
     * @param _safeTreasury The Gnosis Safe multisig for EcoX Main Treasury.
     */
    constructor(address _safeTreasury) ERC20("EcoX", "ECOX") Ownable() {
        require(_safeTreasury != address(0), "Invalid Safe address");

        ecoxMainTreasury = _safeTreasury;

        // Owner = Gnosis Safe multisig
        _transferOwnership(_safeTreasury);
    }

    /**
     * @notice Mint full supply once to EcoX Treasury multisig.
     * @dev Callable only by Safe. Cannot be repeated.
     */
    function mintInitialSupply() external onlyOwner {
        require(!minted, "Already minted");
        minted = true;

        _mint(ecoxMainTreasury, MAX_SUPPLY);

        emit InitialMint(ecoxMainTreasury, MAX_SUPPLY);
    }

    /**
     * @notice Disable renounceOwnership permanently.
     * @dev Protects multisig control and prevents lockout.
     */
    function renounceOwnership() public pure override {
        revert("Ownership disabled");
    }
}
