// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract Vault {
    address public owner;

    constructor(address _owner) {
        owner = _owner;
    }

    function deposit() public payable {
        require(msg.sender == owner, "Not owner");
    }

    function getBalance() public view returns (uint256) {
        return address(this).balance;
    }

    function withdraw(uint256 _amount) public {
        require(msg.sender == owner, "Not owner");
        require(_amount <= address(this).balance, "Insufficient balance");

        (bool success, ) = payable(owner).call{value: _amount}("");
        require(success, "Transfer failed");
    }
}
