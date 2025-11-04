// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract InsuranceProtocol is Ownable, ReentrancyGuard {
    struct Policy {
        uint256 id;
        address policyholder;
        uint256 premium;
        uint256 coverageAmount;
        uint256 startDate;
        uint256 endDate;
        bool isActive;
        bool claimFiled;
        string policyType;
    }

    struct Claim {
        uint256 policyId;
        address claimant;
        uint256 claimAmount;
        string description;
        uint256 timestamp;
        bool isApproved;
        bool isProcessed;
    }

    mapping(uint256 => Policy) public policies;
    mapping(uint256 => Claim) public claims;
    mapping(address => uint256[]) public userPolicies;
    mapping(address => uint256[]) public userClaims;
    
    uint256 public policyCount;
    uint256 public claimCount;
    uint256 public totalPool;
    uint256 public constant PREMIUM_PERCENTAGE = 5; // 5% of coverage amount

    event PolicyCreated(uint256 indexed policyId, address indexed policyholder, uint256 coverageAmount);
    event ClaimFiled(uint256 indexed claimId, uint256 indexed policyId, uint256 claimAmount);
    event ClaimApproved(uint256 indexed claimId, uint256 claimAmount);
    event ClaimRejected(uint256 indexed claimId);

    constructor() Ownable(msg.sender) {}

    function createPolicy(
        uint256 coverageAmount,
        uint256 duration,
        string memory policyType
    ) external payable returns (uint256) {
        require(coverageAmount > 0, "Coverage amount must be greater than 0");
        require(duration > 0, "Duration must be greater than 0");

        uint256 premium = (coverageAmount * PREMIUM_PERCENTAGE) / 100;
        require(msg.value >= premium, "Insufficient premium payment");

        policyCount++;
        policies[policyCount] = Policy({
            id: policyCount,
            policyholder: msg.sender,
            premium: premium,
            coverageAmount: coverageAmount,
            startDate: block.timestamp,
            endDate: block.timestamp + duration,
            isActive: true,
            claimFiled: false,
            policyType: policyType
        });

        userPolicies[msg.sender].push(policyCount);
        totalPool += premium;

        emit PolicyCreated(policyCount, msg.sender, coverageAmount);
        return policyCount;
    }

    function fileClaim(
        uint256 policyId,
        uint256 claimAmount,
        string memory description
    ) external nonReentrant returns (uint256) {
        Policy storage policy = policies[policyId];
        require(policy.policyholder == msg.sender, "Not policy owner");
        require(policy.isActive, "Policy not active");
        require(block.timestamp <= policy.endDate, "Policy expired");
        require(!policy.claimFiled, "Claim already filed");
        require(claimAmount <= policy.coverageAmount, "Claim exceeds coverage");

        claimCount++;
        claims[claimCount] = Claim({
            policyId: policyId,
            claimant: msg.sender,
            claimAmount: claimAmount,
            description: description,
            timestamp: block.timestamp,
            isApproved: false,
            isProcessed: false
        });

        userClaims[msg.sender].push(claimCount);
        policy.claimFiled = true;

        emit ClaimFiled(claimCount, policyId, claimAmount);
        return claimCount;
    }

    function approveClaim(uint256 claimId) external onlyOwner {
        Claim storage claim = claims[claimId];
        require(!claim.isProcessed, "Claim already processed");
        require(totalPool >= claim.claimAmount, "Insufficient pool funds");

        claim.isApproved = true;
        claim.isProcessed = true;
        totalPool -= claim.claimAmount;

        payable(claim.claimant).transfer(claim.claimAmount);
        emit ClaimApproved(claimId, claim.claimAmount);
    }

    function rejectClaim(uint256 claimId) external onlyOwner {
        Claim storage claim = claims[claimId];
        require(!claim.isProcessed, "Claim already processed");

        claim.isApproved = false;
        claim.isProcessed = true;

        // Reactivate policy if claim is rejected
        policies[claim.policyId].claimFiled = false;

        emit ClaimRejected(claimId);
    }

    function getPolicy(uint256 policyId) external view returns (
        uint256 id,
        address policyholder,
        uint256 premium,
        uint256 coverageAmount,
        uint256 startDate,
        uint256 endDate,
        bool isActive,
        bool claimFiled,
        string memory policyType
    ) {
        Policy storage policy = policies[policyId];
        return (
            policy.id,
            policy.policyholder,
            policy.premium,
            policy.coverageAmount,
            policy.startDate,
            policy.endDate,
            policy.isActive,
            policy.claimFiled,
            policy.policyType
        );
    }

    function getClaim(uint256 claimId) external view returns (
        uint256 policyId,
        address claimant,
        uint256 claimAmount,
        string memory description,
        uint256 timestamp,
        bool isApproved,
        bool isProcessed
    ) {
        Claim storage claim = claims[claimId];
        return (
            claim.policyId,
            claim.claimant,
            claim.claimAmount,
            claim.description,
            claim.timestamp,
            claim.isApproved,
            claim.isProcessed
        );
    }

    function getUserPolicies(address user) external view returns (uint256[] memory) {
        return userPolicies[user];
    }

    function getUserClaims(address user) external view returns (uint256[] memory) {
        return userClaims[user];
    }

    function getTotalPolicies() external view returns (uint256) {
        return policyCount;
    }

    function getTotalClaims() external view returns (uint256) {
        return claimCount;
    }

    function getPoolBalance() external view returns (uint256) {
        return totalPool;
    }

    function withdrawFunds() external onlyOwner {
        payable(owner()).transfer(address(this).balance);
    }
}
