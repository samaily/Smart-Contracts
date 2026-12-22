// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {MarketNFT} from "../src/MarketNFT.sol";
import {NFTMarketplace} from "../src/NFTMarketplace.sol";

contract NFTMarketplaceTest is Test {
    MarketNFT nft;
    NFTMarketplace market;

    address creator = makeAddr("creator");
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");
    uint256 fee;

    function setUp() public {
        nft = new MarketNFT();
        market = new NFTMarketplace(nft); // this test contract is the owner
        fee = market.listingFee();
    }

    function _mint() internal returns (uint256 tokenId) {
        vm.startPrank(creator);
        tokenId = nft.mintNFT("ipfs://example");
        nft.approve(address(market), tokenId); // the marketplace needs permission now
        vm.stopPrank();
    }

    function _list(uint256 price) internal returns (uint256 tokenId) {
        tokenId = _mint();
        vm.deal(creator, fee);
        vm.prank(creator);
        market.createListing{value: fee}(tokenId, price);
    }

    function _auction(uint256 start) internal returns (uint256 tokenId) {
        tokenId = _mint();
        vm.prank(creator);
        market.createAuction(tokenId, start, 1 days);
    }

    function _bid(address who, uint256 amount) internal {
        vm.deal(who, amount);
        vm.prank(who);
        market.placeBid{value: amount}(1);
    }

    // Every wei of a sale must be accounted for
    function testFuzz_BuySplitsMoneyCorrectly(uint256 price) public {
        price = bound(price, 1, 1_000_000 ether);
        uint256 id = _list(price);

        vm.deal(alice, price);
        vm.prank(alice);
        market.buyNFT{value: price}(1);

        assertEq(nft.ownerOf(id), alice);
        // creator is both seller and royalty receiver here
        assertEq(market.proceeds(creator) + market.platformFees(), price + fee);
        assertEq(market.platformFees(), fee + (price * 250) / 10_000);
        assertEq(address(market).balance, price + fee);
    }

    function testFuzz_WrongPaymentReverts(uint256 price, uint256 paid) public {
        price = bound(price, 1, 1_000 ether);
        paid = bound(paid, 0, 2_000 ether);
        vm.assume(paid != price);
        _list(price);

        vm.deal(alice, paid);
        vm.prank(alice);
        vm.expectRevert(NFTMarketplace.WrongPayment.selector);
        market.buyNFT{value: paid}(1);
    }

    function testFuzz_HigherBidRefundsPrevious(uint96 start, uint96 first, uint96 second) public {
        start = uint96(bound(start, 1, 1_000 ether));
        first = uint96(bound(first, start, 2_000 ether));
        second = uint96(bound(second, uint256(first) + 1, 3_000 ether));
        uint256 id = _auction(start);

        _bid(alice, first);
        _bid(bob, second);
        assertEq(market.proceeds(alice), first);

        vm.warp(block.timestamp + 1 days);
        market.endAuction(1);
        assertEq(nft.ownerOf(id), bob);

        vm.prank(alice);
        market.withdrawProceeds();
        vm.prank(creator);
        market.withdrawProceeds();
        // tiny bids can round the commission down to zero
        if (market.platformFees() > 0) market.withdrawPlatformFees();

        assertEq(alice.balance, first);
        assertEq(address(market).balance, 0);
    }

    function testFuzz_LowBidReverts(uint96 start, uint96 bid) public {
        start = uint96(bound(start, 2, 1_000 ether));
        bid = uint96(bound(bid, 0, start - 1));
        _auction(start);

        vm.deal(alice, bid);
        vm.prank(alice);
        vm.expectRevert(NFTMarketplace.BidTooLow.selector);
        market.placeBid{value: bid}(1);
    }

    function testFuzz_OnlySellerCanCancel(address stranger) public {
        vm.assume(stranger != creator);
        _list(1 ether);

        vm.prank(stranger);
        vm.expectRevert(NFTMarketplace.NotSeller.selector);
        market.cancelListing(1);
    }

    function testFuzz_ListingFeeCap(uint256 newFee) public {
        if (newFee > market.MAX_LISTING_FEE()) {
            vm.expectRevert(NFTMarketplace.FeeTooHigh.selector);
        }
        market.setListingFee(newFee);
    }

    receive() external payable {} // lets the owner withdraw fees
}
