// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {MarketNFT} from "./MarketNFT.sol";

contract NFTMarketplace is ReentrancyGuard, Ownable {
    MarketNFT public immutable nft;
    uint256 public constant BASIS_POINTS = 10_000;
    uint256 public constant MAX_MARKETPLACE_FEE = 1_000; // 10%

    uint256 public constant MAX_LISTING_FEE = 0.1 ether;

    uint256 public listingFee = 0.025 ether;
    uint16 public marketplaceFee = 250; // 2.5%

    uint256 private nextListingId = 1;
    uint256 private nextAuctionId = 1;

    // seller == address(0) means the entry does not exist or is closed
    struct Listing {
        address seller;
        uint40 tokenId;
        uint16 feeBps; // fee locked in when listed
        uint256 price;
    }

    struct Auction {
        address seller;
        uint96 highestBid; // starting bid until someone bids
        address highestBidder;
        uint40 endTime;
        uint40 tokenId;
        uint16 feeBps;
    }

    mapping(uint256 => Listing) public listings;
    mapping(uint256 => Auction) public auctions;

    // ETH owed to sellers, royalty receivers and outbid bidders
    mapping(address => uint256) public proceeds;
    // Listing fees plus sale commissions
    uint256 public platformFees;

    error ZeroAmount();
    error WrongPayment();
    error NotActive();
    error NotSeller();
    error NotTokenOwner();
    error SellerNotAllowed();
    error BadDuration();
    error AuctionOver();
    error AuctionRunning();
    error BidTooLow();
    error FeeTooHigh();
    error TransferFailed();

    event NFTListed(uint256 indexed listingId, uint256 indexed tokenId, address indexed seller, uint256 price);
    event NFTSold(uint256 indexed listingId, uint256 indexed tokenId, address buyer, uint256 price);
    event ListingCancelled(uint256 indexed listingId);
    event AuctionCreated(uint256 indexed auctionId, uint256 indexed tokenId, address indexed seller, uint256 startingBid, uint256 endTime);
    event BidPlaced(uint256 indexed auctionId, address indexed bidder, uint256 amount);
    event AuctionEnded(uint256 indexed auctionId, address winner, uint256 finalPrice);
    event Withdrawn(address indexed account, uint256 amount);
    event MarketplaceFeeUpdated(uint256 newFee);
    event ListingFeeUpdated(uint256 newFee);

    constructor(MarketNFT _nft) Ownable(msg.sender) {
        nft = _nft;
    }

    // ---------- Fixed price ----------

    function createListing(uint256 tokenId, uint256 price) external payable {
        if (price == 0) revert ZeroAmount();
        if (msg.value != listingFee) revert WrongPayment();

        if (nft.ownerOf(tokenId) != msg.sender) revert NotTokenOwner();

        nft.transferFrom(msg.sender, address(this), tokenId);

        uint256 listingId = nextListingId++;
        listings[listingId] = Listing(msg.sender, uint40(tokenId), marketplaceFee, price);
        platformFees += msg.value;

        emit NFTListed(listingId, tokenId, msg.sender, price);
    }

    function buyNFT(uint256 listingId) external payable nonReentrant {
        Listing memory l = listings[listingId];
        if (l.seller == address(0)) revert NotActive();
        if (msg.sender == l.seller) revert SellerNotAllowed();
        if (msg.value != l.price) revert WrongPayment();

        delete listings[listingId];
        _distribute(l.tokenId, l.seller, msg.value, l.feeBps);
        emit NFTSold(listingId, l.tokenId, msg.sender, msg.value);

        nft.safeTransferFrom(address(this), msg.sender, l.tokenId);
    }

    function cancelListing(uint256 listingId) external nonReentrant {
        Listing memory l = listings[listingId];
        if (l.seller == address(0)) revert NotActive();
        if (msg.sender != l.seller) revert NotSeller();

        delete listings[listingId];
        emit ListingCancelled(listingId);

        nft.transferFrom(address(this), msg.sender, l.tokenId);
    }

    // ---------- Auctions ----------

    function createAuction(uint256 tokenId, uint256 startingBid, uint256 duration) external {
        if (startingBid == 0 || startingBid > type(uint96).max) revert ZeroAmount();
        if (duration < 1 hours || duration > 30 days) revert BadDuration();
        if (nft.ownerOf(tokenId) != msg.sender) revert NotTokenOwner();

        nft.transferFrom(msg.sender, address(this), tokenId);

        uint256 auctionId = nextAuctionId++;
        uint40 endTime = uint40(block.timestamp + duration);
        auctions[auctionId] = Auction(
            msg.sender, uint96(startingBid), address(0), endTime, uint40(tokenId), marketplaceFee
        );

        emit AuctionCreated(auctionId, tokenId, msg.sender, startingBid, endTime);
    }

    function placeBid(uint256 auctionId) external payable {
        Auction storage a = auctions[auctionId];
        address seller = a.seller;
        if (seller == address(0)) revert NotActive();
        if (block.timestamp >= a.endTime) revert AuctionOver();
        if (msg.sender == seller) revert SellerNotAllowed();

        address previousBidder = a.highestBidder;
        uint256 currentBid = a.highestBid;

        // First bid may equal the starting bid; later bids must be higher
        if (
            msg.value < currentBid ||
            (previousBidder != address(0) && msg.value == currentBid) ||
            msg.value > type(uint96).max
        ) revert BidTooLow();

        if (previousBidder != address(0)) proceeds[previousBidder] += currentBid;
        a.highestBid = uint96(msg.value);
        a.highestBidder = msg.sender;

        emit BidPlaced(auctionId, msg.sender, msg.value);
    }

    function endAuction(uint256 auctionId) external nonReentrant {
        Auction memory a = auctions[auctionId];
        if (a.seller == address(0)) revert NotActive();
        if (block.timestamp < a.endTime) revert AuctionRunning();

        delete auctions[auctionId];

        address recipient = a.seller;
        uint256 finalPrice;
        if (a.highestBidder != address(0)) {
            recipient = a.highestBidder;
            finalPrice = a.highestBid;
            _distribute(a.tokenId, a.seller, finalPrice, a.feeBps);
        }

        emit AuctionEnded(auctionId, a.highestBidder, finalPrice);

        // Not safeTransferFrom: a recipient must not be able to block settlement
        nft.transferFrom(address(this), recipient, a.tokenId);
    }

    // ---------- Payments ----------

    function _distribute(uint256 tokenId, address seller, uint256 price, uint256 feeBps) private {
        (address receiver, uint256 royalty) = nft.royaltyInfo(tokenId, price);
        uint256 fee = (price * feeBps) / BASIS_POINTS;

        platformFees += fee;
        proceeds[receiver] += royalty;
        proceeds[seller] += price - royalty - fee;
    }

    function withdrawProceeds() external nonReentrant {
        uint256 amount = proceeds[msg.sender];
        proceeds[msg.sender] = 0;
        _pay(msg.sender, amount);
    }

    // For accounts that cannot receive ETH at their own address
    function withdrawProceedsTo(address payable to) external nonReentrant {
        if (to == address(0)) revert TransferFailed();
        uint256 amount = proceeds[msg.sender];
        proceeds[msg.sender] = 0;
        _pay(to, amount);
    }

    function withdrawPlatformFees() external onlyOwner nonReentrant {
        uint256 amount = platformFees;
        platformFees = 0;
        _pay(msg.sender, amount);
    }

    function _pay(address to, uint256 amount) private {
        if (amount == 0) revert ZeroAmount();
        emit Withdrawn(msg.sender, amount);
        (bool ok,) = to.call{value: amount}("");
        if (!ok) revert TransferFailed();
    }

    // ---------- Owner settings ----------

    function setMarketplaceFee(uint256 newFee) external onlyOwner {
        if (newFee > MAX_MARKETPLACE_FEE) revert FeeTooHigh();
        marketplaceFee = uint16(newFee);
        emit MarketplaceFeeUpdated(newFee);
    }

    function setListingFee(uint256 newFee) external onlyOwner {
        if (newFee > MAX_LISTING_FEE) revert FeeTooHigh();
        listingFee = newFee;
        emit ListingFeeUpdated(newFee);
    }
}
