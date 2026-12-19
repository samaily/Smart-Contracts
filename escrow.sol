// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/math/Math.sol";

contract Escrow is ReentrancyGuard {
    address public immutable buyer;
    address payable public immutable seller;
    address public immutable arbiter;
    address payable public immutable feeRecipient;

    uint256 public immutable amount;
    uint256 public immutable feePercentage;
    uint256 public immutable deadline;

    uint256 public constant FEE_DENOMINATOR = 10_000;
    uint256 public constant MAX_FEE = 500;

    enum State {
        Funded,
        Completed,
        Refunded,
        Disputed
    }

    State public state;

    event Deposited(address indexed buyer, uint256 amount);

    event PaymentReleased(
        address indexed seller,
        uint256 sellerAmount,
        uint256 fee
    );

    event Refunded(address indexed buyer, uint256 amount);

    event DisputeRaised(address indexed raisedBy);

    event DisputeResolved(
        address indexed arbiter,
        bool sellerWins,
        uint256 payout
    );

    modifier onlyBuyer() {
        require(msg.sender == buyer, "Only buyer");
        _;
    }

    modifier onlyArbiter() {
        require(msg.sender == arbiter, "Only arbiter");
        _;
    }

    modifier inState(State expected) {
        require(state == expected, "Invalid state");
        _;
    }

    constructor(
        address _buyer,
        address payable _seller,
        address _arbiter,
        address payable _feeRecipient,
        uint256 _feePercentage,
        uint256 _duration
    ) payable {
        require(_buyer != address(0), "Invalid buyer");
        require(_seller != address(0), "Invalid seller");
        require(_arbiter != address(0), "Invalid arbiter");
        require(_feeRecipient != address(0), "Invalid fee recipient");

        require(_buyer != _seller, "Buyer cannot be seller");
        require(_buyer != _arbiter, "Buyer cannot be arbiter");
        require(_seller != _arbiter, "Seller cannot be arbiter");

        require(_feePercentage <= MAX_FEE, "Fee too high");
        require(_duration > 0, "Invalid duration");
        require(msg.value > 0, "Deposit required");

        buyer = _buyer;
        seller = _seller;
        arbiter = _arbiter;
        feeRecipient = _feeRecipient;

        amount = msg.value;
        feePercentage = _feePercentage;
        deadline = block.timestamp + _duration;

        state = State.Funded;

        emit Deposited(_buyer, msg.value);
    }

    function releaseFunds()
        external
        onlyBuyer
        inState(State.Funded)
        nonReentrant
    {
        state = State.Completed;
        _paySeller();

    }

    function requestRefund()
        external
        onlyBuyer
        inState(State.Funded)
        nonReentrant
    {
        require(block.timestamp >= deadline, "Deadline not reached");

        state = State.Refunded;
        _refundBuyer();
    }

    function raiseDispute()
        external
        inState(State.Funded)
    {
        require(
            msg.sender == buyer || msg.sender == seller,
            "Not a party"
        );

        require(block.timestamp < deadline, "Deadline passed");

        state = State.Disputed;

        emit DisputeRaised(msg.sender);
    }

    function resolveDispute(bool sellerWins)
        external
        onlyArbiter
        inState(State.Disputed)
        nonReentrant
    {
        if (sellerWins) {
            state = State.Completed;
            _paySeller();
        } else {
            state = State.Refunded;
            _refundBuyer();
        }

        emit DisputeResolved(
            arbiter,
            sellerWins,
            sellerWins
                ? amount - Math.mulDiv(
                    amount,
                    feePercentage,
                    FEE_DENOMINATOR
                )
                : amount
        );
    }

    function _paySeller() private {
        uint256 fee = Math.mulDiv(
            amount,
            feePercentage,
            FEE_DENOMINATOR
        );

        uint256 sellerAmount = amount - fee;

        (bool sellerPaid, ) = seller.call{value: sellerAmount}("");
        require(sellerPaid, "Seller payment failed");

        if (fee > 0) {
            (bool feePaid, ) = feeRecipient.call{value: fee}("");
            require(feePaid, "Fee payment failed");
        }

        emit PaymentReleased(seller, sellerAmount, fee);
    }

    function _refundBuyer() private {
        (bool success, ) = payable(buyer).call{value: amount}("");
        require(success, "Refund failed");

        emit Refunded(buyer, amount);
    }

    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }
}
