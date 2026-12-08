// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

/// @title DeFi Lending Protocol
/// @notice Decentralized lending protocol with algorithmic interest rates
contract LendingPool is ReentrancyGuard {
    IERC20 public immutable collateralToken;
    IERC20 public immutable borrowToken;
    uint256 public constant LIQUIDATION_THRESHOLD = 150;
    uint256 public constant LIQUIDATION_BONUS = 5;
    uint256 public baseInterestRate = 200;
    uint256 public totalDeposits;
    uint256 public totalBorrows;

    struct Position {
        uint256 collateralAmount;
        uint256 borrowAmount;
        uint256 lastUpdateBlock;
    }

    mapping(address => Position) public positions;

    event Deposited(address indexed user, uint256 amount);
    event Borrowed(address indexed user, uint256 amount);
    event Repaid(address indexed user, uint256 amount);
    event Liquidated(address indexed user, address indexed liquidator, uint256 amount);

    constructor(address _collateralToken, address _borrowToken) {
        collateralToken = IERC20(_collateralToken);
        borrowToken = IERC20(_borrowToken);
    }

    function deposit(uint256 amount) external nonReentrant {
        require(amount > 0, "Amount must be > 0");
        collateralToken.transferFrom(msg.sender, address(this), amount);
        positions[msg.sender].collateralAmount += amount;
        totalDeposits += amount;
        emit Deposited(msg.sender, amount);
    }

    function borrow(uint256 amount) external nonReentrant {
        require(amount > 0, "Amount must be > 0");
        Position storage pos = positions[msg.sender];
        require(pos.collateralAmount > 0, "No collateral");
        uint256 maxBorrow = (pos.collateralAmount * 100) / LIQUIDATION_THRESHOLD;
        require(pos.borrowAmount + amount <= maxBorrow, "Insufficient collateral");
        pos.borrowAmount += amount;
        pos.lastUpdateBlock = block.number;
        totalBorrows += amount;
        borrowToken.transfer(msg.sender, amount);
        emit Borrowed(msg.sender, amount);
    }

    function repay(uint256 amount) external nonReentrant {
        require(amount > 0, "Amount must be > 0");
        Position storage pos = positions[msg.sender];
        require(pos.borrowAmount >= amount, "Exceeds borrow");
        borrowToken.transferFrom(msg.sender, address(this), amount);
        pos.borrowAmount -= amount;
        totalBorrows -= amount;
        emit Repaid(msg.sender, amount);
    }

    function liquidate(address user) external nonReentrant {
        Position storage pos = positions[user];
        require(pos.collateralAmount > 0 && pos.borrowAmount > 0, "No position");
        uint256 collateralValue = pos.collateralAmount * 100;
        uint256 borrowValue = pos.borrowAmount * LIQUIDATION_THRESHOLD;
        require(collateralValue < borrowValue, "Not liquidatable");
        uint256 seizeAmount = (pos.borrowAmount * (100 + LIQUIDATION_BONUS)) / 100;
        pos.collateralAmount -= seizeAmount;
        pos.borrowAmount = 0;
        collateralToken.transfer(msg.sender, seizeAmount);
        emit Liquidated(user, msg.sender, seizeAmount);
    }

    function getInterestRate() public view returns (uint256) {
        if (totalDeposits == 0) return baseInterestRate;
        uint256 utilizationRate = (totalBorrows * 10000) / totalDeposits;
        return baseInterestRate + utilizationRate;
    }

    function getPosition(address user) external view returns (uint256, uint256) {
        Position storage pos = positions[user];
        return (pos.collateralAmount, pos.borrowAmount);
    }
}
