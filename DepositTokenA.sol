// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

// Interface for consortium (moved to top-level)
interface IConsortiumA {
    function mintFromBankA(address user, uint256 amount) external;
    function interBankMintToB(address user, uint256 amount) external;
}

contract DepositTokenA is ERC20, Ownable {
    // KYC disabled: assume users are approved by default
    // mapping(address => bool) public kycApproved;
    mapping(address => uint256) public dailyDepositTotal;
    mapping(address => uint256) public lastDepositDay;

    uint256 public constant DAILY_DEPOSIT_LIMIT = 50000 * 10 ** 18;
    uint256 public constant MAX_TRANSACTION = 10000 * 10 ** 18;

    address public consortiumAddress;

    event DepositMinted(address indexed user, uint256 amount);
    event DepositBurned(address indexed user, uint256 amount);
    event DepositTransferred(
        address indexed from,
        address indexed to,
        uint256 amount
    );
    // event KYCApproved(address indexed user); // KYC feature disabled

    constructor() ERC20("Bank A Deposit Token", "DA") Ownable(msg.sender) {}

    function setConsortiumAddress(address _consortium) external onlyOwner {
        consortiumAddress = _consortium;
    }

    /* KYC disabled: approveKYC removed
    function approveKYC(address user) external onlyOwner {
        kycApproved[user] = true;
        emit KYCApproved(user);
    }
    */

    function deposit(uint256 amount) external {
        // KYC check disabled: require(kycApproved[msg.sender], "KYC not approved");

        uint256 currentDay = block.timestamp / 1 days;
        if (lastDepositDay[msg.sender] != currentDay) {
            dailyDepositTotal[msg.sender] = 0;
            lastDepositDay[msg.sender] = currentDay;
        }

        require(
            dailyDepositTotal[msg.sender] + amount <= DAILY_DEPOSIT_LIMIT,
            "Daily deposit limit exceeded"
        );

        dailyDepositTotal[msg.sender] += amount;
        _mint(msg.sender, amount);

        emit DepositMinted(msg.sender, amount);
    }

    function burnForConsortium(uint256 amount) external {
        require(balanceOf(msg.sender) >= amount, "Insufficient balance");
        require(amount <= MAX_TRANSACTION, "Transaction limit exceeded");

        _burn(msg.sender, amount);
        emit DepositBurned(msg.sender, amount);

        // If consortium is set, request mint on consortium contract (so conversion becomes atomic)
        if (consortiumAddress != address(0)) {
            IConsortiumA(consortiumAddress).mintFromBankA(msg.sender, amount);
        }
    }

    function mintFromConsortium(address user, uint256 amount) external {
        require(msg.sender == consortiumAddress, "Only consortium can mint");
        _mint(user, amount);
        emit DepositMinted(user, amount);
    }

    function transferDeposit(address to, uint256 amount) external {
        // KYC check disabled: require(kycApproved[msg.sender] && kycApproved[to], "KYC required");
        require(amount <= MAX_TRANSACTION, "Transaction limit exceeded");

        _transfer(msg.sender, to, amount);
        emit DepositTransferred(msg.sender, to, amount);
    }

    function interBankTransferToB(address toAddress, uint256 amount) external {
        require(balanceOf(msg.sender) >= amount, "Insufficient balance");
        require(amount <= MAX_TRANSACTION, "Transaction limit exceeded");

        _burn(msg.sender, amount);
        emit DepositBurned(msg.sender, amount);

        // Call consortium to mint to Bank B
        if (consortiumAddress != address(0)) {
            IConsortiumA(consortiumAddress).interBankMintToB(toAddress, amount);
        }
    }
}
