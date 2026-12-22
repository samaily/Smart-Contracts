// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {Campaign} from "../src/CrowdFunding.sol";

contract CrowdFundingTest is Test {
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");
    address payable vendor = payable(makeAddr("vendor"));

    // this test contract is the manager
    function _campaign(uint256 goal) internal returns (Campaign) {
        return new Campaign(address(this), 1, goal, 1 days);
    }

    function _give(Campaign c, address who, uint256 amount) internal {
        vm.deal(who, amount);
        vm.prank(who);
        c.contribute{value: amount}();
    }

    function testFuzz_ContributionsAddUp(uint96 x, uint96 y) public {
        uint256 first = bound(x, 1, 1_000 ether);
        uint256 second = bound(y, 1, 1_000 ether);
        Campaign c = _campaign(1 ether);
        _give(c, alice, first);
        _give(c, alice, second);

        assertEq(c.contributions(alice), first + second);
        assertEq(c.totalRaised(), first + second);
        assertEq(address(c).balance, first + second);
    }

    function testFuzz_RefundWhenGoalMissed(uint96 x) public {
        uint256 amount = bound(x, 1, 10 ether - 1);
        Campaign c = _campaign(10 ether);
        _give(c, alice, amount);
        vm.warp(block.timestamp + 1 days);

        vm.startPrank(alice);
        c.refund();
        vm.expectRevert("Nothing to refund");
        c.refund();
        vm.stopPrank();

        assertEq(alice.balance, amount);
        assertEq(address(c).balance, 0);
    }

    // Pays out only if the approver gave more than half
    function testFuzz_VoteIsWeighted(uint96 x, uint96 y) public {
        uint256 a = bound(x, 1, 1_000 ether);
        uint256 b = bound(y, 1, 1_000 ether);
        Campaign c = _campaign(1);
        _give(c, alice, a);
        _give(c, bob, b);
        vm.warp(block.timestamp + 1 days);
        c.createRequest("supplies", a + b, vendor);

        vm.prank(alice);
        c.approveRequest(0);

        if (a <= b) {
            vm.expectRevert("Not enough approval");
            c.finalizeRequest(0);
            assertEq(vendor.balance, 0);
        } else {
            c.finalizeRequest(0);
            assertEq(vendor.balance, a + b);
        }
    }

    function testFuzz_NoContributionsAfterDeadline(uint256 late) public {
        Campaign c = _campaign(1 ether);
        late = bound(late, 0, 3650 days);
        vm.warp(c.deadline() + late);
        vm.deal(alice, 1 ether);
        vm.prank(alice);
        vm.expectRevert("Funding closed");
        c.contribute{value: 1 ether}();
    }

    function testFuzz_OnlyManagerCanCreateRequest(address stranger) public {
        vm.assume(stranger != address(this));
        Campaign c = _campaign(1 ether);
        vm.prank(stranger);
        vm.expectRevert("Not manager");
        c.createRequest("steal", 1, vendor);
    }
}
