# Crowdfunding

A crowdfunding contract where contributors vote on how the money is spent.

## Sepolia deployment

- [CampaignFactory](https://sepolia.etherscan.io/address/0x70eC86ce6e419dDed203Da368db473482dFd0D6e#code)
- [Example Campaign](https://sepolia.etherscan.io/address/0x8c70e031BEB30a62aba1cf161d28b55B11A16Ec6#code)
- Compiler: Solidity 0.8.34

## How it works

1. The manager creates a campaign with a minimum contribution, goal and duration (amounts in wei, time in seconds).
2. People contribute before the deadline.
3. If the goal is missed, contributors can claim refunds.
4. If it is reached, the manager creates spending requests.
5. A request is paid once contributors who gave more than half the money approve it.

## Run the tests

With [Foundry](https://getfoundry.sh) installed, run inside this folder:

    forge install foundry-rs/forge-std
    forge test -vv

If the folder is not inside a Git repository, run `git init` first.

There are 5 fuzz tests, each run with 1,000 random inputs.

## Known limitations

- Someone who supplies more than half the money controls the vote, including a manager using another wallet
- Funds stay stuck if the manager disappears after the goal is reached
- Educational project, not audited. Do not use with real funds

## Credits

Updated from a tutorial-style Solidity 0.4 contract, with help from an AI assistant (Claude).
