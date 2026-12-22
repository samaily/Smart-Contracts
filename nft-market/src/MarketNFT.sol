// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {ERC721URIStorage} from "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import {ERC2981} from "@openzeppelin/contracts/token/common/ERC2981.sol";

contract MarketNFT is ERC721URIStorage, ERC2981 {
    uint96 public constant DEFAULT_ROYALTY = 500; // 5%
    uint256 private nextTokenId = 1;

    error EmptyURI();

    event NFTMinted(uint256 indexed tokenId, address indexed creator, string metadataURI);

    constructor() ERC721("Marketplace NFTs", "MNFT") {}

    function mintNFT(string calldata metadataURI) external returns (uint256 tokenId) {
        if (bytes(metadataURI).length == 0) revert EmptyURI();
        tokenId = nextTokenId++;

        // Set everything before _safeMint, which can call into the minter
        _setTokenURI(tokenId, metadataURI);
        _setTokenRoyalty(tokenId, msg.sender, DEFAULT_ROYALTY);
        emit NFTMinted(tokenId, msg.sender, metadataURI);
        _safeMint(msg.sender, tokenId);
    }

    function supportsInterface(bytes4 interfaceId)
        public view override(ERC721URIStorage, ERC2981) returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }
}
