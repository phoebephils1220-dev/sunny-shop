// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {Context} from "@openzeppelin/contracts/utils/Context.sol";
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";
import {Base64} from "@openzeppelin/contracts/utils/Base64.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {GoodBuildContext} from "./goodbuild/GoodBuildContext.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

interface IShopNft {
    function price() external view returns (uint256);
    function payToken() external view returns (address);
    function maxPerWallet() external view returns (uint256);
    function mint() external returns (uint256);
}

error AlreadySetUp();
error NotForThisWallet();
error CheckTheDetails();
error NotOpenRightNow();
error AlreadyDone();
error NothingToCollect();

abstract contract StudioApp is ReentrancyGuard, GoodBuildContext {
    using SafeERC20 for IERC20;

    IERC20 public immutable gd;
    /// The person this app belongs to: their own wallet, passed in, because GoodBuild's daily contract deploys it.
    address public publisher;
    /// G$ this app holds for people. Never more than its balance.
    uint256 public held;

    event MoneyIn(address indexed from, uint256 amount);
    event MoneyOut(address indexed to, uint256 amount);

    constructor(IERC20 gd_, address publisher_) {
        gd = gd_;
        if (publisher_ != address(0)) _start(publisher_);
    }

    /// Runs only while a pointer to the master is being created: a contract has no code until its creation ends.
    function setUp(address publisher_) external {
        if (address(this).code.length != 0 || publisher_ == address(0)) revert AlreadySetUp();
        _start(publisher_);
    }

    function _start(address publisher_) private {
        publisher = publisher_;
        _begin();
    }

    function _begin() internal virtual {}

    modifier onlyPublisher() {
        if (_msgSender() != publisher) revert NotForThisWallet();
        _;
    }

    function _take(uint256 amount) internal {
        if (amount == 0) revert CheckTheDetails();
        held += amount;
        emit MoneyIn(_msgSender(), amount);
        gd.safeTransferFrom(_msgSender(), address(this), amount);
    }

    function _give(address to, uint256 amount) internal {
        if (amount == 0) return;
        held -= amount;
        emit MoneyOut(to, amount);
        gd.safeTransfer(to, amount);
    }

    function _words(string calldata text) internal pure {
        if (bytes(text).length == 0 || bytes(text).length > 96) revert CheckTheDetails();
    }

    /// Longer writing: a page, a pitch, a message.
    function _long(string calldata text) internal pure {
        if (bytes(text).length == 0 || bytes(text).length > 280) revert CheckTheDetails();
    }

    /// Which records a page holds, newest first: the place after its newest one, and how many it has.
    function _page(uint256 count, uint256 back, uint256 size) internal pure returns (uint256 top, uint256 shown) {
        top = back > count / size ? 0 : count - back * size;
        shown = _min(top, size);
    }

    function _pages(uint256 count, uint256 size) internal pure returns (uint256) { return count == 0 ? 1 : (count + size - 1) / size; }

    function _min(uint256 a, uint256 b) internal pure returns (uint256) {
        return a < b ? a : b;
    }
}

contract SunnyShop338c is ERC721, StudioApp {
    using Strings for uint256;

    uint256 public minted;

    constructor(IERC20 gd_, address publisher_) ERC721("", "") StudioApp(gd_, publisher_) {}

    function name() public pure override returns (string memory) { return "Gift Mint"; }
    function symbol() public pure override returns (string memory) { return "GIFT"; }

    function _msgSender() internal view override(Context, GoodBuildContext) returns (address) { return GoodBuildContext._msgSender(); }
    function _msgData() internal view override(Context, GoodBuildContext) returns (bytes calldata) { return GoodBuildContext._msgData(); }
    function _contextSuffixLength() internal view override(Context, GoodBuildContext) returns (uint256) { return GoodBuildContext._contextSuffixLength(); }

    /// The whole NFT is on Celo: its picture and details come from this contract, not from a website.
    function _art(string memory title, string memory line, string memory colour, uint256 id) private pure returns (string memory) {
        string memory image = Base64.encode(abi.encodePacked(
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 320 420"><rect width="320" height="420" rx="24" fill="', colour,
            '"/><circle cx="160" cy="165" r="', (50 + id * 17 % 45).toString(), '" fill="#fff" opacity=".22"/><circle cx="', (90 + id * 53 % 140).toString(),
            '" cy="150" r="34" fill="#fff" opacity=".5"/><g fill="#fff" font-family="sans-serif" text-anchor="middle"><text x="160" y="318" font-size="26" font-weight="700">', title,
            '</text><text x="160" y="350" font-size="17">', line, "</text></g></svg>"));
        return string.concat("data:application/json;base64,", Base64.encode(abi.encodePacked(
            '{"name":"', title, " #", id.toString(), '","description":"', line, '","image":"data:image/svg+xml;base64,', image, '"}')));
    }

    error ThatShopIsNotGoodDollar();
    error PriceChanged();
    error ThatShopLimitsEachWallet();

    struct Item { uint256 id; address nft; string name; uint256 price; }
    struct Friend { address who; string name; uint256 got; }
    struct Gift { address from; address to; string item; string note; uint256 at; }
    struct Look { uint256 time; uint256 pages; uint256 gifts; uint256 takings; uint256 sent; bool listed; Item[] shelf; Friend[] friends; Gift[] latest; }

    uint256 public price;
    uint256 public takings;
    Item[] private shelf;
    Friend[] private friends;
    Gift[] private gifts;
    mapping(address => uint256) private spot;
    mapping(address => uint256) public sentBy;

    /// The shop's own print sits first on the shelf.
    function openShop(string calldata name_, uint256 price_) external onlyPublisher {
        if (shelf.length != 0) revert AlreadyDone();
        if (price_ == 0) revert CheckTheDetails();
        _words(name_);
        price = price_;
        shelf.push(Item(0, address(this), name_, price_));
    }

    /// Any NFT with GoodBuild's own mint() can be stocked. It must be free or priced in G$. This shop does every mint
    /// itself, so an NFT with a limit for each wallet would run out after that many gifts to anyone.
    function stock(string calldata name_, address nft) external onlyPublisher {
        if (shelf.length == 0 || shelf.length == 12 || nft == address(this)) revert NotOpenRightNow();
        _words(name_);
        uint256 cost = IShopNft(nft).price();
        if (cost != 0 && IShopNft(nft).payToken() != address(gd)) revert ThatShopIsNotGoodDollar();
        try IShopNft(nft).maxPerWallet() returns (uint256 most) { if (most != 0) revert ThatShopLimitsEachWallet(); } catch {}
        shelf.push(Item(shelf.length, nft, name_, cost));
    }

    function joinList(string calldata name_) external {
        if (spot[_msgSender()] != 0) revert AlreadyDone();
        _words(name_);
        friends.push(Friend(_msgSender(), name_, 0));
        spot[_msgSender()] = friends.length;
    }

    function sendGift(uint256 item, address to, string calldata note, uint256 most) external nonReentrant {
        if (item >= shelf.length || spot[to] == 0 || to == _msgSender()) revert CheckTheDetails();
        _words(note);
        Item storage pick = shelf[item];
        bool ours = pick.nft == address(this);
        uint256 cost = ours ? price : IShopNft(pick.nft).price();
        if (cost > most) revert PriceChanged();
        gifts.push(Gift(_msgSender(), to, pick.name, note, block.timestamp));
        ++sentBy[_msgSender()];
        ++friends[spot[to] - 1].got;
        if (cost != 0) _take(cost);
        if (ours) {
            takings += cost;
            _mint(to, ++minted);
            return;
        }
        held -= cost;
        gd.approve(pick.nft, cost);
        uint256 id = IShopNft(pick.nft).mint();
        gd.approve(pick.nft, 0);
        ERC721(pick.nft).transferFrom(address(this), to, id);
    }

    function collect() external onlyPublisher nonReentrant {
        uint256 out = takings;
        if (out == 0) revert NothingToCollect();
        takings = 0;
        _give(publisher, out);
    }

    function tokenURI(uint256 id) public view override returns (string memory) {
        _requireOwned(id);
        return _art("Gift Mint", string.concat("Gift number ", id.toString()), "#6b2150", id);
    }

    function look(address user, uint256 back) external view returns (Look memory v) {
        v = Look(block.timestamp, _pages(friends.length, 40), gifts.length, takings, sentBy[user], spot[user] != 0, shelf, new Friend[](0), new Gift[](0));
        if (_pages(gifts.length, 12) > v.pages) v.pages = _pages(gifts.length, 12);
        (uint256 top, uint256 size) = _page(friends.length, back, 40);
        v.friends = new Friend[](size);
        for (uint256 i; i < size; ++i) v.friends[i] = friends[top - 1 - i];
        (top, size) = _page(gifts.length, back, 12);
        v.latest = new Gift[](size);
        for (uint256 i; i < size; ++i) v.latest[i] = gifts[top - 1 - i];
    }
}
