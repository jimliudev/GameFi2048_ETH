// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../contracts/GameToken.sol";
import "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title GameTokenTest
 * @notice GameToken 合約的單元測試
 * 
 * 運行測試：
 *   forge test --match-contract GameTokenTest -vv
 * 
 * 運行特定測試：
 *   forge test --match-test testMint -vvvv
 * 
 * 查看覆蓋率：
 *   forge coverage
 */
contract GameTokenTest is Test {
    GameToken public token;
    address public admin;
    address public minter;
    address public user1;
    address public user2;

    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");

    event Transfer(address indexed from, address indexed to, uint256 value);

    function setUp() public {
        admin = makeAddr("admin");
        minter = makeAddr("minter");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");

        // 部署實現合約
        GameToken implementation = new GameToken();

        // 部署代理
        bytes memory initData = abi.encodeWithSelector(
            GameToken.initialize.selector,
            admin
        );
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        token = GameToken(address(proxy));

        // 授予 minter MINTER_ROLE
        vm.prank(admin);
        token.grantRole(MINTER_ROLE, minter);
    }

    // ========== 初始化測試 ==========

    function testInitialization() public {
        assertEq(token.name(), "Game Token");
        assertEq(token.symbol(), "GAME");
        assertEq(token.decimals(), 18);
        assertTrue(token.hasRole(token.DEFAULT_ADMIN_ROLE(), admin));
        assertTrue(token.hasRole(MINTER_ROLE, admin));
        assertTrue(token.hasRole(UPGRADER_ROLE, admin));
    }

    function testCannotInitializeTwice() public {
        vm.expectRevert();
        token.initialize(admin);
    }

    // ========== Mint 測試 ==========

    function testMint() public {
        uint256 amount = 1000 ether;

        vm.prank(minter);
        vm.expectEmit(true, true, false, true);
        emit Transfer(address(0), user1, amount);
        token.mint(user1, amount);

        assertEq(token.balanceOf(user1), amount);
        assertEq(token.totalSupply(), amount);
    }

    function testMintMultipleTimes() public {
        vm.startPrank(minter);
        token.mint(user1, 100 ether);
        token.mint(user1, 200 ether);
        token.mint(user2, 300 ether);
        vm.stopPrank();

        assertEq(token.balanceOf(user1), 300 ether);
        assertEq(token.balanceOf(user2), 300 ether);
        assertEq(token.totalSupply(), 600 ether);
    }

    function testMintBatch() public {
        address[] memory recipients = new address[](3);
        recipients[0] = user1;
        recipients[1] = user2;
        recipients[2] = makeAddr("user3");

        uint256[] memory amounts = new uint256[](3);
        amounts[0] = 100 ether;
        amounts[1] = 200 ether;
        amounts[2] = 300 ether;

        vm.prank(minter);
        token.mintBatch(recipients, amounts);

        assertEq(token.balanceOf(user1), 100 ether);
        assertEq(token.balanceOf(user2), 200 ether);
        assertEq(token.balanceOf(recipients[2]), 300 ether);
        assertEq(token.totalSupply(), 600 ether);
    }

    function testCannotMintWithoutRole() public {
        vm.prank(user1);
        vm.expectRevert();
        token.mint(user2, 100 ether);
    }

    function testCannotMintToZeroAddress() public {
        vm.prank(minter);
        vm.expectRevert("GameToken: mint to zero address");
        token.mint(address(0), 100 ether);
    }

    function testCannotMintZeroAmount() public {
        vm.prank(minter);
        vm.expectRevert("GameToken: mint amount must be greater than 0");
        token.mint(user1, 0);
    }

    function testCannotMintBatchWithMismatchedArrays() public {
        address[] memory recipients = new address[](2);
        recipients[0] = user1;
        recipients[1] = user2;

        uint256[] memory amounts = new uint256[](3);
        amounts[0] = 100 ether;
        amounts[1] = 200 ether;
        amounts[2] = 300 ether;

        vm.prank(minter);
        vm.expectRevert("GameToken: recipients and amounts length mismatch");
        token.mintBatch(recipients, amounts);
    }

    // ========== ERC20 標準功能測試 ==========

    function testTransfer() public {
        vm.prank(minter);
        token.mint(user1, 1000 ether);

        vm.prank(user1);
        bool success = token.transfer(user2, 300 ether);

        assertTrue(success);
        assertEq(token.balanceOf(user1), 700 ether);
        assertEq(token.balanceOf(user2), 300 ether);
    }

    function testApproveAndTransferFrom() public {
        vm.prank(minter);
        token.mint(user1, 1000 ether);

        vm.prank(user1);
        token.approve(user2, 500 ether);

        assertEq(token.allowance(user1, user2), 500 ether);

        vm.prank(user2);
        token.transferFrom(user1, user2, 300 ether);

        assertEq(token.balanceOf(user1), 700 ether);
        assertEq(token.balanceOf(user2), 300 ether);
        assertEq(token.allowance(user1, user2), 200 ether);
    }

    // ========== 權限測試 ==========

    function testGrantAndRevokeRole() public {
        address newMinter = makeAddr("newMinter");

        // 授予角色
        vm.prank(admin);
        token.grantRole(MINTER_ROLE, newMinter);
        assertTrue(token.hasRole(MINTER_ROLE, newMinter));

        // 撤銷角色
        vm.prank(admin);
        token.revokeRole(MINTER_ROLE, newMinter);
        assertFalse(token.hasRole(MINTER_ROLE, newMinter));
    }

    // ========== Fuzz 測試 ==========

    function testFuzzMint(address recipient, uint256 amount) public {
        vm.assume(recipient != address(0));
        vm.assume(amount > 0 && amount <= type(uint128).max);

        vm.prank(minter);
        token.mint(recipient, amount);

        assertEq(token.balanceOf(recipient), amount);
    }

    function testFuzzTransfer(uint256 mintAmount, uint256 transferAmount) public {
        vm.assume(mintAmount > 0 && mintAmount <= type(uint128).max);
        vm.assume(transferAmount > 0 && transferAmount <= mintAmount);

        vm.prank(minter);
        token.mint(user1, mintAmount);

        vm.prank(user1);
        token.transfer(user2, transferAmount);

        assertEq(token.balanceOf(user1), mintAmount - transferAmount);
        assertEq(token.balanceOf(user2), transferAmount);
    }

    // ========== 版本測試 ==========

    function testVersion() public {
        assertEq(token.version(), "1.0.0");
    }
}

