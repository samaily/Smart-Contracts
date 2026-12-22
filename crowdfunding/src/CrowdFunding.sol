// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract CampaignFactory {
    Campaign[] private deployedCampaigns;

    event CampaignCreated(address campaign, address manager);

    function createCampaign(uint256 minimum, uint256 goal, uint256 duration) external {
        Campaign campaign = new Campaign(msg.sender, minimum, goal, duration);
        deployedCampaigns.push(campaign);
        emit CampaignCreated(address(campaign), msg.sender);
    }

    function getDeployedCampaigns() external view returns (Campaign[] memory) {
        return deployedCampaigns;
    }
}

contract Campaign {
    struct Request {
        string description;
        uint256 value;
        address payable recipient;
        bool complete;
        uint256 approvalWeight;
    }

    address public immutable manager;
    uint256 public immutable minimumContribution;
    uint256 public immutable goal;
    uint256 public immutable deadline;

    uint256 public totalRaised;
    mapping(address => uint256) public contributions;
    Request[] public requests;
    mapping(uint256 => mapping(address => bool)) public hasApproved;

    modifier onlyManager() {
        require(msg.sender == manager, "Not manager");
        _;
    }

    modifier funded() {
        require(block.timestamp >= deadline, "Still raising");
        require(totalRaised >= goal, "Goal not reached");
        _;
    }

    constructor(address _manager, uint256 _minimum, uint256 _goal, uint256 _duration) {
        require(_goal > 0 && _duration > 0, "Bad settings");
        manager = _manager;
        minimumContribution = _minimum;
        goal = _goal;
        deadline = block.timestamp + _duration;
    }

    function contribute() external payable {
        require(block.timestamp < deadline, "Funding closed");
        require(msg.value > 0 && msg.value >= minimumContribution, "Too small");
        contributions[msg.sender] += msg.value;
        totalRaised += msg.value;
    }

    // If the goal is missed, everyone can take their money back
    function refund() external {
        require(block.timestamp >= deadline && totalRaised < goal, "No refunds");
        uint256 amount = contributions[msg.sender];
        require(amount > 0, "Nothing to refund");
        contributions[msg.sender] = 0;
        (bool ok,) = msg.sender.call{value: amount}("");
        require(ok, "Transfer failed");
    }

    function createRequest(string calldata description, uint256 value, address payable recipient)
        external onlyManager funded
    {
        require(value > 0 && value <= address(this).balance, "Bad value");
        require(recipient != address(0), "Bad recipient");
        requests.push(Request(description, value, recipient, false, 0));
    }

    // Votes are weighted by how much you gave, so extra wallets add no power
    function approveRequest(uint256 index) external funded {
        require(contributions[msg.sender] > 0, "Not a contributor");
        require(!hasApproved[index][msg.sender], "Already approved");
        hasApproved[index][msg.sender] = true;
        requests[index].approvalWeight += contributions[msg.sender];
    }

    function finalizeRequest(uint256 index) external onlyManager funded {
        Request storage r = requests[index];
        require(!r.complete, "Already complete");
        require(r.approvalWeight > totalRaised / 2, "Not enough approval");
        r.complete = true; // update state before sending ETH
        (bool ok,) = r.recipient.call{value: r.value}("");
        require(ok, "Transfer failed");
    }

    function getRequestsCount() external view returns (uint256) {
        return requests.length;
    }
}
