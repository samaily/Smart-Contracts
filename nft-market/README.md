
# NFT Marketplace

Solidity smart contracts for minting NFTs, selling them at a fixed price and auctioning them. Built with Foundry and OpenZeppelin.

> Learning project. The contracts have not been professionally audited, so do not use them with real funds.

## Contracts

| File | Purpose |
|---|---|
| `src/MarketNFT.sol` | ERC-721 minting, metadata URIs and ERC-2981 royalties |
| `src/NFTMarketplace.sol` | Listings, auctions, fees and withdrawals |

## Features

- Fixed-price listings that can be bought or cancelled
- Timed auctions lasting 1 hour to 30 days
- 5% creator royalty on sales made through this marketplace
- 2.5% marketplace fee (maximum 10%), locked in when an item is listed
- 0.025 ETH listing fee (maximum 0.1 ETH), not refunded on cancellation

## How it works

1. Call `mintNFT(uri)` on `MarketNFT`.
2. Call `approve(marketplaceAddress, tokenId)` on `MarketNFT`.
3. Call `createListing` or `createAuction` on `NFTMarketplace`.
4. A buyer calls `buyNFT`, or bidders call `placeBid` and anyone calls `endAuction` after the deadline.
5. Sellers, creators and outbid bidders collect their ETH with `withdrawProceeds`.

## Design choices

- **Withdraw instead of automatic payment:** a recipient that rejects ETH cannot block a sale or auction.
- **Escrow:** the marketplace holds an NFT while it is listed or being auctioned.
- **Auction settlement uses `transferFrom`:** the winner cannot block settlement. A winning contract that cannot handle NFTs may strand its token.

## Run the tests

Install [Foundry](https://getfoundry.sh), then run these inside the project folder:

```bash
forge install OpenZeppelin/openzeppelin-contracts foundry-rs/forge-std
forge test -vv
```

There are 6 fuzz tests, each run with 1,000 random inputs. They cover payment splitting, wrong payments, outbidding, low bids, cancellation permissions and the listing fee cap.

## Known limitations

- A new bid only needs to be 1 wei higher
- Last-second bids do not extend an auction
- Sellers cannot cancel an auction
- Only NFTs from `MarketNFT` are supported
- Very small sales can round the fee down to zero

## Deployment

Deploy `MarketNFT` first, then pass its address to the `NFTMarketplace` constructor.

## Credits

Built with help from an AI assistant (Claude).
