
# Ethereum Smart Contract Projects

A collection of Solidity smart contracts. Each project explores a different core pattern: token standards, ETH custody, multi-party payments, NFT trading and crowdfunding. The token, vault, escrow and crowdfunding contracts are deployed to the Ethereum Sepolia testnet using Remix IDE. The NFT marketplace and crowdfunding contracts are tested with Foundry.

![Solidity](https://img.shields.io/badge/Solidity-0.8.x-363636?logo=solidity)
![Network](https://img.shields.io/badge/Network-Sepolia-627EEA?logo=ethereum&logoColor=white)
![OpenZeppelin](https://img.shields.io/badge/OpenZeppelin-Contracts-4E5EE4)
![License](https://img.shields.io/badge/License-MIT-green)

## Projects

| Project | What it demonstrates | Contract | Status |
|---|---|---|---|
| [Starter Token (STK)](#1-starter-token-stk--erc-20) | ERC-20 token, initial minting, transfers | [`0x5552...6aeC`](https://testnet.routescan.io/address/0x5552f466657F25d24Ca8CD8734da1079F57A6aeC/contract/11155111/code) | Deployed |
| [ETH Vault](#2-eth-vault) | Payable functions, balance tracking, ownership | [`0x7F23...A50c`](https://sepolia.etherscan.io/address/0x7F23e8Fd5E01c7251CbFE6259FB5fBFEa81fA50c#code) | Deployed |
| [Escrow](#3-escrow) | Three-party escrow with fees, deadline and dispute resolution | [`0xA3c6...49f1`](https://sepolia.etherscan.io/address/0xA3c6ead35cB470c390DF5A538225D500289949f1#code) | Deployed |
| [NFT Marketplace](#4-nft-marketplace) | ERC-721, listings, auctions, royalties, fuzz testing | [Source](./nft-market) | Tested locally, not deployed |
| [Crowdfunding](#5-crowdfunding) | Goals, deadlines, refunds, contributor voting, fuzz testing | [`0x70eC...0D6e`](https://sepolia.etherscan.io/address/0x70eC86ce6e419dDed203Da368db473482dFd0D6e#code) | Deployed |

---

## 1. Starter Token (STK) | ERC-20

An ERC-20 token built with Solidity and OpenZeppelin. It mints an initial supply to the deployer and supports wallet-to-wallet transfers through MetaMask.

| | |
|---|---|
| **Token name** | Starter Token |
| **Symbol** | STK |
| **Initial supply** | 1,000 STK |
| **Network** | Ethereum Sepolia Testnet |
| **Contract address** | `0x5552f466657F25d24Ca8CD8734da1079F57A6aeC` |
| **Explorer** | [View on Routescan](https://testnet.routescan.io/address/0x5552f466657F25d24Ca8CD8734da1079F57A6aeC/contract/11155111/code) |

**Features**
- Standard ERC-20 interface built on OpenZeppelin's audited implementation
- Initial supply minted to the deployer at construction
- Transfers between wallets, tested with MetaMask

**Add to MetaMask:** Import tokens, paste the contract address above, and the symbol (STK) and decimals will fill in automatically.

---

## 2. ETH Vault

A smart contract for depositing ETH, tracking balances, and managing ownership. It was built to practice payable functions, constructors, and on-chain contract interactions.

| | |
|---|---|
| **Network** | Ethereum Sepolia Testnet |
| **Contract address** | `0x7F23e8Fd5E01c7251CbFE6259FB5fBFEa81fA50c` |
| **Explorer** | [View verified source on Etherscan](https://sepolia.etherscan.io/address/0x7F23e8Fd5E01c7251CbFE6259FB5fBFEa81fA50c#code) |

**Features**
- Accept ETH deposits through payable functions
- Track balances on-chain
- Ownership set in the constructor and enforced on restricted actions

**Tech:** Solidity, Ethereum, Remix IDE, MetaMask

---

## 3. Escrow

A three-party escrow contract. A buyer funds the contract at deployment, and the funds are released to the seller, refunded to the buyer, or settled by an arbiter if the two parties disagree. An optional platform fee is taken from the seller's payout.

| | |
|---|---|
| **Network** | Ethereum Sepolia Testnet |
| **Contract address** | `0xA3c6ead35cB470c390DF5A538225D500289949f1` |
| **Explorer** | [View verified source on Etherscan](https://sepolia.etherscan.io/address/0xA3c6ead35cB470c390DF5A538225D500289949f1#code) |
| **Compiler** | Solidity 0.8.34, optimizer off, EVM version osaka |
| **Dependencies** | OpenZeppelin `ReentrancyGuard`, `Math` |

### Roles

| Role | Can do |
|---|---|
| **Buyer** | Funds the escrow, releases funds to the seller, requests a refund after the deadline, raises a dispute |
| **Seller** | Receives payment, can raise a dispute before the deadline |
| **Arbiter** | Resolves disputes in favour of the seller or the buyer |
| **Fee recipient** | Receives the platform fee when the seller is paid |

### State flow

```mermaid
stateDiagram-v2
    [*] --> Funded: deploy with ETH
    Funded --> Completed: buyer calls releaseFunds()
    Funded --> Refunded: buyer calls requestRefund() after deadline
    Funded --> Disputed: buyer or seller calls raiseDispute() before deadline
    Disputed --> Completed: arbiter resolveDispute(true)
    Disputed --> Refunded: arbiter resolveDispute(false)
```

### Functions

| Function | Caller | Description |
|---|---|---|
| `releaseFunds()` | Buyer | Pays the seller (minus fee) and pays the fee recipient |
| `requestRefund()` | Buyer | Refunds the buyer once the deadline has passed |
| `raiseDispute()` | Buyer or seller | Freezes the escrow before the deadline and calls in the arbiter |
| `resolveDispute(bool sellerWins)` | Arbiter | Pays the seller or refunds the buyer |
| `getBalance()` | Anyone | Returns the contract's ETH balance |

### Constructor parameters

| Parameter | Description |
|---|---|
| `_buyer` | Buyer address |
| `_seller` | Seller address (payable) |
| `_arbiter` | Arbiter address |
| `_feeRecipient` | Address that receives fees (payable) |
| `_feePercentage` | Fee in basis points, out of 10,000 (maximum 500, which is 5%) |
| `_duration` | Seconds until the deadline |

The deployment sends ETH with the constructor, and that amount becomes the escrowed `amount`. The Sepolia deployment uses a 2% fee (200 basis points) and a 7-day deadline (604,800 seconds).

### Safety design
- **Reentrancy protection:** every function that sends ETH uses OpenZeppelin's `nonReentrant`
- **Checks-effects-interactions:** state is updated before any ETH is sent
- **Immutable configuration:** buyer, seller, arbiter, fee recipient, amount, fee and deadline cannot change after deployment
- **Role separation:** the constructor rejects zero addresses and requires buyer, seller and arbiter to be three different addresses
- **Capped fee:** the fee is limited to 5% at deployment
- **Precise math:** the fee uses OpenZeppelin's `Math.mulDiv` to avoid overflow and rounding surprises

### Verification
The contract was verified on Etherscan with the Standard JSON Input method, because it imports OpenZeppelin files that a single-file upload can't resolve. To reproduce the match, use the same compiler version (0.8.34), optimizer disabled, and EVM version osaka.

---

## 4. NFT Marketplace

Mint NFTs, sell them at a fixed price or auction them. Built with help from an AI assistant (Claude).

| Contract | Purpose |
|---|---|
| `MarketNFT.sol` | ERC-721 minting, metadata URIs and ERC-2981 royalties |
| `NFTMarketplace.sol` | Listings, auctions, fees and withdrawals |

**Features**
- Fixed-price listings that can be bought or cancelled
- Timed auctions lasting 1 hour to 30 days
- 5% creator royalty on sales made through this marketplace
- 2.5% marketplace fee (maximum 10%) and 0.025 ETH listing fee (maximum 0.1 ETH)
- Sellers, creators and outbid bidders withdraw their own ETH

**Testing:** 6 Foundry fuzz tests, each run with 1,000 random inputs.

**Limitations:** bids can rise by 1 wei, late bids do not extend auctions, sellers cannot cancel auctions, and only `MarketNFT` tokens are supported.

See the [project README](./nft-market/README.md) for details.

---

## 5. Crowdfunding

Raise money towards a goal before a deadline, then let contributors vote on how it is spent. Updated from a tutorial-style Solidity 0.4 contract with help from an AI assistant (Claude).

| | |
|---|---|
| **Network** | Ethereum Sepolia Testnet |
| **CampaignFactory** | [View on Etherscan](https://sepolia.etherscan.io/address/0x70eC86ce6e419dDed203Da368db473482dFd0D6e#code) |
| **Example Campaign** | [View on Etherscan](https://sepolia.etherscan.io/address/0x8c70e031BEB30a62aba1cf161d28b55B11A16Ec6#code) |
| **Compiler** | Solidity 0.8.34 |

**Features**
- A factory that creates separate campaigns
- Minimum contribution, funding goal and deadline
- Refunds if the goal is missed
- Spending requests approved by contributors, weighted by the amount given

**Testing:** 5 Foundry fuzz tests, each run with 1,000 random inputs.

**Limitations:** someone who supplies more than half the money controls the vote, and funds stay stuck if the manager disappears after the goal is reached.

See the [project README](./crowdfunding/README.md) for details.

---

## Getting Started

### Run the Remix projects
1. Open [Remix IDE](https://remix.ethereum.org) and create a new `.sol` file with the contract source.
2. In the **Solidity Compiler** tab, select the version noted for the project and click **Compile**.
3. In **Deploy & Run Transactions**, set the environment to **Injected Provider - MetaMask** and switch MetaMask to **Sepolia**.
4. Enter the constructor arguments, add ETH if the constructor is payable (Escrow), and click **Deploy**. For Crowdfunding, deploy `CampaignFactory`, then call `createCampaign`.

### Test the NFT Marketplace with Foundry
Install [Foundry](https://getfoundry.sh), then run these from the repository folder:

```bash
cd nft-market
forge install OpenZeppelin/openzeppelin-contracts foundry-rs/forge-std
forge test -vv
```

### Test Crowdfunding with Foundry
From the repository folder:

```bash
cd crowdfunding
forge install foundry-rs/forge-std
forge test -vv
```

### Get Sepolia test ETH
Use a Sepolia faucet such as the [Google Cloud Web3 faucet](https://cloud.google.com/application/web3/faucet/ethereum/sepolia) or the [Alchemy Sepolia faucet](https://www.alchemy.com/faucets/ethereum-sepolia).

## Tech Stack

- **Language:** Solidity
- **Libraries:** OpenZeppelin Contracts
- **Tooling:** Remix IDE, MetaMask, Foundry
- **Network:** Ethereum Sepolia Testnet
- **Explorers:** Etherscan, Routescan

## Disclaimer

These contracts are educational projects for testnet and local use. They have not been professionally audited and should not be used with real funds on mainnet.

## License

MIT
