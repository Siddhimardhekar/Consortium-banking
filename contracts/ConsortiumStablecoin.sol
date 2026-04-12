// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

// Interfaces for deposit tokens
interface IDepositTokenA {
    function mintFromConsortium(address user, uint256 amount) external;
}

interface IDepositTokenB {
    function mintFromConsortium(address user, uint256 amount) external;
}

contract ConsortiumStablecoin is ERC20, Ownable {
    address public depositTokenA;
    address public depositTokenB;

    uint256 public reserveA;
    uint256 public reserveB;

    mapping(address => uint256) public pendingConversionA;
    mapping(address => uint256) public pendingConversionB;

    event ConsortiumMinted(address indexed user, uint256 amount, string bank);
    event ConsortiumBurned(address indexed user, uint256 amount);
    event ConversionPending(
        address indexed user,
        uint256 amount,
        string targetBank
    );
    event InterBankTransfer(
        address indexed user,
        uint256 amount,
        string fromBank,
        string toBank
    );

    constructor() ERC20("Consortium Stablecoin", "CS") Ownable(msg.sender) {}

    function setDepositTokens(
        address _tokenA,
        address _tokenB
    ) external onlyOwner {
        depositTokenA = _tokenA;
        depositTokenB = _tokenB;
    }

    function mintFromBankA(address user, uint256 amount) external {
        require(msg.sender == depositTokenA, "Only DepositTokenA");
        reserveA += amount;
        _mint(user, amount);
        emit ConsortiumMinted(user, amount, "BankA");
    }

    function mintFromBankB(address user, uint256 amount) external {
        require(msg.sender == depositTokenB, "Only DepositTokenB");
        reserveB += amount;
        _mint(user, amount);
        emit ConsortiumMinted(user, amount, "BankB");
    }

    function burnForBankA(uint256 amount) external {
        require(balanceOf(msg.sender) >= amount, "Insufficient balance");
        require(reserveA >= amount / 2, "Insufficient reserve A");

        _burn(msg.sender, amount);
        pendingConversionA[msg.sender] += amount;
        reserveA -= amount / 2;
        reserveB -= amount / 2;

        emit ConsortiumBurned(msg.sender, amount);
        emit ConversionPending(msg.sender, amount, "BankA");
    }

    function burnForBankB(uint256 amount) external {
        require(balanceOf(msg.sender) >= amount, "Insufficient balance");
        require(reserveB >= amount / 2, "Insufficient reserve B");

        _burn(msg.sender, amount);
        pendingConversionB[msg.sender] += amount;
        reserveA -= amount / 2;
        reserveB -= amount / 2;

        emit ConsortiumBurned(msg.sender, amount);
        emit ConversionPending(msg.sender, amount, "BankB");
    }

    function completeMintToA(address user) external {
        require(msg.sender == depositTokenA, "Only DepositTokenA");
        uint256 amount = pendingConversionA[user];
        require(amount > 0, "No pending conversion");

        pendingConversionA[user] = 0;
    }

    function completeMintToB(address user) external {
        require(msg.sender == depositTokenB, "Only DepositTokenB");
        uint256 amount = pendingConversionB[user];
        require(amount > 0, "No pending conversion");

        pendingConversionB[user] = 0;
    }

    // Inter-bank transfer: mint target deposit token directly (called by source deposit contract)
    // Transfer from BankB to BankA
    function interBankMintToA(address user, uint256 amount) external {
        require(msg.sender == depositTokenB, "Only DepositTokenB can call");

        // Update reserves: decrease B, increase A (transfer value flow)
        reserveB -= amount;
        reserveA += amount;

        // Mint deposit tokens to user in target bank
        IDepositTokenA(depositTokenA).mintFromConsortium(user, amount);

        emit InterBankTransfer(user, amount, "BankB", "BankA");
    }

    // Transfer from BankA to BankB
    function interBankMintToB(address user, uint256 amount) external {
        require(msg.sender == depositTokenA, "Only DepositTokenA can call");

        // Update reserves: decrease A, increase B (transfer value flow)
        reserveA -= amount;
        reserveB += amount;

        // Mint deposit tokens to user in target bank
        IDepositTokenB(depositTokenB).mintFromConsortium(user, amount);

        emit InterBankTransfer(user, amount, "BankA", "BankB");
    }

    // Direct inter-bank transfer using consortium tokens
    function interBankTransferToA(address toUser, uint256 amount) external {
        require(
            balanceOf(msg.sender) >= amount,
            "Insufficient consortium balance"
        );

        // Burn consortium tokens from sender
        _burn(msg.sender, amount);
        emit ConsortiumBurned(msg.sender, amount);

        // Update reserves: decrease B, increase A
        reserveB -= amount;
        reserveA += amount;

        // Mint consortium tokens to recipient
        _mint(toUser, amount);
        emit ConsortiumMinted(toUser, amount, "BankA");

        emit InterBankTransfer(toUser, amount, "InterBankA", "BankA");
    }

    // Direct inter-bank transfer using consortium tokens
    function interBankTransferToB(address toUser, uint256 amount) external {
        require(
            balanceOf(msg.sender) >= amount,
            "Insufficient consortium balance"
        );

        // Burn consortium tokens from sender
        _burn(msg.sender, amount);
        emit ConsortiumBurned(msg.sender, amount);

        // Update reserves: decrease A, increase B
        reserveA -= amount;
        reserveB += amount;

        // Mint consortium tokens to recipient
        _mint(toUser, amount);
        emit ConsortiumMinted(toUser, amount, "BankB");

        emit InterBankTransfer(toUser, amount, "InterBankB", "BankB");
    }

    function getTotalReserve() external view returns (uint256) {
        return reserveA + reserveB;
    }

    function getReserves() external view returns (uint256, uint256) {
        return (reserveA, reserveB);
    }
}
